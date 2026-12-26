import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { Miniflare, convertV4MiniflareOptions, Response as MfResponse } from 'miniflare';
import { build } from 'esbuild';
import { Store, Journal, Day, defaultProfile, per100g, portion, entryNutrients } from '../../web/src/core.js';

let mf, url;
before(async () => {
  const out = await build({ entryPoints: [new URL('../src/index.js', import.meta.url).pathname], bundle: true, format: 'esm', write: false });
  mf = new Miniflare(convertV4MiniflareOptions({ modules: true, script: out.outputFiles[0].text, d1Databases: ['DB'], bindings: { OWNER_CODE: 'رمز سري 100%' }, compatibilityDate: '2026-12-01',
    outboundService: () => MfResponse.json({ product: { product_name: 'Test Labneh', nutriments: { proteins_100g: 8, 'energy-kcal_100g': 150, other: 1 } } }) }));
  url = await mf.ready;
});
after(() => mf.dispose());

let n = 0;
const newKey = () => ('k' + ++n).padEnd(43, 'x');
const post = (path, key, body, code = 'رمز سري 100%') => fetch(new URL(path, url), { method: 'POST', headers: { authorization: 'Bearer ' + key, 'x-owner-code': encodeURIComponent(code) }, body: JSON.stringify(body) });
const api = async (path, key, body) => { const r = await post(path, key, body); assert.equal(r.status, 200, await r.clone().text()); return r.json(); };
const rpc = async (key, method, params, id = 1) => (await fetch(new URL('/mcp/' + key, url), { method: 'POST', body: JSON.stringify({ jsonrpc: '2.0', id, method, params }) })).json();
const call = async (key, name, args = {}) => { const { result } = await rpc(key, 'tools/call', { name, arguments: args }); return result.isError ? { error: result.content[0].text } : { ...JSON.parse(result.content[0].text), _content: result.content }; };
const food = { name: 'لبنة', per_100g: { calories: 150, protein: 8, carbs: 5, fat: 11 }, grams: 50, serving_name: 'علبة', serving_grams: 200 };
const device = (key, id = 'web-1', extra = {}) => {
  const j = new Journal(new Store());
  j.sync = () => j.store.sync(b => api('/api/sync', key, b), { device: id, tz: 'Asia/Riyadh', lang: 'ar', weightKg: j.weight(), ...extra });
  return j;
};
const setUp = j => { j.setUp({ ...defaultProfile(), sex: 'female', startWeightKg: 60 }); return j; };
const rice = per100g({ id: 'r', name: 'رز', nutrients: { calories: 130, carbs: 28, protein: 2.7, fat: 0.3 }, serving: 'كوب', grams: 158, source: 'usda' });
const db = async () => mf.getD1Database('DB');

test('app → Claude → app', async () => {
  const key = newKey(), a = setUp(device(key)), today = Day.key();
  const [e] = a.add([portion(rice)], today, 1);
  a.store.save('dose', { id: 'secret', medication: 'x' });
  a.store.save('entry', { ...e, id: 'OLD', date: Day.add(today, -20) });
  await a.sync();
  assert.equal(a.store.pending(), 0);
  const { results } = await (await db()).prepare('select kind,id,owner from record where owner in (select owner from record where id=?)').bind(e.id).all();
  assert.deepEqual([...new Set(results.map(r => r.kind))].sort(), ['entry', 'measure', 'profile', 'settings']);
  assert.ok(!results.some(r => r.id === 'OLD' || r.owner.includes(key)), 'old days and the key itself never leave');

  const d = await call(key, 'get_day', { date: today });
  assert.equal(d.meals[1].entries[0].food, 'رز');
  assert.equal(d.goal.calories, Math.round(a.goal(today).target.calories));
  assert.equal(d.remaining_calories, Math.round(a.summary(today).remaining));

  const l = await call(key, 'log_food', { date: today, meal: 'dinner', items: [food] });
  assert.equal(l.added[0].calories, 75);
  assert.equal(l.added[0].amount, '0.25 × علبة (200 غ)');
  assert.equal(await a.sync(), true);
  assert.equal(Math.round(entryNutrients(a.summary(today).meal(2)[0]).calories), 75);
  assert.equal(await a.sync(), false, 'nothing comes twice');

  assert.equal((await call(key, 'delete_entry', { id: e.id })).deleted, 'رز');
  await call(key, 'log_other', { date: today, type: 'water_ml', value: 250 });
  await call(key, 'log_other', { date: today, type: 'water_ml', value: 250 });
  await call(key, 'log_other', { date: today, type: 'weight_kg', value: 59.5 });
  await a.sync();
  assert.equal(a.store.get('entry', e.id), undefined);
  assert.equal(a.log(today).waterMl, 500);
  assert.equal(a.weight(), 59.5);
  assert.equal((await call(key, 'get_week')).average_of_logged_days.days, 1);
});

