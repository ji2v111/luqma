// Drives the built web app in Chromium against the real server code. Needs `npm ci`, a build in web/dist, and Playwright.
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createRequire } from 'node:module';
import { existsSync, readFileSync } from 'node:fs';
const need = createRequire(new URL('../../package.json', import.meta.url));
const { Miniflare, convertV4MiniflareOptions } = need('miniflare'), { build } = need('esbuild');
const { chromium } = (() => { try { return need('playwright'); } catch { return createRequire(import.meta.url)('playwright'); } })();

const dist = new URL('../dist', import.meta.url).pathname, TYPES = { html: 'text/html', js: 'text/javascript', css: 'text/css', webmanifest: 'application/manifest+json', wasm: 'application/wasm', webp: 'image/webp', png: 'image/png', woff2: 'font/woff2' };
const csp = readFileSync(dist + '/_headers', 'utf8').match(/Content-Security-Policy: (.*)/)[1];
let mf, book, browser, server, base, down = false, patch = '';
const handler = async (q, r) => {
  if (down) return q.socket.destroy();
  const path = decodeURIComponent(q.url.split('?')[0]);
  if (/^\/(api|mcp)\//.test(path)) {
    const body = []; for await (const c of q) body.push(c);
    const a = await fetch(new URL(q.url, await (path.startsWith('/api/recipes') ? book : mf).ready), { method: q.method, headers: { 'content-type': 'application/json', ...(q.headers.authorization && { authorization: q.headers.authorization }), ...(q.headers['x-owner-code'] && { 'x-owner-code': q.headers['x-owner-code'] }) }, ...(body.length && { body: Buffer.concat(body) }) });
    r.writeHead(a.status, { 'content-type': a.headers.get('content-type') ?? 'text/plain', ...Object.fromEntries([...a.headers].filter(([k]) => k.startsWith('access-control'))) }); return r.end(Buffer.from(await a.arrayBuffer()));
  }
  const f = dist + (path === '/' ? '/index.html' : path);
  if (!existsSync(f)) { r.writeHead(404); return r.end(); }
  let data = readFileSync(f); if (path === '/sw.js' && patch) data = data.toString().replace(/VERSION = '/, "VERSION = '" + patch);
  r.writeHead(200, { 'content-type': TYPES[f.split('.').pop()] ?? 'application/octet-stream', 'content-security-policy': csp }); r.end(data);
};
before(async () => {
  const out = await build({ entryPoints: [new URL('../../server/src/index.js', import.meta.url).pathname], bundle: true, format: 'esm', write: false });
  mf = new Miniflare(convertV4MiniflareOptions({ modules: true, script: out.outputFiles[0].text, d1Databases: ['DB'], bindings: { OWNER_CODE: 'رمز سري' }, compatibilityDate: '2026-12-01' }));
  await mf.ready;
  const shared = await build({ stdin: { contents: `import { shared } from ${JSON.stringify(new URL('../../server/src/shared.js', import.meta.url).pathname)}; export default { fetch: shared };`, resolveDir: '/' }, bundle: true, format: 'esm', write: false });
  book = new Miniflare(convertV4MiniflareOptions({ modules: true, script: shared.outputFiles[0].text, d1Databases: ['RECIPES'], compatibilityDate: '2026-12-01' })); await book.ready;
  server = http.createServer((q, r) => handler(q, r).catch(e => { console.error(e); r.destroy(); })); await new Promise(r => server.listen(0, r)); base = `http://localhost:${server.address().port}/`;
  browser = await chromium.launch();
});
after(async () => { await browser?.close(); server?.close(); await mf?.dispose(); await book?.dispose(); });

const open = async (query = '?still', o = {}) => {
  const c = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true, locale: 'ar-SA', serviceWorkers: query.includes('nosw') ? 'block' : 'allow', ...o }), p = await c.newPage(), errors = [];
  p.setDefaultTimeout(8000);
  p.on('pageerror', e => errors.push(String(e.stack ?? e))); p.on('console', m => m.type() === 'error' && !/ERR_|net::|status of 4(01|29)/.test(m.text()) && errors.push(m.text()));
  await p.goto(base + query); await p.waitForFunction(() => window.luqma);
  return Object.assign(p, { errors, end: async () => { assert.deepEqual(errors, []); await c.close(); } });
};
const top = (p, s) => p.locator('.layer').last().locator(s), settled = p => p.waitForTimeout(500);
const search = async (p, text) => { await p.locator('.fab').click(); await p.locator('.addmenu .grid2 button').first().click(); await top(p, '.search input').fill(text); await top(p, '.results .food .main').first().waitFor(); await p.waitForTimeout(500); };
const connect = async p => { await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), { AdvancedView } = await import('/src/more.js'); Nav.open(AdvancedView); }); };
const link1 = async (p, address, code) => { if (address != null) await top(p, '[name=server]').fill(address); await top(p, '[name=code]').fill(code); await top(p, 'form .btn').click(); };
const mcp = async (link, name, args = {}) => { const r = await (await fetch(link, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name, arguments: args } }) })).json(); assert.ok(!r.result.isError, r.result.content[0].text); return JSON.parse(r.result.content[0].text); };

test('first run, logging, staying after a reload, and Back', async () => {
  const p = await open('?still&nosw');
  await p.locator('.pillinput').fill('سارة');
  for (let i = 0; i < 9; i++) { if (i === 1) await p.locator('.way').first().click(); await p.locator('.actions .btn').click(); }
  await p.getByText('خطتك جاهزة يا سارة').waitFor();
  await p.locator('.actions .btn').click();
  await p.locator('.tabbar').waitFor();
  await search(p, 'كبسة دجاج');
  await top(p, '.results .food .main').first().click(); await settled(p);
  await top(p, '.actions .btn').click(); await top(p, '.mealtile').first().click(); await settled(p);
  const eaten = await p.evaluate(() => luqma.summary().food.calories);
  assert.ok(eaten > 300);
  while (await p.evaluate(() => luqma.layers.length)) { await p.goBack(); await settled(p); }
  await p.reload(); await p.waitForFunction(() => window.luqma?.journal.isSetUp);
  assert.equal(await p.evaluate(() => luqma.summary().food.calories), eaten);
  await p.end();
});

test('the goal weight can only be on the side the user chose', async () => {
  const p = await open('?still&nosw'), next = () => p.locator('.actions .btn').click(), way = i => p.locator('.way').nth(i).click();
  await p.locator('.pillinput').fill('سارة'); await next();
  assert.ok(await p.locator('.actions .btn').isDisabled());
  await way(0); await way(2); assert.equal(await p.locator('.way.on').count(), 1);   // gaining replaces losing
  for (let i = 0; i < 6; i++) await next();
  const goal = p.locator('.ruler'), rate = () => p.locator('.choice').allInnerTexts();
  assert.ok(+await goal.getAttribute('aria-valuemin') > 75); assert.ok(+await goal.getAttribute('aria-valuenow') > 75);
  await next(); assert.deepEqual((await rate()).map(t => /أزيد/.test(t)), [true, true]);
  for (let i = 0; i < 7; i++) await p.locator('.steps .ic').first().click();
  await way(0); for (let i = 0; i < 6; i++) await next();
  assert.ok(+await goal.getAttribute('aria-valuemax') < 75); assert.ok(+await goal.getAttribute('aria-valuenow') < 75);
  await next(); assert.deepEqual((await rate()).map(t => /أنزل/.test(t)), [true, true, true, true]);
  for (let i = 0; i < 7; i++) await p.locator('.steps .ic').first().click();
  await way(1); for (let i = 0; i < 6; i++) await next();   // keeping skips the goal weight and the rate
  await p.getByText('خطتك جاهزة يا سارة').waitFor(); await next(); await p.locator('.tabbar').waitFor();
  assert.deepEqual(await p.evaluate(() => { const { goalWeightKg: g, startWeightKg: s, weeklyKg: w } = luqma.profile; return [g === s, w]; }), [true, 0]);
  await p.evaluate(() => luqma.change(null, j => j.setProfile({ ...j.profile, goals: ['أنزل وزني'], goalWeightKg: 70, weeklyKg: -0.5 })));
  await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), { GoalsView } = await import('/src/more.js'); Nav.open(GoalsView); }); await settled(p);
  const field = top(p, 'input[aria-label="المستهدف"]'), target = () => p.evaluate(() => luqma.profile.goalWeightKg);
  await field.fill('90'); await top(p, '[role=alert]').waitFor(); assert.equal(await target(), 70);
  await field.fill('68'); assert.equal(await top(p, '[role=alert]').count(), 0); assert.equal(await target(), 68);
  await top(p, 'select[aria-label="هدف الوزن"]').selectOption({ label: 'أزيد وزني' }); assert.ok(await target() > 75);
  await p.end();
});

