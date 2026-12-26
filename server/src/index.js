// One small server for everyone who uses the app:
//   /api/sync, /api/capture   the app (iPhone or web) sends the last week and photos of products
//   /api/steps/<key>?n=8000    a Shortcut on the iPhone sends today's steps from the Health app
//   /mcp/<key>                Claude reads and writes the same data as a custom connector
//   everything else           the web app itself, served as static files
//
// The server belongs to one person: a new key is accepted only with the secret OWNER_CODE, and without that secret
// no new key is accepted at all. The web app itself is open to everyone; it needs no server.
// There are no accounts. Each device makes a random key; rows are stored under its SHA-256, so the database
// never holds a usable key. The database is a relay, not an archive: see KEEP below.
import { handleMcp, setSteps } from './mcp.js';
import { SYNC_KINDS } from '../../web/src/core.js';

const DAY = 864e5;
export const KEEP = {
  record: 7 * DAY,      // diary rows, counted from the last write
  owner: 7 * DAY,       // everything of a device that stopped syncing
  image: DAY,           // a photo nobody processed; a processed one goes at once
  capture: DAY,         // the photo's text (barcode, note, result)
};
const MAX = { records: 4000, json: 60_000, changes: 200, body: 3_000_000, image: 1_600_000, captures: 12 };

export default {
  async fetch(request, env) {
    const api = new URL(request.url).pathname.startsWith('/api/');
    if (api && request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    const r = await route(request, env);
    if (api) for (const [k, v] of Object.entries(CORS)) r.headers.set(k, v);
    return r;
  },
  scheduled: (event, env, ctx) => ctx.waitUntil(purge(env)),
};
// The app may be open on another site, such as the public copy. Any site may ask, since only the key and the owner's
// code let a request in, and a browser holds neither for this server: there are no cookies.
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET, POST', 'access-control-allow-headers': 'authorization, content-type, x-owner-code', 'access-control-max-age': '86400' };

async function route(request, env) {
  const url = new URL(request.url), p = url.pathname;
  try {
    if (p === '/api/sync' && request.method === 'POST') return await api(request, env, sync);
    if (p === '/api/capture' && request.method === 'POST') return await api(request, env, capture);
    if (p === '/api/erase' && request.method === 'POST') return await api(request, env, erase);
    if (p.startsWith('/api/steps/')) return await steps(env, p.slice(11), url.searchParams.get('n'));
    if (p.startsWith('/mcp/')) return await mcp(request, env, p.slice(5).split('/')[0]);
    return json({ error: 'not found' }, 404);
  } catch (e) {
    if (e instanceof Refused) return json({ error: e.message }, e.status);
    console.error(e.stack ?? e);
    return json({ error: 'server error' }, 500);
  }
}

export class Refused extends Error { constructor(status, message) { super(message); this.status = status; } }
export const json = (data, status = 200) => new Response(JSON.stringify(data), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });

// ── Database ──
let ready;
const SCHEMA = [
  `create table if not exists owner(id text primary key, seen integer not null, tz text, lang text, weight real)`,
  // seq only grows, so a device asks for "everything after the last seq I saw". json null = deleted.
  `create table if not exists record(seq integer primary key autoincrement, owner text not null, kind text not null, id text not null, day text, json text, device text not null, at integer not null, unique(owner,kind,id))`,
  `create index if not exists record_owner on record(owner, seq)`,
  `create index if not exists record_at on record(at)`,
  `create table if not exists capture(id text primary key, owner text not null, at integer not null, kind text not null, day text not null, meal integer not null, note text, barcode text, mime text, image text, status text not null, message text)`,
  `create index if not exists capture_owner on capture(owner, at)`,
];
export const db = env => (ready ??= env.DB.batch(SCHEMA.map(s => env.DB.prepare(s))).catch(e => { ready = null; throw e; }));

export async function purge(env, now = Date.now()) {
  await db(env);
  const run = (sql, ...a) => env.DB.prepare(sql).bind(...a);
  await env.DB.batch([
    // Profile and settings live as long as the device keeps syncing; Claude needs the goals to answer.
    run(`delete from record where at < ? and kind not in ('profile','settings')`, now - KEEP.record),
    run(`delete from record where owner in (select id from owner where seen < ?)`, now - KEEP.owner),
    run(`delete from capture where at < ? or owner in (select id from owner where seen < ?)`, now - KEEP.capture, now - KEEP.owner),
    run(`delete from owner where seen < ?`, now - KEEP.owner),
  ]);
}

