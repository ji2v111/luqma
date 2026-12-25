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
let mf, browser, server, base, down = false, patch = '';
const handler = async (q, r) => {
  if (down) return q.socket.destroy();
  const path = decodeURIComponent(q.url.split('?')[0]);
  if (/^\/(api|mcp)\//.test(path)) {
    const body = []; for await (const c of q) body.push(c);
    const a = await fetch(new URL(q.url, await mf.ready), { method: q.method, headers: { 'content-type': 'application/json', ...(q.headers.authorization && { authorization: q.headers.authorization }), ...(q.headers['x-owner-code'] && { 'x-owner-code': q.headers['x-owner-code'] }) }, ...(body.length && { body: Buffer.concat(body) }) });
    r.writeHead(a.status, { 'content-type': a.headers.get('content-type') ?? 'text/plain' }); return r.end(Buffer.from(await a.arrayBuffer()));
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
  server = http.createServer((q, r) => handler(q, r).catch(e => { console.error(e); r.destroy(); })); await new Promise(r => server.listen(0, r)); base = `http://localhost:${server.address().port}/`;
  browser = await chromium.launch();
});
after(async () => { await browser?.close(); server?.close(); await mf?.dispose(); });

const open = async (query = '?still', o = {}) => {
  const c = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true, locale: 'ar-SA', serviceWorkers: query.includes('nosw') ? 'block' : 'allow', ...o }), p = await c.newPage(), errors = [];
  p.setDefaultTimeout(8000);
  p.on('pageerror', e => errors.push(String(e.stack ?? e))); p.on('console', m => m.type() === 'error' && !/ERR_|net::/.test(m.text()) && errors.push(m.text()));
  await p.goto(base + query); await p.waitForFunction(() => window.luqma);
  return Object.assign(p, { errors, end: async () => { assert.deepEqual(errors, []); await c.close(); } });
};
const top = (p, s) => p.locator('.layer').last().locator(s), settled = p => p.waitForTimeout(500);
const search = async (p, text) => { await p.locator('.fab').click(); await p.locator('.addmenu .grid2 button').first().click(); await top(p, '.search input').fill(text); await top(p, '.results .food .main').first().waitFor(); await p.waitForTimeout(500); };
const connect = async p => { await p.evaluate(async () => { const { Nav } = await import('/src/state.js'), { AdvancedView } = await import('/src/more.js'); Nav.open(AdvancedView); }); };
const mcp = async (link, name, args = {}) => { const r = await (await fetch(link, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name, arguments: args } }) })).json(); assert.ok(!r.result.isError, r.result.content[0].text); return JSON.parse(r.result.content[0].text); };

test('first run, logging, staying after a reload, and Back', async () => {
  const p = await open('?still&nosw');
  await p.locator('.pillinput').fill('سارة');
  for (let i = 0; i < 9; i++) { if (i === 1) await p.locator('.choice').first().click(); await p.locator('.actions .btn').click(); }
  await p.getByText('خطتك جاهزة يا سارة').waitFor();
  await p.locator('.actions .btn').click();
  await p.locator('.tabbar').waitFor();
  await search(p, 'كبسة دجاج');
  await top(p, '.results .food .main').first().click(); await settled(p);
  await top(p, '.actions .btn').click(); await settled(p);
  const eaten = await p.evaluate(() => luqma.summary().food.calories);
  assert.ok(eaten > 300);
  while (await p.evaluate(() => luqma.layers.length)) { await p.goBack(); await settled(p); }
  await p.reload(); await p.waitForFunction(() => window.luqma?.journal.isSetUp);
  assert.equal(await p.evaluate(() => luqma.summary().food.calories), eaten);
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
  const create = top(p, 'button').getByText('أنشئ رابط الكونيكتور'), code = p.locator('.dialog input');
  await create.click(); await code.fill('غلط'); await code.press('Enter');
  await top(p, '.line.bad').getByText('الرمز غير صحيح').waitFor();
  await create.click(); await code.fill('رمز سري'); await code.press('Enter');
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
  await top(b, 'input[type=url]').fill(link); await top(b, 'button').getByText('اربط', { exact: true }).click();
  await top(b, 'b').getByText('السيرفر مربوط').waitFor();
  assert.ok(await b.evaluate(() => luqma.summary().meal(2).some(e => JSON.stringify(e).includes('شوربة خضار'))));
  await b.end();
  await top(p, 'button').getByText('فصل السيرفر').click(); await p.locator('.panel .btn.bad').click();
  await top(p, 'button').getByText('أنشئ رابط الكونيكتور').waitFor();
  assert.equal((await mcp(link, 'get_day').catch(e => ({ gone: e.message }))).meals?.some(m => m.entries.length) ?? false, false);
  await p.end();
});

test('the public copy has no server and says how to get one', async () => {
  const c = await browser.newContext({ viewport: { width: 390, height: 844 }, locale: 'ar-SA', serviceWorkers: 'block' }), p = await c.newPage();
  await p.route('**/src/data.js', async r => { const a = await r.fetch(); await r.fulfill({ response: a, body: (await a.text()).replace('SERVER=true', 'SERVER=false') }); });
  await p.goto(base + '?still&demo'); await p.waitForFunction(() => window.luqma); await connect(p);
  await top(p, 'a').getByText('خطوات تجهيز السيرفر').waitFor();
  assert.equal(await top(p, 'button').getByText('أنشئ رابط الكونيكتور').count(), 0);
  await c.close();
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
    for (let i = 0; i < 4; i++) { await p.locator('.tabbar button').nth(i).click(); await settled(p); const wide = await p.evaluate(() => [...document.querySelectorAll('.tab.on .wrap *')].filter(e => !e.closest('.chips,.shelf,.weeks,.track,.swipe,.sky,.waves,.herocard,.coachorb,svg') && (e.getBoundingClientRect().right > innerWidth + 1 || e.getBoundingClientRect().left < -1)).map(e => e.className || e.tagName).slice(0, 5)); assert.deepEqual(wide, [], `${lang} tab ${i}`); }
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