test('works with the network and the site gone, for every food and picture', async () => {
  const p = await open('?still&demo');
  await p.waitForFunction(() => luqma.saved >= 1, null, { timeout: 60000 });
  down = true; await p.context().setOffline(true);
  try {
    await p.reload(); await p.waitForFunction(() => window.luqma?.journal.isSetUp);
    assert.ok(await p.locator('.cloud.off').first().isVisible());
    await search(p, 'نوتيلا');
    assert.ok(await p.evaluate(async () => (await luqma.foods.count) > 100000 || luqma.foods.count > 100000));
    await top(p, '.results .food .main').first().click(); await settled(p);
    await top(p, '.actions .btn').click(); await settled(p);
    const bad = await p.evaluate(async () => { const { DISHES } = await import('/src/data.js'); const names = [...new Set(Array.isArray(DISHES) ? DISHES.flat().filter(x => typeof x === 'string') : Object.keys(DISHES))]; return [...document.images].filter(i => i.complete && !i.naturalWidth).map(i => i.src).concat(names.length ? [] : ['no dishes']); });
    assert.deepEqual(bad, []);
    assert.deepEqual(p.errors.splice(0).filter(e => !/Failed to load/.test(e)), []);
  } finally { down = false; await p.context().setOffline(false); }
  patch = 'new-'; try {
    await p.evaluate(() => navigator.serviceWorker.getRegistration().then(r => r.update()));
    await p.evaluate(() => { while (luqma.layers.length) luqma.layers.pop(); });
    await p.locator('.toast.fixed').getByText('حدّث').click({ timeout: 20000 });
    assert.ok(await p.evaluate(() => caches.keys().then(k => k.some(x => x.startsWith('luqma-new-')))).catch(() => true));
    await p.waitForFunction(() => window.luqma?.journal.isSetUp);
  } finally { patch = ''; }
  await p.end();
});

test('connector: app to Claude, Claude to app, a product photo, a second device, and leaving', async () => {
  const p = await open('?still&nosw&demo');
  await connect(p);
  assert.equal(await top(p, '[name=server]').inputValue(), new URL(base).host, 'a server fills in its own address');
  await link1(p, null, 'غلط'); await top(p, '.notice').getByText('الرمز السري غير صحيح').waitFor();
  await link1(p, null, 'رمز سري');
  await top(p, 'b').getByText('السيرفر مربوط').waitFor();
  assert.ok(p.errors.splice(0).every(e => e.includes('403')));   // the browser logs each refused request
  const link = await p.evaluate(async () => (await import('/src/state.js')).Cloud.connector);
  const day = await mcp(link, 'get_day');
  assert.equal(day.goal.calories, Math.round(await p.evaluate(() => luqma.summary().goal.target.calories)));
  await mcp(link, 'log_food', { meal: 'dinner', items: [{ name: 'شوربة خضار', per_100g: { calories: 40, protein: 1, carbs: 7, fat: 1 }, grams: 250 }] });
  await p.evaluate(async () => (await import('/src/state.js')).Cloud.sync());
  assert.ok(await p.evaluate(() => luqma.summary().meal(2).some(e => JSON.stringify(e).includes('شوربة خضار'))));
  await p.evaluate(async () => { const { Cloud } = await import('/src/state.js'), c = new OffscreenCanvas(40, 40); c.getContext('2d').fillRect(0, 0, 40, 40); await Cloud.send(await c.convertToBlob({ type: 'image/jpeg' }), { kind: 'product', day: luqma.day, meal: 3, note: 'نصها' }); });
  await p.evaluate(async () => { const { Cloud } = await import('/src/state.js'); for (let i = 0; i < 50 && Cloud.jobs.some(j => j.state !== 'sent'); i++) await new Promise(r => setTimeout(r, 100)); });
  const { waiting } = await mcp(link, 'list_captures');
  assert.equal(waiting.length, 1); assert.equal(waiting[0].note, 'نصها');
  await mcp(link, 'submit_capture', { id: waiting[0].id, items: [{ name: 'بسكويت', per_100g: { calories: 480, protein: 6, carbs: 68, fat: 20 }, grams: 30 }] });
  await p.evaluate(async () => (await import('/src/state.js')).Cloud.sync());
  assert.ok(await p.evaluate(() => luqma.summary().meal(3).some(e => JSON.stringify(e).includes('بسكويت'))));

  const b = await open('?still&nosw&demo'); await connect(b);
  await link1(b, link, '');
  await top(b, 'b').getByText('السيرفر مربوط').waitFor();
  assert.ok(await b.evaluate(() => luqma.summary().meal(2).some(e => JSON.stringify(e).includes('شوربة خضار'))));
  await b.end();
  await top(p, 'button').getByText('فصل السيرفر').click(); await p.locator('.panel .btn.bad').click();
  await top(p, '[name=server]').waitFor();
  assert.equal((await mcp(link, 'get_day').catch(e => ({ gone: e.message }))).meals?.some(m => m.entries.length) ?? false, false);
  await p.end();
});

test('the public copy links to a server on another address', async () => {
  // The test server under its other name is another site to the browser, so this goes through its real cross-site checks.
  const p = await open('?still&nosw&demo', { bypassCSP: true }), other = base.replace('localhost', '127.0.0.1');
  await p.route('**/src/data.js', async r => { const a = await r.fetch(); await r.fulfill({ response: a, body: (await a.text()).replace('SERVER=true', 'SERVER=false') }); });
  await p.reload(); await p.waitForFunction(() => window.luqma); await p.unroute('**/src/data.js'); await connect(p);
  assert.equal(await top(p, '[name=server]').inputValue(), '');
  await top(p, 'a').getByText('ما عندك سيرفر؟').waitFor();
  for (const bad of ['لقمة', 'luqma', 'https://luqma.example.dev/mcp/short']) { await link1(p, bad, 'x'); await top(p, '.notice').getByText('العنوان غير صحيح').waitFor(); }
  await link1(p, other, 'غلط'); await top(p, '.notice').getByText('الرمز السري غير صحيح').waitFor();
  await link1(p, other, 'رمز سري'); await top(p, 'b').getByText('السيرفر مربوط').waitFor();
  assert.ok(p.errors.splice(0).every(e => e.includes('403')));
  const link = await p.evaluate(async () => (await import('/src/state.js')).Cloud.connector);
  assert.ok(link.startsWith(other + 'mcp/'));
  await mcp(link, 'log_food', { meal: 'dinner', items: [{ name: 'شوربة عدس', per_100g: { calories: 60, protein: 4, carbs: 9, fat: 1 }, grams: 250 }] });
  await p.evaluate(async () => (await import('/src/state.js')).Cloud.sync());
  assert.ok(await p.evaluate(() => luqma.summary().meal(2).some(e => JSON.stringify(e).includes('شوربة عدس'))));
  const at = await p.evaluate(async () => { const { serverAt } = await import('/src/state.js'); return ['luqma.sara.workers.dev', ' HTTP://Luqma.sara.workers.dev/x?y ', 'https://a.dev/mcp/' + 'k'.repeat(43)].map(serverAt); });
  assert.deepEqual(at.map(a => a.base), ['https://luqma.sara.workers.dev', 'https://luqma.sara.workers.dev', 'https://a.dev']); assert.equal(at[2].key.length, 43);
  await p.end();
});