// ── Who is asking ──
export async function ownerOf(key) {
  if (!/^[A-Za-z0-9_-]{32,64}$/.test(key ?? '')) throw new Refused(401, 'bad key');
  const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(key));
  return [...new Uint8Array(h)].map(b => b.toString(16).padStart(2, '0')).join('');
}
async function allowed(env, given) {
  if (!env.OWNER_CODE) return false;
  const hash = async s => new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));
  const [a, b] = await Promise.all([hash(env.OWNER_CODE.trim()), hash(given.trim())]);
  return a.reduce((x, v, i) => x | (v ^ b[i]), 0) === 0; // takes the same time wherever they differ
}
function header(request, name) { try { return decodeURIComponent(request.headers.get(name) ?? ''); } catch { return ''; } }
async function limit(binding, key) { if (binding && !(await binding.limit({ key })).success) throw new Refused(429, 'too many requests'); }

async function api(request, env, handler) {
  const owner = await ownerOf((request.headers.get('authorization') ?? '').replace(/^Bearer /, ''));
  await limit(env.LIMIT, owner);
  if (+(request.headers.get('content-length') ?? 0) > MAX.body) throw new Refused(413, 'too large');
  const text = await request.text();
  if (text.length > MAX.body) throw new Refused(413, 'too large');
  let body;
  try { body = JSON.parse(text); } catch { throw new Refused(400, 'not JSON'); }
  if (!body || typeof body !== 'object') throw new Refused(400, 'not an object');
  await db(env);
  const known = await env.DB.prepare('select 1 from owner where id=?').bind(owner).first();
  if (!known) {
    await limit(env.NEW_LIMIT, request.headers.get('cf-connecting-ip') ?? 'none');
    if (handler !== erase && !await allowed(env, header(request, 'x-owner-code'))) throw new Refused(403, 'owner code needed');
  }
  const str = (v, n) => (typeof v === 'string' && v.length <= n ? v : null);
  if (handler !== erase) {
    await env.DB.prepare(`insert into owner(id,seen,tz,lang,weight) values(?,?,?,?,?) on conflict(id) do update set seen=excluded.seen,
      tz=coalesce(excluded.tz,tz), lang=coalesce(excluded.lang,lang), weight=coalesce(excluded.weight,weight)`)
      .bind(owner, Date.now(), validZone(body.tz), str(body.lang, 5), Number.isFinite(body.weightKg) ? body.weightKg : null).run();
  }
  return json(await handler(env, owner, body, !known));
}
function validZone(tz) { try { new Intl.DateTimeFormat('en', { timeZone: tz }); return typeof tz === 'string' ? tz : null; } catch { return null; } }

export const isDay = d => typeof d === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(d) && !Number.isNaN(Date.parse(d));

/** Writes rows. `insert or replace` gives a new seq, which is what the other side is waiting for. */
export const put = (env, owner, device, r, now = Date.now()) =>
  env.DB.prepare('insert or replace into record(owner,kind,id,day,json,device,at) values(?,?,?,?,?,?,?)').bind(owner, r.kind, r.id, r.day ?? null, r.json ?? null, device, now);

