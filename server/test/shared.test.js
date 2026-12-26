import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { Miniflare, convertV4MiniflareOptions } from 'miniflare';
import { build } from 'esbuild';
import { Alike } from '../src/alike.js';
import { BOOK } from '../src/book.gen.js';

const book = BOOK.recipes.map(([names, foods], i) => ({ id: 'cat:' + i, names, foods: foods.map(([f, g]) => [BOOK.foods[f], g]) }));
let mf, url, n = 0;
before(async () => {
  // The tests say who is calling with a header, and what the model answers with another.
  const entry = `import { shared } from ${JSON.stringify(new URL('../src/shared.js', import.meta.url).pathname)};
    export default { fetch(r, env) { const h = new Headers(r.headers); h.set('cf-connecting-ip', h.get('x-ip') ?? '192.0.2.1'); const say = h.get('x-ai');
      return shared(new Request(r, { headers: h }), h.get('x-none') ? {} : { RECIPES: env.RECIPES, AI: say == null ? undefined : { run: async () => { if (say === 'broken') throw new Error('used up'); return { response: say }; } } }); } };`;
  const out = await build({ stdin: { contents: entry, resolveDir: '/' }, bundle: true, format: 'esm', write: false });
  mf = new Miniflare(convertV4MiniflareOptions({ modules: true, script: out.outputFiles[0].text, d1Databases: ['RECIPES'], compatibilityDate: '2026-12-01' }));
  url = await mf.ready;
});
after(() => mf.dispose());

const ing = (name, grams, calories, protein, carbs, fat) => ({ name, grams, calories, protein, carbs, fat });
const recipe = (more = {}) => ({
  id: 'recipe-' + ++n, name: 'كفتة ديك رومي بالكشمش', about: 'كفتة خفيفة بالفرن', kitchen: 'سعودي', tags: ['وجبة رئيسية', 'غير معروف'], minutes: 40, servings: 2,
  ingredients: [ing('ديك رومي مفروم', 400, 150, 20, 0, 7.5), ing('كشمش', 60, 63, 1.4, 15, 0.4), ing('كزبرة', 20, 23, 2, 3.5, 0.5)],
  steps: ['اخلط الديك الرومي مع الكشمش والكزبرة', 'شكّلها أصابع واخبزها 25 دقيقة'], ...more });
const device = i => 'device-number-' + String(i).padStart(6, '0');
const send = async (r, { d = 1, ip = '192.0.2.1', ai } = {}) => { const x = await fetch(new URL('/api/recipes', url), { method: 'POST', headers: { 'x-ip': ip, ...(ai == null ? {} : { 'x-ai': ai }) }, body: JSON.stringify({ device: device(d), recipe: r }) }); return { status: x.status, ...(await x.json()) }; };
const news = async (after = 0) => (await fetch(new URL('/api/recipes?after=' + after, url))).json();
// Dishes that have nothing in common, to fill the book with.
const odd = i => { const w = ['زرافة', 'بنفسج', 'قطمير', 'سنبلة', 'هدهد', 'مرجان', 'ياقوت', 'صفصاف', 'خزامى', 'غيمة', 'شهاب', 'ضباب', 'عقيق', 'لؤلؤ', 'نرجس', 'ثريا', 'طاووس', 'ذهبي', 'جلنار', 'فستق', 'توليب', 'كرز', 'رمان', 'نجمة', 'وشاح', 'حرير', 'قمر', 'مشمش', 'أقحوان', 'بلوط'][i]; return recipe({ name: `طاجن ${w}`, ingredients: [ing(w, 300, 100, 10, 10, 2.2), ing(`${w}ان مبشور`, 100, 50, 2, 10, 0.2)], steps: [`اغسل ${w} وقطعه`, 'اطبخه 20 دقيقة'] }); };

test('a recipe reaches the others, in only the fields the app shows', async () => {
  const r = recipe({ secret: 'x', owner: 'someone' });
  assert.deepEqual(await send(r), { status: 200, added: true });
  const got = await news();
  assert.equal(got.recipes.length, 1);
  assert.deepEqual(Object.keys(got.recipes[0]).sort(), ['about', 'id', 'ingredients', 'kitchen', 'lang', 'minutes', 'name', 'servings', 'steps', 'tags']);
  assert.deepEqual(got.recipes[0].tags, ['وجبة رئيسية']);
  assert.deepEqual((await news(got.next)).recipes, []);
});

test('repeats stay out, whatever they are called', async () => {
  const r = recipe({ name: 'الكفتة بالكشمش وديك رومي', ingredients: [ing('ديك رومي مفروم', 460, 150, 20, 0, 7.5), ing('كشمش', 45, 63, 1.4, 15, 0.4), ing('كزبرة', 25, 23, 2, 3.5, 0.5), ing('ملح', 3, 0, 0, 0, 0)] });
  assert.equal((await send(r, { d: 2 })).why, 'same');
  // One that every phone already has.
  const [names, foods] = BOOK.recipes.find(x => x[0][0] === 'كبسة دجاج') ?? BOOK.recipes[0];
  const mine = recipe({ name: names[0] + ' بيتية', servings: 4, ingredients: foods.map(([f, g]) => ing(BOOK.foods[f], g * 1.1, 100, 10, 10, 2.2)), steps: foods.map(([f]) => `أضف ${BOOK.foods[f]} وحركه`) });
  assert.equal((await send(mine, { d: 2 })).why, 'same');
});