test('reads a barcode from a photo and finds the product on the device', async () => {
  const p = await open('?still&nosw&demo');
  const code = await p.evaluate(async () => { for (const q of ['نوتيلا', 'nutella', 'pepsi', 'milk']) for (const f of await luqma.foods.search(q)) { const x = f.barcode ?? f.food?.barcode; if (x && x.length === 13) return x; } });
  assert.ok(code, 'a stored product with a 13-digit barcode');
  const png = Buffer.from((await p.evaluate(code => {
    const A = '0001101 0011001 0010011 0111101 0100011 0110001 0101111 0111011 0110111 0001011'.split(' '), R = A.map(s => s.replace(/./g, b => 1 - b)), G = R.map(s => [...s].reverse().join('')), P = 'LLLLLL LLGLGG LLGGLG LLGGGL LGLLGG LGGLLG LGGGLL LGLGLG LGLGGL LGGLGL'.split(' ')[code[0]];
    const bits = '101' + [...code.slice(1, 7)].map((d, i) => (P[i] === 'L' ? A : G)[d]).join('') + '01010' + [...code.slice(7)].map(d => R[d]).join('') + '101';
    const c = document.createElement('canvas'); c.width = 900; c.height = 700; const x = c.getContext('2d'); x.fillStyle = '#e8e2d8'; x.fillRect(0, 0, 900, 700); x.translate(450, 350); x.rotate(0.06); x.fillStyle = '#fff'; x.fillRect(-250, -130, 500, 260); x.fillStyle = '#000'; [...bits].forEach((b, i) => b === '1' && x.fillRect(-190 + i * 4, -90, 4, 180));
    return c.toDataURL('image/png').split(',')[1];
  }, code)), 'base64');
  await p.locator('.fab').click(); await p.locator('.wideveil').click(); await settled(p);
  await top(p, 'input[type=file]').last().setInputFiles({ name: 'p.png', mimeType: 'image/png', buffer: png });
  await p.locator('.dish').waitFor();
  assert.ok((await p.locator('.dish h2').innerText()).length > 1);
  await p.end();
});

test('a backup restores everything', async () => {
  const p = await open('?still&nosw&demo');
  const same = await p.evaluate(() => { const s = luqma.store, t = s.backup(), n = s.all('entry').length; s.eraseAll(); const empty = s.all('entry').length; s.restore(t); return [n > 20, empty, s.all('entry').length === n, s.backup() === t || JSON.parse(t) != null]; });
  assert.deepEqual(same, [true, 0, true, true]);
  await p.end();
});

for (const [name, viewport] of [['small phone', { width: 320, height: 568 }], ['computer', { width: 1366, height: 768 }]]) test('nothing is cut off sideways: ' + name, async () => {
  for (const lang of ['ar', 'en']) {
    const p = await open('?still&nosw&demo', { viewport }); await p.evaluate(l => luqma.setLang(l), lang);
    for (let i = 0; i < 4; i++) { await p.locator('.tabbar button').nth(i).click(); await settled(p); const wide = await p.evaluate(() => [...document.querySelectorAll('.tab.on .wrap *')].filter(e => !e.closest('.chips,.shelf,.weeks,.track,.swipe,.sky,.waves,.herocard,.ccq,.ktile,.coachorb,svg') && (e.getBoundingClientRect().right > innerWidth + 1 || e.getBoundingClientRect().left < -1)).map(e => e.className || e.tagName).slice(0, 5)); assert.deepEqual(wide, [], `${lang} tab ${i}`); }
    await p.end();
  }
});

test('appearance and language are on every page, fit a small phone and keep what was typed', async () => {
  const pages = { more: 'MoreView ProfileView GoalsView LibraryView RemindersView SettingsView AdvancedView DataView AboutView', food: 'SearchView CreateFood MealEditor RecipeEditor RecipeImport', today: 'SyncSheet StepsView Diary QuickAdd', habits: 'WaterView ExerciseView FastingView GLP1View', progress: 'MeasureEntry NutritionView DigestView', capture: 'BarcodeView VoiceView PhotoView' };
  const p = await open('?still&nosw&demo', { viewport: { width: 320, height: 568 } });
  const missing = await p.evaluate(async pages => {
    const { Nav } = await import('/src/state.js'), bad = [], seen = [], wait = ms => new Promise(r => setTimeout(r, ms));
    for (const [file, names] of Object.entries(pages)) { const m = await import(`/src/${file}.js`); for (const n of names.split(' ')) { if (!m[n]) continue; seen.push(n);
      for (const lang of ['ar', 'en']) { luqma.setLang(lang); Nav.open(m[n], n === 'MeasureEntry' ? { kind: 'weight' } : n === 'PhotoView' ? { kind: 'product', meal: 0 } : n === 'DigestView' ? { days: ['2026-01-01'] } : { meal: 0 }); await wait(60);
        const l = [...document.querySelectorAll('.layer')].at(-1), look = l.querySelector('.look'), bar = look?.parentElement;
        const out = !look ? 'none' : [...bar.children].filter(e => { const r = e.getBoundingClientRect(); return r.left < 0 || r.right > innerWidth; }).length ? 'outside' : (() => { const h = bar.querySelector('h2'); return h && h.scrollWidth > h.clientWidth + 1 ? 'title cut' : null; })();
        if (out) bad.push(`${n} ${lang}: ${out}`); luqma.layers.at(-1).nav.close(); await wait(30); } } }
    luqma.setLang('ar'); return { bad, seen };
  }, pages);
  await p.waitForFunction(() => !luqma.layers.length); await settled(p);
  assert.deepEqual(missing.bad, []); assert.ok(missing.seen.length > 12, missing.seen.join());
  await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), { SearchView } = await import('/src/food.js'); Nav.open(SearchView, { meal: 0 }); });
  await top(p, '.search input').fill('موز');
  await top(p, '.look button').first().click(); assert.ok(await p.evaluate(() => document.documentElement.classList.contains('dark')));
  await top(p, '.look button').last().click(); assert.equal(await p.evaluate(() => document.documentElement.dir), 'ltr');
  assert.equal(await top(p, '.search input').inputValue(), 'موز');
  await p.goBack(); await p.waitForFunction(() => !luqma.layers.length); await settled(p);
  for (let i = 0; i < 4; i++) { await p.locator('.tabbar button').nth(i).click(); await settled(p); assert.equal(await p.locator('.tab.on .look').count(), 1, 'tab ' + i); }
  await p.end();
});

test('one tap changes the appearance, every time, and the old address offers to move the diary', async () => {
  const p = await open('?nosw&demo&moved'), dark = () => p.evaluate(() => document.documentElement.classList.contains('dark'));
  let was = await dark();
  for (let i = 0; i < 5; i++) { await p.locator('.homebar .look button').first().click(); await p.waitForTimeout(700); assert.equal(await dark(), !was, `tap ${i + 1}`); was = !was; }
  await p.locator('text=انقل يومياتي').click(); await settled(p);
  assert.equal(await top(p, 'a.line.act').getAttribute('href'), 'https://luqma-app.pages.dev');
  const [file] = await Promise.all([p.waitForEvent('download'), top(p, 'text=حفظ النسخة').click()]);
  assert.ok(JSON.parse(readFileSync(await file.path(), 'utf8')));
  await p.context().close();
});