test('two devices with one key, and a local edit wins', async () => {
  const key = newKey(), a = setUp(device(key, 'iphone')), b = device(key, 'web'), today = Day.key();
  const [e] = a.add([portion(rice)], today, 0);
  await a.sync(); await b.sync();
  assert.equal(b.store.get('entry', e.id).portion.food.name, 'رز');
  assert.equal(b.isSetUp, true);
  b.store.delete('entry', e.id); await b.sync();
  a.store.save('entry', { ...e, meal: 2 });
  await a.sync(); await b.sync();
  assert.equal(a.store.get('entry', e.id).meal, 2);
  assert.equal(b.store.get('entry', e.id).meal, 2);
});

test('photo of a product', async () => {
  const key = newKey(), a = setUp(device(key)), today = Day.key();
  await a.sync();
  const shot = { id: 'capture-1', day: today, meal: 0, note: 'نص علبة', barcode: '6281007012345', mime: 'image/jpeg', image: 'AAAA' };
  await api('/api/capture', key, shot); await api('/api/capture', key, shot);
  const { waiting } = await call(key, 'list_captures');
  assert.deepEqual(waiting, [{ id: 'capture-1', kind: 'product', has_photo: true, date: today, meal: 'الفطور', barcode: '6281007012345', note: 'نص علبة' }]);
  const c = await call(key, 'get_capture', { id: 'capture-1' });
  assert.equal(c._content[1].data, 'AAAA');
  assert.equal(c.product_database.name, 'Test Labneh');
  assert.deepEqual(Object.keys(c.product_database.nutriments_per_100g), ['proteins_100g', 'energy-kcal_100g']);
  await call(key, 'submit_capture', { id: 'capture-1', items: [{ ...food, grams: 100 }] });
  const row = await (await db()).prepare('select image,note,status from capture where id=?').bind('capture-1').first();
  assert.deepEqual(row, { image: null, note: null, status: 'done' });
  await a.sync();
  const [e] = a.summary(today).meal(0);
  assert.equal(e.portion.quantity, 0.5);
  assert.equal(a.store.all('food')[0].food.barcode, '6281007012345');
  assert.match((await call(key, 'submit_capture', { id: 'capture-1', items: [food] })).error, /already/);
  await api('/api/capture', key, { ...shot, id: 'capture-2' });
  await call(key, 'submit_capture', { id: 'capture-2', items: [], reason: 'الصورة مهزوزة' });
  const s = await api('/api/sync', key, { changes: [], cursor: 0, device: 'web-1' });
  assert.deepEqual(s.captures.map(x => [x.status, x.message]), [['done', undefined], ['failed', 'الصورة مهزوزة']]);
});

test('steps from the Health app keep the rest of the day', async () => {
  const key = newKey(), a = setUp(device(key)), today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Riyadh' }).format(new Date());
  a.updateLog(today, { waterMl: 500 }); await a.sync();
  const send = (n, k = key) => fetch(new URL(`/api/steps/${k}?n=${encodeURIComponent(n)}`, url));
  assert.deepEqual(await (await send('8,432.6')).json(), { saved: true, date: today, steps: 8433 });
  await a.sync(); assert.equal(a.log(today).steps, 8433); assert.equal(a.log(today).waterMl, 500);
  await send('٩٬٠٠١٫٢'); await a.sync(); assert.equal(a.log(today).steps, 9001);
  for (const bad of ['', 'abc', '-5', '900000']) assert.equal((await send(bad)).status, 400, bad);
  assert.equal((await send('5', newKey())).status, 404); assert.equal((await send('5', 'short')).status, 401);
});

test('wrong numbers are refused with a reason', async () => {
  const key = newKey(), a = setUp(device(key)); await a.sync();
  const log = per => call(key, 'log_food', { meal: 0, items: [{ ...food, per_100g: { ...food.per_100g, ...per } }] });
  assert.match((await log({ calories: 1500 })).error, /impossible/);
  assert.match((await log({ calories: 627 })).error, /does not fit/);
  assert.match((await log({ protein: undefined })).error, /missing/);
  assert.match((await call(key, 'log_food', { meal: 'brunch', items: [food] })).error, /الفطور/);
  assert.match((await call(key, 'get_day', { date: '2026-13-40' })).error, /YYYY/);
});

test('one device never sees another', async () => {
  const a = newKey(), b = newKey(), j = setUp(device(a)), k = setUp(device(b));
  const [e] = j.add([portion(rice)], Day.key(), 0);
  await j.sync(); await k.sync();
  await api('/api/capture', a, { id: 'capture-a', day: Day.key(), meal: 0, image: 'AAAA' });
  assert.equal(await k.sync(), false);
  assert.match((await call(b, 'delete_entry', { id: e.id })).error, /No entry/);
  assert.match((await call(b, 'get_capture', { id: 'capture-a' })).error, /No such/);
  assert.equal((await post('/api/capture', b, { id: 'capture-a', day: Day.key(), meal: 0, image: 'AAAA' })).status, 409);
});

