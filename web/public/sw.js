// Keeps the whole app on the device. Only files whose content changed are downloaded again.
const FILES = /*FILES*/[], VERSION = '/*VERSION*/', CACHE = 'luqma-' + VERSION;
const big = p => p.startsWith('/dishes/') || p.startsWith('/data/') || p.startsWith('/vendor/zxing');
const url = p => new URL(p, location.origin).href;

async function fill(paths, tell) {
  const cache = await caches.open(CACHE), index = await caches.open('luqma-index');
  const known = await index.match('/files').then(r => r?.json()).catch(() => null) ?? {};
  let done = 0;
  const one = async p => {
    if (!(await cache.match(url(p)))) {
      let r = known.files?.[p] === FILES[p] ? await caches.open(known.cache).then(c => c.match(url(p))) : null;
      if (!r) { r = await fetch(p, { cache: 'reload' }); if (!r.ok || r.redirected) throw new Error(p + ' ' + r.status); }
      await cache.put(url(p), r);
    }
    tell?.(++done, paths.length);
  };
  const queue = [...paths];
  await Promise.all(Array.from({ length: 8 }, async () => { while (queue.length) await one(queue.shift()); }));
}
async function rest() {
  const say = async m => { for (const c of await self.clients.matchAll({ includeUncontrolled: true })) c.postMessage(m); };
  let last = 0;
  await fill(Object.keys(FILES), (n, of) => { const now = Date.now(); if (n === of || now - last > 250) { last = now; say({ type: 'saved', n, of }); } });
  await (await caches.open('luqma-index')).put('/files', new Response(JSON.stringify({ cache: CACHE, files: FILES })));
  // A newer version may be waiting with its own cache; it cleans up when it takes over.
  if (self.registration.waiting || self.registration.installing) return;
  for (const k of await caches.keys()) if (k.startsWith('luqma-') && k !== CACHE && k !== 'luqma-index') await caches.delete(k);
}
let running;
const finish = () => (running ??= rest().finally(() => { running = null; }));

// The screens first, so the app starts offline at once; pictures and products follow in the background.
self.addEventListener('install', e => e.waitUntil(fill(Object.keys(FILES).filter(p => !big(p)))));
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('message', e => {
  if (e.data === 'update') self.skipWaiting();
  if (e.data === 'finish') e.waitUntil(finish().catch(() => {}));
});
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin || u.pathname.startsWith('/api/') || u.pathname.startsWith('/mcp/')) return;
  const p = e.request.mode === 'navigate' ? '/' : u.pathname;
  e.respondWith((async () => {
    const hit = await caches.open(CACHE).then(c => c.match(url(p)));
    if (hit) return hit;
    const r = await fetch(e.request.mode === 'navigate' ? '/' : e.request);
    if (r.ok && FILES[p]) { const copy = r.clone(); e.waitUntil(caches.open(CACHE).then(c => c.put(url(p), copy))); }
    return r;
  })());
});
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window' }).then(l => (l[0] ? l[0].focus() : self.clients.openWindow('/'))));
});