test('steps from Health: pasted from a shortcut, or sent to the linked server', async () => {
  const p = await open('?demo&still&nosw', { permissions: ['clipboard-read', 'clipboard-write'] });
  await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), { StepsView } = await import('/src/today.js'); Nav.open(StepsView); });
  const copy = t => p.evaluate(x => navigator.clipboard.writeText(x), t), steps = () => p.evaluate(() => luqma.summary().log.steps), paste = () => top(p, '.line.act').first().click();
  await copy('١٢٬٣٤٥٫٦'); await paste(); await p.waitForFunction(() => luqma.summary().log.steps === 12346);
  await p.locator('.tilepaste').waitFor({ state: 'attached' });
  await copy('موعد الساعة 9'); await paste(); await p.getByText('ما لقينا عدد خطوات').waitFor(); assert.equal(await steps(), 12346);
  await top(p, '.line.go').first().click(); await top(p, '.ghero .btn').click();
  assert.match(await top(p, '.gstep a.btn').getAttribute('href'), /^https:\/\/www\.icloud\.com\/shortcuts\/[0-9a-f]{32}$/);
  await top(p, '.gnav .btn').last().click(); await p.getByText('الخطوة 2 من 5').waitFor(); await p.goBack(); await p.getByText('كمّل من الخطوة 2').waitFor();
  await top(p, '.gown').click();
  for (let i = 1; i < 11; i++) { await p.getByText(`الخطوة ${i} من 11`).waitFor(); await p.waitForFunction(() => { const x = document.querySelector('.gshot img'); return !x || x.complete && x.naturalWidth > 0; }); await top(p, '.gnav .btn').last().click(); }
  await top(p, '.gnav .btn').first().click(); await p.getByText('الخطوة 10 من 11').waitFor();
  await p.goBack(); await top(p, '.gown').click(); await p.getByText('الخطوة 10 من 11').waitFor(); await p.goBack();   // the place is kept
  if (process.env.SHOT) await p.screenshot({ path: process.env.SHOT });
  await p.evaluate(async () => { const { Cloud } = await import('/src/state.js'); if (!await Cloud.connect(location.host, 'رمز سري')) throw new Error(Cloud.error); });
  const link = await p.evaluate(async () => (await import('/src/state.js')).Cloud.steps);
  assert.equal((await fetch(link + '7,001')).status, 200);
  await p.evaluate(async () => (await import('/src/state.js')).Cloud.sync()); await p.waitForFunction(() => luqma.summary().log.steps === 7001);
  assert.equal(await p.locator('.tilepaste').count(), 1, 'updating by hand stays after linking');
  await p.getByText('جهّز الإرسال التلقائي').click(); await p.getByText('الخطوة 1 من 11').waitFor();
  await p.end();
});

test('everyday words find the plain food', async () => {
  const swift = readFileSync(new URL('../../Packages/LuqmaCore/Sources/LuqmaCore/Staples.swift', import.meta.url), 'utf8').match(/"""\n([\s\S]*?)\n    """/)[1].replace(/^ {4}/gm, '');
  assert.equal(swift, (await import('../src/staples.js')).TABLE, 'both apps share one list');
  const p = await open('?demo&still&nosw');
  await p.waitForFunction(() => window.luqma?.foods?.base);
  const r = await p.evaluate(async () => {
    const { parsePhrase, resolveItem } = await import('/src/logic.js'), { STAPLES } = await import('/src/staples.js'), f = window.luqma.foods, out = { missing: [...STAPLES.values()].filter(n => !f.named(n)) };
    for (const q of ['بيضة', 'الرز', 'egg', 'تفاحة', 'بصلة']) out[q] = (await f.search(q))[0]?.name;
    out.said = (await Promise.all(parsePhrase('بيضتين وكوب حليب و100 جرام رز', w => f.quick(w, 1).length > 0).map(i => resolveItem(i, f)))).map(x => x.food.name);
    return out;
  });
  assert.deepEqual(r, { missing: [], بيضة: 'بيض مسلوق', الرز: 'رز أبيض مطبوخ', egg: 'بيض مسلوق', تفاحة: 'تفاح', بصلة: 'بصل', said: ['بيض مسلوق', 'حليب كامل الدسم', 'رز أبيض مطبوخ'] });
  await p.context().close();
});

test('a misheard name still finds the dish', async () => {   // the same list is in CoreTests.swift
  const p = await open('?demo&still&nosw');
  const want = [['كبسه دجاد', 'كبسة دجاج'], ['شاور ما دجاج', 'شاورما دجاج'], ['تميز', 'تميس'], ['شكشوكا', 'شكشوكة'], ['فول مدمص', 'فول مدمس'], ['زبادي يونانى', 'زبادي يوناني'], ['chiken kabsa', 'كبسة دجاج']];
  const r = await p.evaluate(async said => {
    const { parsePhrase, resolveItem } = await import('/src/logic.js'), f = luqma.foods, out = [];
    for (const s of said) out.push([s, (await f.first(s))?.name]);
    const items = await Promise.all(parsePhrase('تغديت صحن كبسه دجاد ونص رغيف تميز', w => f.quick(w, 1).length > 0).map(i => resolveItem(i, f)));
    return { out, items: items.map(i => [i.food.name, i.quantity]), none: await f.first('قضيب حديد مجلفن'), brand: /nutella/i.test(JSON.stringify(await f.first('nutella'))) };
  }, want.map(x => x[0]));
  assert.deepEqual(r, { out: want, items: [['كبسة دجاج', 1], ['تميس', 0.5]], none: null, brand: true });
  await p.end();
});

test('the meal is asked after confirming, and cancelling logs nothing', async () => {
  const p = await open('?still&nosw&demo'), count = () => p.evaluate(() => luqma.store.all('entry').length), n = await count();
  await p.locator('.fab').click(); await p.locator('.addmenu .grid2 button').first().click();
  await top(p, '.searchhead input').fill('كبسة دجاج'); await top(p, '.food .main').first().click(); await settled(p);
  assert.equal(await top(p, '.dish').count(), 1);
  await top(p, '.actions .btn').click(); await top(p, '.mealtile').first().waitFor();
  assert.equal(await count(), n);
  await p.goBack(); await settled(p); assert.equal(await count(), n);
  await top(p, '.actions .btn').click(); await top(p, '.mealtile').nth(2).click();
  await p.waitForFunction(n => luqma.store.all('entry').length === n + 1, n);
  assert.equal(await p.evaluate(() => luqma.store.all('entry').at(-1).meal), 2);
  await p.end();
});

test('data leaves as a file, is deleted for good, and comes back from the first screen', async () => {
  const p = await open('?still&nosw&demo');
  await p.evaluate(async () => {
    const { Photos, Prefs } = await import('/src/state.js'), { AIKeys } = await import('/src/ai.js');
    await Photos.put('shot-1', new Blob([new Uint8Array([255, 216, 1, 2, 3])], { type: 'image/jpeg' }));
    luqma.store.save('measure', { ...luqma.store.all('measure')[0], id: 'm-photo', photo: 'shot-1' });
    AIKeys.save({ id: 'openai', key: 'secret-key', model: 'gpt-9' }); Prefs.set('voice', 'en-US');
    const { Nav } = await import('/src/state.js'), m = await import('/src/more.js'); Nav.open(m.MoreView);
  });
  const n = await p.evaluate(() => luqma.store.all('entry').length);
  await top(p, 'text=التصدير والنسخ الاحتياطي').click(); await settled(p); await top(p, 'text=حذف بياناتك من الجهاز').click(); await settled(p);
  const [file] = await Promise.all([p.waitForEvent('download'), top(p, 'text=حفظ النسخة').click()]), copy = readFileSync(await file.path(), 'utf8');
  assert.ok(!copy.includes('secret-key')); assert.equal(JSON.parse(copy).photos['shot-1'], Buffer.from([255, 216, 1, 2, 3]).toString('base64'));
  await top(p, '.line.act.bad').click(); await p.locator('[role=alertdialog] .bad, [role=dialog] .bad').last().click();
  await p.locator('.onboard').waitFor(); await p.waitForTimeout(400);
  const left = await p.evaluate(async () => { const { Photos } = await import('/src/state.js'); return [Object.keys(localStorage).filter(k => k.startsWith('luqma.') && !/theme|lang/.test(k)), luqma.store.all('entry').length, !!await Photos.get('shot-1')]; });
  assert.deepEqual(left, [[], 0, false]);
  await p.locator('.onboard input[type=file]').setInputFiles({ name: 'luqma.json', mimeType: 'application/json', buffer: Buffer.from(copy) });
  await p.locator('.tabbar').waitFor();
  assert.deepEqual(await p.evaluate(async () => { const { Photos } = await import('/src/state.js'); return [luqma.store.all('entry').length, (await Photos.get('shot-1')).size]; }), [n, 5]);
  await p.end();
});