test('a close one is read by the model, and without it a very close one stays out', async () => {
  const near = () => recipe({ name: 'كفتة رومي بالكشمش والكزبرة', ingredients: [ing('دجاج مفروم', 400, 150, 20, 0, 7.5), ing('كشمش', 60, 63, 1.4, 15, 0.4), ing('كزبرة', 20, 23, 2, 3.5, 0.5)], steps: ['اخلط الدجاج مع الكشمش والكزبرة', 'اخبزها 25 دقيقة'] });
  assert.equal((await send(near(), { d: 3, ai: '1' })).why, 'same');
  const close = () => recipe({ name: 'كفتة ديك رومي بالكشمش والنعناع', ingredients: [ing('ديك رومي مفروم', 300, 150, 20, 0, 7.5), ing('جوافة', 200, 68, 2.6, 14, 1), ing('نعناع', 60, 70, 3.8, 15, 0.9), ing('كشمش', 60, 63, 1.4, 15, 0.4)], steps: ['اخلط الديك الرومي مع الكشمش والنعناع', 'اخبزها 25 دقيقة'] });
  assert.equal((await send(close(), { d: 3, ai: 'broken' })).why, 'same');
  assert.equal((await send(near(), { d: 3, ai: '0' })).added, true);
});

test('what is not a recipe is refused', async () => {
  const bad = async (more, why) => { const x = await send(recipe(more), { d: 'x' + n, ip: '198.51.100.' + n }); assert.equal(x.status, 422, why); assert.equal(x.error, why); };
  await bad({ name: 'زوروا www.example.com' }, 'text');
  await bad({ about: 'اتصل 0501234567' }, 'text');
  await bad({ steps: ['اخلط الديك الرومي مع الكشمش', 'أضف كأس نبيذ واتركه'] }, 'text');
  await bad({ steps: ['خطوة ما لها علاقة', 'خطوة ثانية غريبة'] }, 'steps');
  await bad({ ingredients: [ing('كشمش', 60, 63, 1.4, 15, 0.4)] }, 'ingredients');
  await bad({ ingredients: [ing('كشمش', 60, 500, 1.4, 15, 0.4), ing('ديك رومي', 400, 150, 20, 0, 7.5)] }, 'values');
  await bad({ servings: 1, ingredients: [ing('ديك رومي', 4000, 150, 20, 0, 7.5), ing('كشمش', 60, 63, 1.4, 15, 0.4)] }, 'portion');
  assert.equal((await send('x')).status, 422);
});

test('one device adds five a day, one network twenty-five, and no address is kept', async () => {
  const from = { d: 50, ip: '2001:db8:1:2::1' }, got = [];
  for (let i = 0; i < 6; i++) got.push((await send(odd(i), from)).status);
  assert.deepEqual(got, [200, 200, 200, 200, 200, 429]);
  let last; for (let i = 6; i < 27; i++) last = await send(odd(i), { d: 100 + i, ip: '2001:db8:1:2:ffff::' + i });
  assert.equal(last.status, 429);
  const db = await mf.getD1Database('RECIPES'), { results } = await db.prepare('select * from used').all();
  assert.ok(results.length && !JSON.stringify(results).includes('2001') && !JSON.stringify(results).includes('device-number'));
  // The next day nothing of it is left.
  await db.batch([db.prepare("update salt set day='2020-01-01'"), db.prepare("update used set day='2020-01-01'")]);
  assert.equal((await send(odd(28), from)).added, true);
  assert.equal(await db.prepare("select count(*) as n from used where day='2020-01-01'").first('n'), 0);
});

test('three people hide a recipe', async () => {
  const id = (await news()).recipes[0].id, say = ip => fetch(new URL(`/api/recipes/${id}/report`, url), { method: 'POST', headers: { 'x-ip': ip } });
  for (const ip of ['203.0.113.1', '203.0.113.1', '203.0.113.1', '203.0.113.2']) assert.equal((await say(ip)).status, 200);
  assert.ok((await news()).recipes.some(r => r.id === id));
  await say('203.0.113.3');
  const now = await news();
  assert.ok(!now.recipes.some(r => r.id === id) && now.gone.includes(id));
});

test('a copy of the site without a database says so', async () => assert.equal((await fetch(new URL('/api/recipes', url), { headers: { 'x-none': '1' } })).status, 404));

test('the measure finds made-up repeats of our own recipes and leaves different dishes alone', () => {
  const a = new Alike(book), rnd = (s => () => ((s = (s * 48271) % 2147483647) / 2147483647))(11), add = ['بيتي', 'على طريقتي', 'المميزة', 'اللذيذة'];
  let hit = 0;
  for (const r of book) {
    const foods = r.foods.map(([f, g]) => [f, g * (0.75 + rnd() / 2)]).sort((x, y) => x[1] - y[1]);
    if (foods.length > 3) foods.splice(0, 1);
    if (a.find({ id: 'new', names: [r.names[0] + ' ' + add[Math.floor(rnd() * 4)]], foods })) hit++;
  }
  assert.ok(hit / book.length > 0.97, `${hit} of ${book.length}`);
  const one = (name, ...foods) => ({ id: name, names: [name], foods });
  const s = (x, y) => Alike.score(a.sign(x), a.sign(y)).same;
  const chicken = one('كبسة دجاج', ['صدر دجاج مشوي', 500], ['رز أبيض مطبوخ', 700], ['طماطم', 200], ['بصل', 100]);
  assert.ok(!s(chicken, one('كبسة لحم', ['لحم غنم مطبوخ', 500], ['رز أبيض مطبوخ', 700], ['طماطم', 200], ['بصل', 100])));
  assert.ok(s(one('روبيان بالثوم', ['روبيان', 300], ['ثوم', 20], ['زبدة', 30]), one('جمبري بالثوم', ['جمبري', 280], ['ثوم', 25], ['زبدة', 25])));
});
