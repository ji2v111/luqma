// The running app: the user's data on the device, what is on screen, and the link to the server.
import { Journal, Store, Day, Fmt, Lang, L, tr, sentences, newID } from './core.js';
import { loadCatalog, setDishes, PlanRules } from './logic.js';
import { userRecipe } from './ask.js';
import { Foods } from './foods.js';
import { EN, DISHES, CATALOG } from './data.js';

// ── The device's own database ──
const open = () => new Promise((res, rej) => {
  const r = indexedDB.open('luqma', 1);
  r.onupgradeneeded = () => { const d = r.result; d.createObjectStore('rows', { keyPath: ['kind', 'id'] }); d.createObjectStore('outbox', { keyPath: 'key' }); d.createObjectStore('misc'); d.createObjectStore('photos'); };
  r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); r.onblocked = () => rej(new Error('blocked'));
});
const wait = r => new Promise((res, rej) => { r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
/** Writes are gathered for a moment and saved in one go, in the order they were made. */
class Disk {
  constructor(db) { this.db = db; this.ops = []; }
  #add(op) { this.ops.push(op); if (this.ops.length === 1) queueMicrotask(() => this.flush()); }
  put(kind, id, value) { this.#add(t => t.objectStore('rows').put({ kind, id, value })); }
  del(kind, id) { this.#add(t => t.objectStore('rows').delete([kind, id])); }
  putOut(key, rev) { this.#add(t => t.objectStore('outbox').put({ key, rev })); }
  delOut(key) { this.#add(t => t.objectStore('outbox').delete(key)); }
  putMeta(meta) { const m = { ...meta }; this.#add(t => t.objectStore('misc').put(m, 'meta')); }
  flush() {
    const ops = this.ops.splice(0);
    if (!ops.length) return;
    try {
      const t = this.db.transaction(['rows', 'outbox', 'misc'], 'readwrite');
      for (const f of ops) f(t);
      t.oncomplete = () => app.others?.postMessage('changed');
      t.onabort = () => failed(t.error);
    } catch (e) { failed(e); }
  }
  async read() {
    const t = this.db.transaction(['rows', 'outbox', 'misc']);
    const [rows, outbox, meta] = await Promise.all([wait(t.objectStore('rows').getAll()), wait(t.objectStore('outbox').getAll()), wait(t.objectStore('misc').get('meta'))]);
    return { rows, outbox, meta: meta ?? {} };
  }
}
const failed = e => { console.error(e); app.saveError = sentences(L('ما قدرنا نحفظ التغيير'), e?.message); refresh(); };
/** Progress photos and photos waiting to be read. Progress photos go into the backup file; none of them sync. */
export const Photos = {
  put: (id, blob) => wait(app.db.transaction('photos', 'readwrite').objectStore('photos').put(blob, id)),
  get: id => wait(app.db.transaction('photos').objectStore('photos').get(id)),
  del: id => wait(app.db.transaction('photos', 'readwrite').objectStore('photos').delete(id)),
  clear: () => wait(app.db.transaction('photos', 'readwrite').objectStore('photos').clear()),
};
/** Small choices that belong to this browser only. */
export const Prefs = {
  get: (k, d) => { try { return JSON.parse(localStorage.getItem('luqma.' + k)) ?? d; } catch { return d; } },
  set: (k, v) => { try { if (v == null) localStorage.removeItem('luqma.' + k); else localStorage.setItem('luqma.' + k, JSON.stringify(v)); } catch { /* private mode */ } },
};

let paint = () => {}, queued = false;
export const setPaint = f => { paint = f; };
export function refresh() { if (!queued) { queued = true; queueMicrotask(() => { queued = false; paint(); }); } }

export const app = {
  /** Recipes from other people, set by shared.js so that this file needs nothing from it. */
  get shared() { return app.sharedList?.() ?? []; },
  day: Day.key(), tab: Prefs.get('tab', 'today'), layers: [], toast: null, dialog: null, menu: null, adding: false, saved: null, update: null,

  async start() {
    await app.applyLang(Prefs.get('lang') ?? ((navigator.language || 'ar').startsWith('ar') ? 'ar' : 'en'));
    app.applyTheme();
    setDishes(DISHES);
    app.db = await open();
    const disk = new Disk(app.db);
    app.store = new Store(disk);
    app.store.load(await disk.read());
    app.journal = new Journal(app.store);
    app.foods = await new Foods().open();
    app.catalog = loadCatalog(CATALOG, app.foods);
    // Another tab saved something: read it again.
    if (window.BroadcastChannel) {
      app.others = new BroadcastChannel('luqma');
      app.others.onmessage = async () => { clearTimeout(app.reread); app.reread = setTimeout(async () => { const s = new Store(disk); s.load(await disk.read()); app.store = s; app.journal = new Journal(s); Cloud.refresh(); refresh(); }, 60); };
    }
    Cloud.start();
  },

  applyLang(l) { Lang.en = l === 'en'; Lang.table = EN; Object.assign(document.documentElement, { lang: l, dir: Lang.en ? 'ltr' : 'rtl' }); document.title = Lang.en ? 'Luqma' : 'لقمة';
    return Lang.en && !app.bookEn ? import('./book.en.js').then(m => { app.bookEn = true; Object.assign(EN, m.BOOK_EN); refresh(); }).catch(e => console.warn(e)) : null; },
  setLang(l) { Prefs.set('lang', l); app.applyLang(l); refresh(); },
  get theme() { return Prefs.get('theme', 0); },
  /** What the user chose, not what the page shows: a view transition changes the page a moment later. */
  get dark() { return app.theme === 2 || (app.theme === 0 && matchMedia('(prefers-color-scheme: dark)').matches); },
  applyTheme() {
    const dark = app.dark;
    document.documentElement.classList.toggle('dark', dark);
    document.querySelector('meta[name=theme-color]')?.setAttribute('content', dark ? '#0C1514' : '#F1F4F0');
  },
  setTheme(t) {
    Prefs.set('theme', t);
    if (document.startViewTransition && !document.documentElement.classList.contains('still')) document.startViewTransition(() => app.applyTheme()); else app.applyTheme();
    refresh();
  },

  /** Runs a change to the diary, then redraws and queues a sync. */
  change(done, f) {
    try { f(app.journal); } catch (e) { failed(e); return false; }
    Cloud.changed();
    if (done) app.show(done);
    refresh();
    return true;
  },
  // The user's own copy: one file that this app opens again, on the web or on iPhone.
  async exportAll() {
    const photos = {};
    for (const m of app.store.all('measure')) if (m.photo) { const b = await Photos.get(m.photo).catch(() => null); if (b) photos[m.photo] = await base64(b); }
    return app.store.backup(photos);
  },
  async importAll(text) {
    const photos = app.store.restore(text);
    for (const [k, v] of Object.entries(photos)) if (typeof v === 'string') await Photos.put(k, new Blob([Uint8Array.from(atob(v), c => c.charCodeAt(0))], { type: 'image/jpeg' })).catch(failed);
    Cloud.changed(); refresh();
  },
  /** Leaves nothing of the user's on this device. False when the linked server could not be told to erase as well. */
  async eraseAll() {
    const told = !Cloud.link || await Cloud.disconnect();
    Cloud.jobs = []; Cloud.keepJobs();
    await Photos.clear().catch(() => {});
    app.store.eraseAll(); app.store.setMeta('cursor', null); app.store.setMeta('lastSync', null);
    try { for (const k of Object.keys(localStorage)) if (k.startsWith('luqma.') && !['luqma.theme', 'luqma.lang'].includes(k)) localStorage.removeItem(k); } catch { /* private mode */ }
    app.tab = 'today'; app.day = Day.key(); refresh();
    return told;
  },
  /** Once a week the goal follows the user's own diary; say so when it moved enough to notice. */
  retune() {
    if (!app.journal.isSetUp) return;
    const s = app.settings.tuning?.day, by = app.journal.retune();
    if (s !== app.settings.tuning?.day) Cloud.changed();
    if (Math.abs(by) >= 30) app.show(by > 0 ? L('زاد هدفك %@ سعرة حسب سجلك', Fmt.int(by)) : L('نقص هدفك %@ سعرة حسب سجلك', Fmt.int(-by)));
  },
  /** `undo` puts back what was just taken out. */
  show(text, undo) { app.toast = { text, undo, id: newID(), ms: undo ? 5200 : Math.max(2200, text.length * 62) }; const { id, ms } = app.toast; refresh(); setTimeout(() => { if (app.toast?.id === id) { app.toast = null; refresh(); } }, ms); },
  /** Deletes records and offers to bring them back. */
  remove(kind, list, text) { if (app.change(null, j => list.forEach(x => j.store.delete(kind, x.id)))) app.show(text, () => { app.toast = null; app.change(null, j => list.forEach(x => j.store.save(kind, x))); }); },
  get settings() { return app.journal.settings; },
  get profile() { return app.journal.profile; },
  set(change) { return app.change(null, j => j.setSettings(change)); },
  /** The user's recipes, in the shape of the built-in ones. */
  get myRecipes() { return app.store.all('recipe').map(userRecipe).reverse(); },
  /** The built-in recipes without what the user leaves out of their food. */
  get suited() { const out = Prefs.get('planOptions', {}).out ?? []; if (!out.length) return app.catalog; const no = PlanRules.banned(out, [...new Set(app.catalog.flatMap(c => c.recipe.ingredients.map(p => p.food.name)))]); return app.catalog.filter(c => !c.recipe.ingredients.some(p => no.has(p.food.name))); },
  get kitchenCounts() { return (app.counts ??= [...app.catalog, ...app.shared].reduce((m, c) => { for (const k of c.kitchens) m[k] = (m[k] ?? 0) + 1; return m; }, {})); },
  summary: (d = app.day) => app.journal.summary(d),
  mealName: i => (app.settings.mealNames[i] != null ? tr(app.settings.mealNames[i]) : L('وجبة %@', i + 1)),
  /** The meal that usually matches the time of day. */
  get mealNow() { const h = new Date().getHours(); return Math.min(h < 11 ? 0 : h < 16 ? 1 : h < 18 ? 3 : 2, app.settings.mealNames.length - 1); },
  log(portions, meal, at) { return app.change(L('انضاف إلى %@', app.mealName(meal)), j => j.add(portions, app.day, meal, at)); },
  favourite(food) { const on = !!app.store.get('favorite', food.id); app.change(on ? null : L('في المفضلة، وتلقاها في صفحة الوصفات'), j => (on ? j.store.delete('favorite', food.id) : j.store.save('favorite', { id: food.id, food }))); },
  isFavourite: id => !!app.store.get('favorite', id),

  get energyUnit() { return app.settings.useKilojoules ? L('ك.جول') : L('سعرة'); },
  energy: kcal => Fmt.big((app.settings.useKilojoules ? 4.184 : 1) * (kcal ?? 0)),
  get weightUnit() { return app.settings.usePounds ? L('رطل') : L('كغ'); },
  weightValue: kg => (app.settings.usePounds ? kg * 2.20462 : kg),
  kilograms: v => (app.settings.usePounds ? v / 2.20462 : v),
  weight: (kg, places = 1) => `${Fmt.num(app.weightValue(kg), places)} ${app.weightUnit}`,
};

// ── Moving between screens ── every page or sheet is a step in the browser's history, so Back always works
let busy = Promise.resolve(), goal = null;
export const Nav = {
  open(view, props = {}, kind = 'sheet') {
    app.adding = false;
    busy = busy.then(() => {
      const top = app.layers.at(-1), l = { id: newID(), view, props, kind, inSheet: kind === 'page' && !!top && top.kind !== 'full' && (top.kind === 'sheet' || top.inSheet), from: document.activeElement };
      l.nav = { kind, close: () => Nav.close(l), page: (v, p) => Nav.open(v, p, 'page'), sheet: (v, p) => Nav.open(v, p, 'sheet'), home: () => app.layers.length && Nav.close(app.layers[0]) };
      app.layers = [...app.layers, l];
      history.pushState({ depth: app.layers.length }, '');
      refresh();
    });
  },
  /** Closes the layer and whatever is above it. */
  close(l) {
    const i = app.layers.indexOf(l);
    if (i < 0) return;
    if (goal != null) { goal = Math.min(goal, i); return; }
    goal = i;
    busy = busy.then(() => new Promise(done => { Nav.done = done; const d = goal - app.layers.length; goal = null; if (d < 0) { history.go(d); setTimeout(done, 700); } else done(); }));
  },
  popped(e) {
    const depth = e.state?.depth ?? 0;
    app.dialog?.end(null); app.menu = null; app.adding = false;
    if (depth < app.layers.length) {
      const gone = app.layers.slice(depth);
      app.layers = app.layers.slice(0, depth);
      if (!e.hasUAVisualTransition) app.leaving = gone.at(-1);
      const id = app.leaving?.id;
      setTimeout(() => { if (app.leaving?.id === id) { app.leaving = null; refresh(); } }, 380);
      refresh();
      gone[0].from?.focus?.({ preventScroll: true });
    }
    Nav.done?.();
  },
};

// ── Cloud ── knows whether there is internet and syncs by itself; logging never waits for it
/** "luqma.name.workers.dev", its full address, or ".../mcp/<key>". Only a server on this computer may do without https. */
export function serverAt(text) {
  const t = text.trim(), own = /^(https?:\/\/)?(localhost|127\.0\.0\.1)(:|\/|$)/;
  let u; try { u = new URL(/^https?:\/\//i.test(t) ? t : (own.test(t) ? 'http://' : 'https://') + t); } catch { return null; }
  if (u.username || !own.test(u.origin) && !/\.[a-z][a-z0-9-]+$/i.test(u.hostname)) return null;
  if (!own.test(u.origin)) u.protocol = 'https:';
  const m = u.pathname.match(/^\/mcp\/?(.*)$/);
  if (m && !/^[\w-]{32,64}$/.test(m[1])) return null;
  return { base: u.origin, key: m?.[1] };
}
const urlSafe = b => btoa(String.fromCharCode(...b)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=/g, '');
export const Cloud = {
  online: navigator.onLine, syncing: false, error: null, locked: false, pending: 0, link: null, jobs: [],
  start() {
    Cloud.link = Prefs.get('sync', null);
    Cloud.jobs = Prefs.get('jobs', []);
    Cloud.refresh();
    addEventListener('online', () => { Cloud.online = true; refresh(); Cloud.soon(1); });
    addEventListener('offline', () => { Cloud.online = false; refresh(); });
    document.addEventListener('visibilitychange', () => { if (!document.hidden) { Cloud.online = navigator.onLine; Cloud.soon(0.5); refresh(); } });
    if (Cloud.online) Cloud.soon(1);
  },
  refresh() { Cloud.pending = (Cloud.link ? app.store.pending() : 0) + Cloud.jobs.filter(j => j.state === 'waiting').length; },
  get last() { return app.store.meta.lastSync ?? null; },
  get connector() { return `${Cloud.link.base}/mcp/${Cloud.link.key}`; },
  /** What a Shortcut on the iPhone opens, with today's steps written after it. */
  get steps() { return `${Cloud.link.base}/api/steps/${Cloud.link.key}?n=`; },
  changed() { Cloud.refresh(); if (Cloud.link) Cloud.soon(3); },
  soon(s) { clearTimeout(Cloud.timer); Cloud.timer = setTimeout(() => Cloud.sync(), s * 1000); },
  keepJobs() { Prefs.set('jobs', Cloud.jobs); Cloud.refresh(); refresh(); },

  /** Takes the address of the user's server, or a connector link made on another device. The app may be open on any site.
   *  A server takes a new link only with its owner's code; `locked` says it asked for it. */
  async connect(text, code = Cloud.link?.code) {
    Cloud.locked = false;
    const at = serverAt(text);
    if (!at) { Cloud.error = L('العنوان غير صحيح. مثاله: %@', 'luqma.your-name.workers.dev'); refresh(); return false; }
    const old = Cloud.link;
    Cloud.link = { base: at.base, key: at.key ?? urlSafe(crypto.getRandomValues(new Uint8Array(32))), ...(code && { code }) }; Cloud.trying = true;   // not shown as connected until the server answers
    app.store.queueAll();
    await Cloud.sync(); Cloud.trying = false;
    if (!Cloud.error && Cloud.last) { Prefs.set('sync', Cloud.link); refresh(); return true; }
    Cloud.error ??= L('ما فيه إنترنت');
    Cloud.link = old; Cloud.refresh(); refresh();
    return false;
  },
  /** Also deletes what the server still holds, unless it cannot be reached. */
  async disconnect() {
    let ok = true;
    try { await Cloud.post('erase', {}); } catch { ok = false; }
    Cloud.link = null; Cloud.error = null; Cloud.locked = false; Prefs.set('sync', null);
    for (const j of Cloud.jobs.filter(j => j.state !== 'waiting')) Cloud.remove(j);
    Cloud.refresh(); refresh();
    return ok;
  },
  async post(path, body) {
    const r = await fetch(`${Cloud.link.base}/api/${path}`, { method: 'POST', signal: AbortSignal.timeout(30000), headers: { 'content-type': 'application/json', authorization: 'Bearer ' + Cloud.link.key, ...(Cloud.link.code && { 'x-owner-code': encodeURIComponent(Cloud.link.code) }) }, body: JSON.stringify(body) });
    if (r.ok && r.headers.get('content-type')?.includes('json')) return r.json();
    Cloud.locked = r.status === 403;
    const e = Cloud.locked ? new Error(Cloud.link.code ? L('الرمز السري غير صحيح، أو ما انضاف في Cloudflare') : L('هذا السيرفر خاص بصاحبه، ويحتاج الرمز السري')) : new Error((r.status === 429 ? L('طلبات كثيرة، نحاول بعد دقيقة') : r.ok || r.status === 404 || r.status === 405 ? L('الرابط ما فيه سيرفر لقمة') : L('السيرفر رد بخطأ')) + ` (${r.status})`);
    e.shown = true;
    throw e;
  },
  async sync() {
    if (!Cloud.link || !app.journal.isSetUp || !Cloud.online) return;
    if (Cloud.syncing) { Cloud.again = true; return; }
    Cloud.syncing = true; Cloud.error = null; refresh();
    try {
      for (const j of Cloud.jobs.filter(j => j.state === 'waiting')) {
        const blob = await Photos.get(j.id);
        if (!blob) { Cloud.jobs = Cloud.jobs.filter(x => x !== j); continue; }
        await Cloud.post('capture', { id: j.id, kind: j.kind, day: j.day, meal: j.meal, note: j.note || undefined, barcode: j.barcode || undefined, mime: 'image/jpeg', image: await base64(blob) });
        j.state = 'sent'; Cloud.keepJobs();
        await Photos.del(j.id);
      }
      let device = Prefs.get('device'); if (!device) Prefs.set('device', device = newID());
      let captures = null;
      await app.store.sync(async r => { const out = await Cloud.post('sync', r); captures = out.captures ?? captures; return out; }, { device, tz: Intl.DateTimeFormat().resolvedOptions().timeZone, lang: Lang.en ? 'en' : 'ar', weightKg: app.journal.weight() });
      if (captures) Cloud.settle(captures);
    } catch (e) { Cloud.error = e.shown ? e.message : Cloud.trying ? L('ما وصلنا للسيرفر. تأكد من العنوان، وإن نسخة سيرفرك محدّثة') : L('ما وصلنا للسيرفر. نحاول مرة ثانية لحالنا'); if (!e.shown) console.warn(e); }
    Cloud.syncing = false; Cloud.refresh(); refresh();
    if (Cloud.again) { Cloud.again = false; Cloud.soon(2); } else if (!Cloud.error && !document.hidden && Cloud.jobs.some(j => j.state === 'sent')) Cloud.soon(20);
  },
  settle(list) {
    const by = new Map(list.map(c => [c.id, c]));
    let done = 0, bad = 0;
    Cloud.jobs = Cloud.jobs.filter(j => {
      if (j.state !== 'sent') return true;
      const c = by.get(j.id);
      if (c?.status === 'done') { done++; return false; }
      if (c?.status === 'failed') { j.state = 'failed'; j.message = c.message; bad++; }
      else if (!c && Date.now() - j.at > 864e5) { j.state = 'failed'; j.message = L('ما انقرت خلال 24 ساعة، فانحذفت الصورة'); }
      return true;
    });
    Cloud.keepJobs();
    if (bad) app.show(L('فيه صورة ما انقرت، والسبب في صفحة اليوم')); else if (done) app.show(L('وصلت من Claude وانضافت ليومك'));
  },
  async send(blob, { kind, day, meal, note, barcode }) {
    const j = { id: newID(), kind, day, meal, note, barcode, state: 'waiting', at: Date.now() };
    await Photos.put(j.id, blob);
    Cloud.jobs = [...Cloud.jobs, j]; Cloud.keepJobs(); Cloud.soon(0.1);
  },
  remove(j) { Cloud.jobs = Cloud.jobs.filter(x => x.id !== j.id); Photos.del(j.id).catch(() => {}); Cloud.keepJobs(); },
};
export const base64 = blob => new Promise((res, rej) => { const f = new FileReader(); f.onload = () => res(f.result.slice(f.result.indexOf(',') + 1)); f.onerror = () => rej(f.error); f.readAsDataURL(blob); });
/** A JPEG no longer than `max` on its long side, without the photo's location or other metadata. */
export async function shrink(file, max, quality) {
  const img = await createImageBitmap(file, { imageOrientation: 'from-image' }), k = Math.min(1, max / Math.max(img.width, img.height));
  const c = document.createElement('canvas'); c.width = Math.round(img.width * k); c.height = Math.round(img.height * k);
  c.getContext('2d').drawImage(img, 0, 0, c.width, c.height); img.close();
  return new Promise((res, rej) => c.toBlob(b => (b ? res(b) : rej(new Error('jpeg'))), 'image/jpeg', quality));
}