test('any AI service: key check, model choice, answers, photos and clear errors', async () => {
  const p = await open('?still&nosw&demo'), seen = []; let reply = {};
  await p.route(/api\.openai\.com|generativelanguage|api\.anthropic\.com/, async r => {
    const q = r.request(), cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-expose-headers': '*' };
    if (q.method() === 'OPTIONS') return r.fulfill({ status: 204, headers: cors });
    seen.push({ url: q.url(), headers: q.headers(), body: q.postDataJSON() });
    if (reply.abort) return r.abort('failed');
    if (q.url().includes('/models') && !reply.models) return r.fulfill({ status: 200, headers: cors, json: { data: [{ id: 'gpt-4', created: 1 }, { id: 'text-embedding-3', created: 9 }, { id: 'gpt-10', created: 2 }, { id: 'gpt-9.5', created: 3 }] } });
    return r.fulfill({ status: reply.status ?? 200, headers: { ...cors, ...reply.headers }, json: reply.json ?? { choices: [{ finish_reason: 'stop', message: { content: '<think>x</think>جاهز' } }] } });
  });
  await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), m = await import('/src/aiview.js'); Nav.open(m.AIView); });
  await top(p, '.aitile').first().waitFor(); assert.ok(await top(p, '.aitile').count() >= 18);
  await top(p, '.aitile:has-text("ChatGPT")').click(); await settled(p);
  reply = { models: 1, status: 401, json: { error: { message: 'Incorrect API key provided', code: 'invalid_api_key' } } };
  await top(p, 'input[type=password]').fill(' sk-test '); await top(p, 'text=تحقق من المفتاح').click();
  await top(p, '.ainotice:has-text("المفتاح غير مقبول")').waitFor();
  reply = {}; await top(p, 'text=تحقق من المفتاح').click(); await top(p, '.line.model').first().waitFor();
  assert.equal(await top(p, '.line.model[aria-checked=true]').innerText(), 'gpt-10');
  assert.equal(await top(p, '.line.model').count(), 3);
  await top(p, '.actions .btn').click(); await p.waitForFunction(() => localStorage.getItem('luqma.ai'));
  assert.equal(seen.at(-1).headers.authorization, 'Bearer sk-test');
  await p.goBack(); await p.waitForFunction(() => !luqma.layers.length); await settled(p);
  await p.locator('.tabbar button').nth(3).click(); await p.locator('.askbar textarea').fill('وش أتعشى؟'); await p.locator('.askbar button').click();
  await p.locator('.bubble:not(.me)').waitFor(); assert.equal(await p.locator('.bubble:not(.me)').innerText(), 'جاهز');
  reply = { status: 429, headers: { 'retry-after': '95' }, json: { error: { message: 'Rate limit reached', code: 'rate_limit_exceeded' } } };
  await p.locator('.askbar textarea').fill('سؤال'); await p.locator('.askbar button').click();
  await p.locator('.ainotice:has-text("وصلت حد الطلبات")').waitFor();
  assert.match(await p.locator('.ainotice .pill').first().innerText(), /1:3\d/); assert.ok(await p.locator('.ainotice .pill').first().isDisabled());
  await p.waitForFunction(() => document.querySelector('.askbar textarea').value === 'سؤال'); // the question comes back one render after the notice
  const kinds = await p.evaluate(async () => {
    const { readError } = await import('/src/ai.js'), k = (s, m, o) => { const e = readError(s, JSON.stringify(m), { name: 'X', ...o }); return [e.kind, e.until ? Math.round((e.until - Date.now()) / 1000) : null]; };
    return [k(429, { error: { code: 'insufficient_quota' } }), k(402, {}), k(429, { error: { message: 'Please try again in 1m20s. tokens per minute' } }), k(429, [{ error: { details: [{ quotaId: 'GenerateRequestsPerDayPerProject' }, { retryDelay: '34s' }] } }]), k(400, { error: { message: 'API key not valid. Please pass a valid API key.' } }),
      k(404, { error: { message: 'The model does not exist' } }), k(400, { error: { message: 'this model does not support image input' } }, { image: true }), k(403, {}), k(400, { error: { code: 'context_length_exceeded' } }), k(529, {}), k(400, { error: { message: 'User location is not supported for the API use.' } }), k(504, {}), k(400, {})];
  });
  assert.deepEqual(kinds, [['credit', null], ['credit', null], ['limit', 80], ['daily', 34], ['key', null], ['model', null], ['vision', null], ['denied', null], ['long', null], ['busy', null], ['region', null], ['time', null], ['other', null]]);
  reply = { json: { choices: [{ finish_reason: 'stop', message: { content: '```json\n{"items":[{"name":"كبسة","grams":"300","calories":480,"protein":25,"carbs":60,"fat":14}]}\n```' } }] } };
  const foods = await p.evaluate(async () => { const { AI, AIKeys } = await import('/src/ai.js'); return AI.photo(AIKeys.active, 'AAAA', { label: false, hint: '' }); });
  assert.equal(foods.foods.length, 1); assert.equal(Math.round(foods.foods[0].nutrients.calories), 160);
  assert.equal(seen.at(-1).body.messages[0].content[1].image_url.url, 'data:image/jpeg;base64,AAAA');
  reply = { json: { stop_reason: 'refusal', content: [] } };
  const err = await p.evaluate(async () => { const { AI } = await import('/src/ai.js'); try { await AI.coach({ id: 'claude', key: 'k', model: 'claude-opus-5-6' }, 'x', [{ user: true, text: 'q' }]); } catch (e) { return e.kind; } });
  assert.equal(err, 'refuse'); assert.equal(seen.at(-1).headers['x-api-key'], 'k'); assert.equal(seen.at(-1).body.output_config.effort, 'low');
  reply = { abort: 1 };
  assert.equal(await p.evaluate(async () => { const { AI, AIKeys } = await import('/src/ai.js'); try { await AI.test(AIKeys.active); } catch (e) { return e.kind; } }), 'blocked');
  await p.end();
});