test('a stranger cannot use the server, a known device needs no code', async () => {
  const key = newKey(), body = { device: 'web-1', cursor: 0, changes: [] };
  for (const code of ['', 'wrong', 'رمز سري']) for (const path of ['/api/sync', '/api/capture']) assert.equal((await post(path, key, body, code)).status, 403);
  assert.ok((await call(key, 'log_food', { meal: 'dinner', items: [food] })).error, 'Claude neither');
  assert.equal((await post('/api/sync', key, body)).status, 200);
  assert.equal((await post('/api/sync', key, body, '')).status, 200);
});

test('the app may ask from another site, and can read a refusal', async () => {
  const ask = await fetch(new URL('/api/sync', url), { method: 'OPTIONS', headers: { origin: 'https://app.example', 'access-control-request-method': 'POST', 'access-control-request-headers': 'authorization,content-type,x-owner-code' } });
  assert.equal(ask.status, 204);
  for (const h of ['authorization', 'content-type', 'x-owner-code']) assert.ok(ask.headers.get('access-control-allow-headers').includes(h));
  const body = { device: 'web-1', cursor: 0, changes: [] };
  for (const [code, status] of [['wrong', 403], [undefined, 200]]) { const r = await post('/api/sync', newKey(), body, code); assert.equal(r.status, status); assert.equal(r.headers.get('access-control-allow-origin'), '*'); }
});

test('without a code set, nobody new gets in', async () => {
  const out = await build({ entryPoints: [new URL('../src/index.js', import.meta.url).pathname], bundle: true, format: 'esm', write: false });
  const open = new Miniflare(convertV4MiniflareOptions({ modules: true, script: out.outputFiles[0].text, d1Databases: ['DB'], compatibilityDate: '2026-12-01' }));
  try { for (const code of ['', 'undefined']) assert.equal((await fetch(new URL('/api/sync', await open.ready), { method: 'POST', headers: { authorization: 'Bearer ' + newKey(), 'x-owner-code': code }, body: '{}' })).status, 403); } finally { await open.dispose(); }
});

test('bad requests', async () => {
  assert.equal((await post('/api/sync', 'short', {})).status, 401);
  assert.equal((await fetch(new URL('/api/sync', url), { method: 'POST' })).status, 401);
  assert.equal((await fetch(new URL('/mcp/short', url), { method: 'POST' })).status, 401);
  const key = newKey();
  assert.equal((await fetch(new URL('/mcp/' + key, url))).status, 405);
  assert.equal((await post('/api/sync', key, 'x')).status, 400);
  assert.equal((await post('/api/capture', key, { id: 'capture-9', day: Day.key(), image: '<svg>' })).status, 400);
  assert.match((await call(newKey(), 'get_day')).error, /Nothing has been synced/);
  await api('/api/sync', key, { changes: [{ kind: 'entry', id: 'x', json: '{"id":"y"}' }, { kind: 'evil', id: 'z', json: '{"id":"z"}' }, null], cursor: -5 });
  assert.equal((await api('/api/sync', key, { changes: [], cursor: 0, device: 'other' })).changes.length, 0);
});

test('protocol', async () => {
  const key = newKey();
  const i = await rpc(key, 'initialize', { protocolVersion: '2025-06-18' });
  assert.equal(i.result.protocolVersion, '2025-06-18');
  const t = await rpc(key, 'tools/list');
  assert.equal(t.result.tools.length, 8);
  assert.ok(t.result.tools.every(x => x.annotations && x.inputSchema.type === 'object'));
  assert.equal((await rpc(key, 'nope')).error.code, -32601);
  const r = await fetch(new URL('/mcp/' + key, url), { method: 'POST', body: '{"jsonrpc":"2.0","method":"notifications/initialized"}' });
  assert.equal(r.status, 202);
});

test('nothing is kept for long', async () => {
  const key = newKey(), a = setUp(device(key)), d = await db(), today = Day.key();
  const [e] = a.add([portion(rice)], today, 0);
  await a.sync();
  await api('/api/capture', key, { id: 'capture-old', day: today, meal: 0, image: 'AAAA' });
  const owner = (await d.prepare('select owner from record where id=?').bind(e.id).first()).owner;
  const age = days => d.batch([d.prepare('update record set at=at-? where owner=?').bind(days * 864e5, owner), d.prepare('update capture set at=at-? where owner=?').bind(days * 864e5, owner)]);
  const cron = async () => (await mf.getWorker()).scheduled({ cron: '17 * * * *' });
  const count = async t => (await d.prepare(`select count(*) n from ${t} where owner=?`).bind(owner).first()).n;
  await age(2); await cron();
  assert.equal(await count('capture'), 0);
  assert.equal(await count('record'), 4);
  await age(6); await cron();
  assert.equal(await count('record'), 2, 'profile and settings stay while the device syncs');
  await d.prepare('update owner set seen=seen-? where id=?').bind(8 * 864e5, owner).run(); await cron();
  assert.equal(await count('record'), 0);
  assert.ok(!(await d.prepare('select 1 from owner where id=?').bind(owner).first()));
  // The phone comes back: the last week goes up again.
  a.store.setMeta('cursor', 999999);
  await a.sync();
  assert.equal(await count('record'), 4);
  await api('/api/erase', key, {});
  assert.equal(await count('record'), 0);
});