// ── The app ──
async function sync(env, owner, body, isNew) {
  const device = typeof body.device === 'string' && /^[\w-]{1,64}$/.test(body.device) ? body.device : 'app';
  const cursor = Number.isSafeInteger(body.cursor) && body.cursor >= 0 ? body.cursor : 0;
  const changes = Array.isArray(body.changes) ? body.changes : [];
  if (changes.length > MAX.changes) throw new Refused(413, 'too many changes');
  const rows = changes.filter(c => c && SYNC_KINDS.has(c.kind) && typeof c.id === 'string' && c.id.length <= 100
    && (c.day == null || isDay(c.day)) && (c.json == null || (typeof c.json === 'string' && c.json.length <= MAX.json && isRecord(c.json, c.id))));
  if (rows.length) {
    const { n } = await env.DB.prepare('select count(*) n from record where owner=?').bind(owner).first();
    if (n + rows.length > MAX.records) throw new Refused(413, 'too much data');
    await env.DB.batch(rows.map(r => put(env, owner, device, r)));
  }
  const size = 200;
  const { results } = await env.DB.prepare('select seq,kind,id,day,json from record where owner=? and seq>? and device<>? order by seq limit ?').bind(owner, cursor, device, size + 1).all();
  const more = results.length > size, page = results.slice(0, size);
  const reset = isNew && cursor > 0; // its data had expired, or this is another server
  const last = page.length ? page.at(-1).seq : reset ? 0 : cursor;
  const caps = await env.DB.prepare('select id,status,message from capture where owner=? order by at').bind(owner).all();
  return {
    changes: page.map(({ kind, id, day, json }) => ({ kind, id, ...(day && { day }), ...(json && { json }) })),
    cursor: last, more, ...(reset && { reset: true }),
    captures: caps.results.map(c => ({ id: c.id, status: c.status, ...(c.message && { message: c.message }) })),
  };
}
function isRecord(text, id) { try { return JSON.parse(text)?.id === id; } catch { return false; } }

async function capture(env, owner, b) {
  if (typeof b.id !== 'string' || !/^[\w-]{8,64}$/.test(b.id)) throw new Refused(400, 'bad id');
  if (!isDay(b.day)) throw new Refused(400, 'bad day');
  const image = b.image ?? null, barcode = typeof b.barcode === 'string' ? b.barcode.replace(/\D/g, '').slice(0, 14) : '';
  if (image != null && (typeof image !== 'string' || image.length > MAX.image || !/^[A-Za-z0-9+/]+=*$/.test(image))) throw new Refused(400, 'bad image');
  if (!image && !barcode) throw new Refused(400, 'nothing to read');
  const mime = ['image/jpeg', 'image/webp', 'image/png'].includes(b.mime) ? b.mime : 'image/jpeg';
  const other = await env.DB.prepare('select owner from capture where id=?').bind(b.id).first();
  if (other) { if (other.owner !== owner) throw new Refused(409, 'id in use'); return { ok: true }; } // sent twice
  const { n } = await env.DB.prepare(`select count(*) n from capture where owner=? and status='pending'`).bind(owner).first();
  if (n >= MAX.captures) throw new Refused(429, 'too many waiting photos');
  await env.DB.prepare(`insert into capture(id,owner,at,kind,day,meal,note,barcode,mime,image,status) values(?,?,?,?,?,?,?,?,?,?,'pending')`)
    .bind(b.id, owner, Date.now(), b.kind === 'meal' ? 'meal' : 'product', b.day, clampMeal(b.meal), typeof b.note === 'string' ? b.note.slice(0, 300) : null, barcode || null, mime, image).run();
  return { ok: true };
}
export const clampMeal = m => (Number.isInteger(m) && m >= 0 && m <= 11 ? m : 3);

/** "Delete my data from the server" in the app. */
async function erase(env, owner) {
  await env.DB.batch(['record', 'capture'].map(t => env.DB.prepare(`delete from ${t} where owner=?`).bind(owner)).concat(env.DB.prepare('delete from owner where id=?').bind(owner)));
  return { ok: true };
}

// ── Health ──
async function steps(env, key, text) {
  const owner = await ownerOf(key);
  await limit(env.LIMIT, 'steps' + owner);
  await db(env);
  // A Shortcut writes numbers the way the phone's region does: ٨٬٤٣٢٫٥ or 8,432.5
  const n = +(text ?? '').replace(/[٠-٩]/g, d => d.charCodeAt(0) - 0x660).replace(/٫/g, '.').replace(/[٬,\s](?=\d{3})/g, '').trim();
  if (!text?.trim() || !(n >= 0 && n <= 200000)) throw new Refused(400, 'n must be the number of steps');
  return json(await setSteps(env, owner, Math.round(n)));
}

// ── Claude ──
async function mcp(request, env, key) {
  const owner = await ownerOf(key);
  await limit(env.LIMIT, 'mcp' + owner);
  await db(env);
  return handleMcp(request, env, owner);
}