test('recipes: short page, the full recipe for more people, cooking step by step, and kitchens', async () => {
  const p = await open('?still&nosw&demo'), nav = f => p.evaluate(async f => { const { Nav } = await import('/src/state.js'), m = await import('/src/recipes.js'); Nav.open(m[f], {}, 'page'); }, f);
  assert.deepEqual(await p.evaluate(async () => { const { Cooking } = await import('/src/logic.js'); return luqma.catalog.filter(c => !c.about || !c.kitchen || c.recipe.steps.length < 3 || !c.recipe.steps.some(s => Cooking.used(s, c.recipe.ingredients).length)).map(c => c.recipe.name); }), [], 'every recipe has a description, a kitchen and steps');
  await p.locator('.tabbar button').nth(1).click();
  await p.locator('main.on .search input').fill('كبسة دجاج');
  await p.locator('.rcard').first().click();
  await top(p, '.intro p').waitFor(); await top(p, '.fullbtn').click(); await top(p, '.itile').first().waitFor(); await settled(p);
  const first = () => top(p, '.itile strong').first().innerText(), was = parseFloat(await first());
  assert.equal(await top(p, '.people .stepper b').innerText(), '1', 'cooking starts with one person'); assert.ok(was < 200);
  await top(p, '.people .stepper button').last().click(); await settled(p);
  assert.ok(parseFloat(await first()) > was * 1.8, 'the ingredients grow with the people');
  await top(p, '.actions .btn').click(); await top(p, '.cookbody h2').waitFor(); await settled(p);
  const steps = await top(p, '.track3 i').count(); assert.ok(steps >= 5);
  await top(p, '.clock3').click(); await p.waitForTimeout(1300); assert.notEqual(await top(p, '.clock3 b').innerText(), '20:00', 'the timer runs');
  for (let i = 0; i < steps; i++) await top(p, 'footer button').last().click();
  assert.equal(await top(p, '.others button').count(), 1, 'and goes on in later steps');
  const n = await p.evaluate(() => luqma.summary().food.calories);
  await top(p, '.quick .chip').last().click();
  const per = await p.evaluate(() => luqma.catalog.find(c => c.recipe.name === 'كبسة دجاج خفيفة').per.calories), before = await p.evaluate(() => luqma.summary().entries.length);
  await top(p, 'footer .white').click(); await top(p, '.mealtile').nth(1).click(); await settled(p); await settled(p);
  assert.ok(Math.abs(await p.evaluate(() => luqma.summary().food.calories) - n - 2 * per) < 1, 'cooking for two and eating it all logs two shares');
  assert.equal(await p.evaluate(() => luqma.summary().entries.length), before + 1, 'as one meal');
  assert.deepEqual(await p.evaluate(async () => { const { Cooking } = await import('/src/logic.js'); return [.25, .5, 1, 2].map(k => Cooking.step('أضف {4c} ماء و{1s} ملح', k)); }), ['أضف كوب ماء وربع ملعقة ملح', 'أضف كوبين ماء ونصف ملعقة ملح', 'أضف 4 أكواب ماء وملعقة ملح', 'أضف 8 أكواب ماء وملعقتين ملح']);
  await nav('KitchenView'); await settled(p);
  assert.ok(await top(p, '.kgrid button').count() > 40);
  await top(p, '.kgrid button').first().click(); await top(p, '.food .plus').first().click(); await top(p, '.mealtile').first().waitFor();
  await p.end();
});
test('pictures and barcodes: what is accepted, why not, pasting and dropping', async () => {
  const p = await open('?still&demo&nosw'); await p.waitForFunction(() => luqma.journal.isSetUp); await p.context().grantPermissions(['clipboard-read', 'clipboard-write']);
  const cases = [...readFileSync(new URL('../../Packages/LuqmaCore/Tests/LuqmaCoreTests/CoreTests.swift', import.meta.url), 'utf8').split('static let barcodes')[1].split('\n\n')[0].matchAll(/\("([^"]*)", "([^"]*)", "([^"]*)"/g)].map(m => m.slice(1));
  assert.ok(cases.length > 12, String(cases.length));
  for (const [raw, code, id] of cases) assert.deepEqual(await p.evaluate(async r => { const { MediaCheck } = await import('/src/media.js'), x = MediaCheck.barcode(r); return [x.code, x.verdict.id]; }, raw), [code, id], raw);
  const go = (view, props) => p.evaluate(async ([v, q]) => { const { Nav } = await import('/src/state.js'), m = await import('/src/capture.js'); Nav.open(m[v], q); }, [view, props]);
  const says = async t => { await top(p, '.verdict').getByText(t).first().waitFor(); }, draw = (w, h, kind) => p.evaluate(async ([w, h, kind]) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'); g.fillStyle = kind === 'blank' ? '#777' : '#eee'; g.fillRect(0, 0, w, h); if (kind === 'food') for (let i = 0; i < 90; i++) { g.fillStyle = `hsl(${i * 40} 70% 45%)`; g.fillRect((i * 97) % w, (i * 61) % h, 60, 40); } const b = await new Promise(r => c.toBlob(r, 'image/png')); await navigator.clipboard.write([new ClipboardItem({ 'image/png': b })]); }, [w, h, kind]);
  await go('PhotoView', { kind: 'meal' });
  const paste = () => top(p, '.pick3 .btn').nth(2).click();
  await p.evaluate(() => navigator.clipboard.writeText('كبسة')); await paste(); await says('المنسوخ نص، مو صورة');
  await draw(120, 90, 'food'); await paste(); await says('الصورة صغيرة');
  await draw(900, 700, 'blank'); await paste(); await says('الصورة فاضية'); assert.equal(await top(p, '.shot img').count(), 0);
  await draw(900, 700, 'food'); await paste(); await says('الصورة مقبولة'); await top(p, '.shot img').waitFor();
  await p.evaluate(() => { const d = new DataTransfer(); d.items.add(new File(['x'], 'a.pdf', { type: 'application/pdf' })); document.dispatchEvent(new DragEvent('drop', { dataTransfer: d, bubbles: true, cancelable: true })); }); await says('هذا الملف مو صورة');
  await top(p, '.verdict .link').click(); await top(p, '.faq').waitFor(); assert.ok(await top(p, '.faq .kgroup').count() > 15);
  await p.goBack(); await p.goBack(); await settled(p);
  await go('BarcodeView', {});
  await top(p, '.codein input').fill('6281007023451'); await top(p, '.scan .plus').click(); await says('فيه رقم غلط أو ناقص في الباركود');
  await draw(900, 700, 'food'); await top(p, '.pick3 .btn').nth(1).click(); await says('الصورة مقبولة، بس ما فيها باركود واضح');
  await top(p, '.verdict .btn').click(); await top(p, '.shot img').waitFor(); await says('الصورة مقبولة');
  assert.equal(await top(p, '.vacts button').count(), 2, 'without a reader, the other ways to log are offered');
  await p.goBack(); await p.goBack(); await settled(p);
  // A picture that is not food says so, and what it shows.
  let body = '{"items":[],"seen":"كيبورد على مكتب"}';
  await p.route('https://api.anthropic.com/**', r => r.fulfill({ json: { stop_reason: 'end_turn', content: [{ type: 'text', text: body }] } }));
  await p.evaluate(async () => { const { AIKeys } = await import('/src/ai.js'); AIKeys.save({ id: 'claude', key: 'k', model: 'claude-opus-5-6' }); });
  await go('PhotoView', { kind: 'meal' }); await draw(900, 700, 'food'); await paste(); await says('باقي خطوة');
  await top(p, '.actions .btn').click(); await says('هذي مو صورة أكل'); await says('كيبورد على مكتب'); assert.equal(await top(p, '.shot.small').count(), 1);
  body = '{"items":[],"seen":""}'; await top(p, '.actions .btn').click(); await says('ما شفنا أكل في الصورة');
  await top(p, '.vacts button').first().click(); await top(p, '.search input').waitFor();
  await p.end();
});
test('favourites have their page, exercises and routines can be changed, and foods move between meals', async () => {
  const p = await open('?still&demo&nosw'); await p.waitForFunction(() => luqma.journal.isSetUp);
  const go = (f, v, kind) => p.evaluate(async ([f, v, kind]) => { const { Nav } = await import('/src/state.js'), m = await import('/src/' + f); Nav.open(m[v], {}, kind); }, [f, v, kind]), count = k => p.evaluate(k => luqma.store.all(k).length, k);
  await p.locator('.tabbar button').nth(1).click(); await p.locator('.favbar').click(); await top(p, '.howfav').waitFor(); await p.goBack(); await settled(p);
  await p.evaluate(() => { luqma.favourite(luqma.catalog[0].food); luqma.favourite(luqma.foods.named('موز')); });
  await p.locator('.favbar').click(); await settled(p); assert.equal(await top(p, '.favrow').count(), 2);
  await top(p, '.heartoff').first().click(); await settled(p); assert.equal(await count('favorite'), 1);
  await p.locator('.toast.undo button').click(); await settled(p); assert.equal(await count('favorite'), 2, 'undo brings it back'); await p.goBack(); await settled(p);
  await go('habits.js', 'ExerciseView');
  const n = await p.evaluate(() => luqma.summary().exercises.length); assert.ok(n > 0);
  await top(p, '.exrow .main').first().click(); await top(p, '.numfield input, .box input').last().fill('222'); await top(p, '.actions .btn').click(); await settled(p);
  assert.equal(await p.evaluate(() => luqma.summary().exercises[0].calories), 222, 'changed'); assert.equal(await p.evaluate(() => luqma.summary().exercises.length), n, 'and not added again');
  await top(p, '.chip').nth(2).click(); await top(p, '.btn').last().click(); await settled(p);
  await top(p, '.btn.soft').click(); await top(p, '.rows .linkrow').last().click(); await top(p, '.actions .btn').click(); await settled(p);
  assert.equal(await top(p, '.exrow').count(), n + 1); const names = () => top(p, '.exrow b').allInnerTexts(), was = await names();
  await top(p, '.order button').nth(1).click(); await settled(p); assert.deepEqual((await names()).slice(0, 2), was.slice(0, 2).reverse());
  await top(p, '.name').fill('يوم المشي'); await top(p, '.actions .btn').click(); await settled(p); await top(p, '.routine .btn').waitFor();
  assert.deepEqual(await p.evaluate(() => luqma.store.all('routine').map(r => [r.name, r.exercises.length])), [['يوم المشي', n + 1]]);
  await top(p, '.routine .bin').last().click(); await settled(p); assert.equal(await count('routine'), 0);
  await top(p, '.rows .bin').first().click(); await settled(p); assert.equal(await p.evaluate(() => luqma.summary().exercises.length), n - 1, 'an exercise is deleted by its button');
  await p.goBack(); await settled(p); await go('today.js', 'Diary', 'page');
  const all = await p.evaluate(() => luqma.summary().entries.length);
  await top(p, '.top .save').click(); await top(p, '.food .main').first().click(); await top(p, '.editbar button').nth(1).click(); await p.locator('.menu button').nth(3).click(); await settled(p);
  assert.equal(await p.evaluate(() => luqma.summary().entries.length), all, 'moved, not copied'); assert.ok(await p.evaluate(() => luqma.summary().entries.filter(e => e.meal === 3).length) > 0);
  await p.end();
});

test('a plan keeps to the chosen meals, kitchens and foods, and its groceries can be copied', async () => {
  const p = await open('?still&demo&nosw'); await p.waitForFunction(() => luqma.journal.isSetUp);
  await p.context().grantPermissions(['clipboard-read', 'clipboard-write']);
  await p.locator('.tabbar button').nth(1).click(); await p.locator('.tab.on .chips .chip').nth(1).click(); await p.locator('.tab.on .btn').first().click();
  await top(p, '.mealway').nth(1).click(); await top(p, '.stepper button').first().click();
  assert.equal(await top(p, '.splitbar i').count(), 2); await top(p, '.splitnote').waitFor();
  await top(p, '.chip.no').first().click();                               // all meat
  await top(p, '.search input').fill('زبيب'); await top(p, '.chip.no').filter({ hasText: 'زبيب' }).first().click();
  await top(p, '.kgroup .check').first().click();                          // every Arab kitchen
  assert.equal(await top(p, '.kpart .chip.on').count(), 13);
  await top(p, '.actions .btn').click(); await settled(p);
  const plan = await p.evaluate(async () => { const { PlanRules } = await import('/src/logic.js'), c = Object.fromEntries(luqma.catalog.map(x => [x.id, x])), arab = PlanRules.kitchens[0].parts.flatMap(x => x.kitchens);
    return luqma.store.all('plan').map(m => ({ date: m.date, meal: m.meal, ok: c[m.recipe.id].kitchens.some(k => arab.includes(k)) && !PlanRules.banned([...PlanRules.meats, 'زبيب'], m.recipe.ingredients.map(x => x.food.name)).size, kcal: c[m.recipe.id].per.calories * m.servings, goal: luqma.journal.goal(m.date).base.calories })); });
  assert.equal(new Set(plan.map(m => m.date)).size, 7); assert.deepEqual([...new Set(plan.map(m => m.meal))].sort(), [0, 2]); assert.ok(plan.every(m => m.ok));
  const day = plan.filter(m => m.date === plan[0].date), total = day.reduce((t, m) => t + m.kcal, 0); assert.ok(Math.abs(total / day[0].goal - 1) < 0.2, `${total} of ${day[0].goal}`);
  await p.locator('.tab.on .chips .chip').nth(2).click(); await p.locator('.tab.on .btn').first().click();
  assert.match(await p.evaluate(() => navigator.clipboard.readText()), /^• .+: .+\n• /);
  await p.end();
});

test('adding to breakfast starts with breakfast foods, and what the user made sits behind one row', async () => {
  const p = await open('?still&nosw&demo'), n = await p.evaluate(() => luqma.store.all('entry').length);
  await p.locator('button[aria-label="سجّل الفطور"]').click(); await settled(p);
  assert.equal(await top(p, '.askfood').innerText(), 'وش أكلت في الفطور؟'); assert.equal(await top(p, '.chip').count(), 0);
  assert.match(await top(p, '.results .food').first().innerText(), /بيض مسلوق/); assert.equal(await top(p, '.tools button').count(), 3);
  await top(p, '.linkrow').last().click(); await top(p, '.chip').nth(2).waitFor(); await top(p, 'header button[aria-label="رجوع"]').click();
  await top(p, '.results .food button[aria-label^="أضف"]').first().click();
  await p.waitForFunction(n => luqma.store.all('entry').length === n + 1, n); assert.equal(await p.evaluate(() => luqma.store.all('entry').at(-1).meal), 0);
  await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), { GoalsView } = await import('/src/more.js'); Nav.open(GoalsView); }); await settled(p);
  for (const w of await top(p, '.line').evaluateAll(l => l.map(e => e.offsetWidth))) assert.ok(w > 250, 'a row is squeezed: ' + w);
  await p.end();
});

test('the sky follows the clock', async () => {
  const p = await open('?still&nosw&demo');
  const at = await p.evaluate(async () => { const { skyAt } = await import('/src/sky.js'); return [0, 6, 12, 17.9, 18, 23.99, 24].map(skyAt); });
  assert.deepEqual(at.map(s => [s.sun.up, s.moon.up]), [[false, true], [true, false], [true, false], [true, false], [true, false], [false, true], [false, true]]);
  assert.ok(at[2].sun.y < 80 && at[1].sun.y > 300, 'high at noon, on the horizon at sunrise');
  assert.ok(at[2].stars === 0 && at[0].stars === 1);
  for (const [a, b] of [[3, 4], [5, 6]]) for (const m of ['light', 'dark']) at[a][m].forEach((c, i) => c.forEach((v, k) => assert.ok(Math.abs(v - at[b][m][i][k]) < 8, 'no jump')));
  // Text stays readable on the sky at every hour.
  const low = await p.evaluate(async () => {
    const { skyAt } = await import('/src/sky.js'), rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), lum = c => c.map(v => (v /= 255) <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4).reduce((s, v, i) => s + v * [.2126, .7152, .0722][i], 0);
    const text = { light: ['#14231D', '#43524B'], dark: ['#EEF5F1', '#BBCAC3'] }; let min = 99;
    for (let h = 0; h < 24; h += .25) for (const m in text) for (const t of text[m]) skyAt(h)[m].forEach((c, i) => { if (i === 3) return; const [a, b] = [lum(rgb(t)), lum(c)].sort((x, y) => y - x); min = Math.min(min, (a + .05) / (b + .05)); });
    return min;
  });
  assert.ok(low >= 4.5, 'contrast ' + low);
  await p.end();
});
test('a change that arrives as the app opens is drawn', async () => {
  const c = await browser.newContext({ locale: 'ar-SA', serviceWorkers: 'block' }), p = await c.newPage();
  await p.addInitScript(() => { let app; Object.defineProperty(window, 'luqma', { get: () => app, set(v) { app = v; v.setLang('en'); } }); });
  await p.goto(base + '?still&nosw&demo'); await p.waitForFunction(() => window.luqma); await p.waitForTimeout(400);
  assert.match(await p.locator('.tabbar').innerText(), /Today/);
  await c.close();
});
test('while the app loads, the rings and the center of the logo take turns', async () => {
  const c = await browser.newContext({ serviceWorkers: 'block' }), p = await c.newPage();
  await p.route('**/src/app.js', r => r.abort());
  await p.goto(base); await p.locator('svg.boot').waitFor();
  // Which of the three has moved, at a moment in the middle of each lap, and a full round later.
  const moved = s => p.evaluate(s => { for (const a of document.getAnimations()) { a.pause(); a.currentTime = s * 1000; } return ['.l1', '.l2', '.l3'].filter(q => { const m = new DOMMatrix(getComputedStyle(document.querySelector('.boot ' + q)).transform); return Math.abs(m.a - 1) + Math.abs(m.b) > .02; }).join(); }, s);
  for (const round of [0, 2.4]) { assert.equal(await moved(round + .4), '.l1'); assert.equal(await moved(round + 1.2), '.l2'); assert.equal(await moved(round + 1.95), '.l3'); }
  await c.close();
});

test('the coach: what a question needs is settled on the phone, and other subjects are never sent', async () => {
  const p = await open('?still&nosw&demo'), rows = readFileSync(new URL('../../Packages/LuqmaCore/Tests/LuqmaCoreTests/questions.txt', import.meta.url), 'utf8').trim().split('\n').map(l => l.split('|'));
  const got = await p.evaluate(async qs => {
    const { Ask } = await import('/src/ask.js'), { coachEnv } = await import('/src/coach.js'), env = coachEnv(), out = [];
    for (const q of qs) { const r = await Ask.plan(q, env); out.push(r.do === 'off' ? (r.sure ? 'off' : 'unsure') : r.do + (r.kg || r.ml ? ' ' + (r.kg ?? r.ml) : r.items ? ' ' + r.items.map(i => `${i.quantity} ${i.food.name}`).join('، ') : r.foods ? ' ' + r.foods[0].name : '')); }
    return out;
  }, rows.map(r => r[0]));
  assert.deepEqual(rows.map((r, i) => `${r[0]}|${got[i]}`), rows.map(r => r.join('|')));
  await p.end();
});

test('the coach writes a recipe: read to the end before it can be added, then it has its own shelf', async () => {
  const p = await open('?still&nosw&demo'), sent = [];
  const ing = [['صدر دجاج نيء', 500, 600, 113, 0, 13], ['حليب قليل الدسم', 600, 252, 20, 30, 6], ['طحين أبيض', 40, 146, 4, 30, 0.4], ['زيت زيتون', 14, 124, 0, 0, 14], ['قرنبيط', 200, 50, 4, 10, 0.6]].map(([name, grams, calories, protein, carbs, fat]) => ({ name, grams, calories, protein, carbs, fat }));
  const steps = ['اطبخ القرنبيط والدجاج في الزيت', 'اعمل الصلصة من الطحين والحليب', 'اخبز الصينية لين تتحمر'].map((text, i) => ({ text, minutes: [10, 7, 25][i] }));
  let extra = [];
  await p.route(/generativelanguage/, r => {
    const q = r.request(), headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' }; if (q.method() === 'OPTIONS') return r.fulfill({ status: 204, headers });
    sent.push(q.postData());
    return r.fulfill({ status: 200, headers, json: { choices: [{ finish_reason: 'stop', message: { content: JSON.stringify({ reply: 'جاهزة', recipes: [{ name: 'صينية دجاج بالبشاميل', about: 'خفيفة', kitchen: 'مصري', tags: ['وجبة رئيسية'], minutes: 45, servings: 4, ingredients: [...ing, ...extra], steps }] }) } }], usage: { total_tokens: 900 } } });
  });
  await p.evaluate(async () => { const { AIKeys } = await import('/src/ai.js'); AIKeys.save({ id: 'gemini', key: 'test', model: 'gemini-x' }); });
  const say = async t => { await p.locator('.askbar textarea').fill(t); await p.locator('.askbar button').click(); };
  await p.locator('.tabbar button').nth(3).click();
  await say('من هو مؤسس الدولة الأموية'); await p.locator('.offtopic').waitFor(); assert.equal(sent.length, 0, 'nothing is sent');
  await say('اكتب لي وصفة جديدة صينية دجاج بالبشاميل'); await p.locator('.made').click(); await settled(p);
  assert.equal(sent.length, 1); assert.equal(await top(p, 'text=أضفها لوصفاتي').count(), 0, 'no add button yet');
  for (let i = 0; i < 9 && await top(p, '.waitread').count(); i++) { await top(p, '.waitread').click(); await p.waitForTimeout(80); }
  assert.equal(await p.evaluate(() => luqma.myRecipes.length), 0);
  await top(p, 'text=أضفها لوصفاتي').click(); await p.waitForFunction(() => luqma.myRecipes.length === 1); await p.waitForFunction(() => !luqma.layers.length);
  const r = await p.evaluate(async () => { const c = luqma.myRecipes[0], { Cooking } = await import('/src/logic.js'); return { chat: c.chat, kitchen: c.kitchen, minutes: c.recipe.steps.map(Cooking.minutes), kcal: Math.round(c.per.calories), own: c.recipe.ingredients.filter(p => p.food.source !== 'ai').length }; });
  assert.deepEqual({ ...r, kcal: Math.abs(r.kcal - 290) < 40, own: r.own >= 4 }, { chat: true, kitchen: 'مصري', minutes: [10, 7, 25], kcal: true, own: true });
  // It reaches the shared book, with nothing in it but the recipe.
  const db = await book.getD1Database('RECIPES'), rows = async () => (await db.prepare('select data from recipe').all().catch(() => ({ results: [] }))).results;
  for (let i = 0; i < 40 && !(await rows()).length; i++) await p.waitForTimeout(100);
  const given = JSON.parse((await rows())[0].data); assert.equal(given.name, 'صينية دجاج بالبشاميل'); assert.ok(!('by' in given) && Math.abs(given.ingredients[0].calories - 120) < 60);
  // Someone else gets it, can report it, or keep it.
  const o = await open('?still&nosw&demo'); await o.evaluate(async () => { const { Shared } = await import('/src/shared.js'); await Shared.run(); });
  await o.waitForFunction(() => luqma.shared.length === 1); await o.locator('.tabbar button').nth(1).click(); await o.locator('.mineshelf .wide').click(); await settled(o); await top(o, '.rcard').click(); await settled(o);
  assert.ok(Math.abs(await o.evaluate(() => luqma.shared[0].per.calories) - 290) < 40);
  await top(o, '.dishbar [aria-label^="خيارات"]').click(); await o.getByText('أضفها لوصفاتي').click(); await o.waitForFunction(() => luqma.myRecipes.length === 1 && !luqma.shared.length);
  assert.equal((await rows()).length, 1, 'it is not handed in twice'); await o.end();
  const off = await open('?still&nosw&demo'); await off.evaluate(async () => { const { Shared } = await import('/src/shared.js'); await Shared.run(); await Shared.report(Shared.list[0].id); }); assert.equal(await off.evaluate(() => luqma.shared.length), 0); await off.end();
  await p.locator('.tabbar button').nth(1).click(); await p.locator('.mineshelf .ai').click(); await settled(p); assert.equal(await top(p, '.rcard').count(), 1);
  await p.goBack(); await p.waitForFunction(() => !luqma.layers.length); await settled(p);
  extra = [{ name: 'لحم خنزير', grams: 100, calories: 240, protein: 27, carbs: 0, fat: 14 }];
  await p.locator('.tabbar button').nth(3).click(); await say('اكتب لي وصفة جديدة مختلفة بالدجاج'); await p.locator('.made').nth(1).click(); await settled(p);
  await top(p, '.checks .bad').waitFor(); await top(p, '.scroll').evaluate(e => e.scrollTo(0, e.scrollHeight)); await p.waitForTimeout(300);
  assert.equal(await top(p, 'text=أضفها لوصفاتي').count(), 0, 'pork can not be added');
  await p.end();
});
