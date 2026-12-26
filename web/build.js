// Makes web/dist, the folder Cloudflare serves. No packages needed: run `node web/build.js` with Node 22.13 or later.
import { mkdirSync, readFileSync, writeFileSync, rmSync, cpSync, readdirSync, statSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { gzipSync } from 'node:zlib';
import { createHash } from 'node:crypto';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

// Cloudflare Pages gets the public copy: the whole app, without a server behind it.
const server = !process.env.CF_PAGES && !process.env.LUQMA_PUBLIC;
const web = fileURLToPath(new URL('.', import.meta.url)), root = join(web, '..'), dist = join(web, 'dist');
const read = p => readFileSync(join(root, p), 'utf8'), core = 'Packages/LuqmaCore/Sources/LuqmaCore/';
rmSync(dist, { recursive: true, force: true });
for (const d of ['src', 'vendor', 'data', 'dishes', 'guide']) mkdirSync(join(dist, d), { recursive: true });
cpSync(join(web, 'public'), dist, { recursive: true });
cpSync(join(web, 'src'), join(dist, 'src'), { recursive: true });
cpSync(join(web, 'vendor'), join(dist, 'vendor'), { recursive: true });

// Food table: basics (USDA and home dishes) apart from packaged products.
const db = new DatabaseSync(join(root, 'App/Resources/foods.sqlite'), { readOnly: true });
const cell = v => (v == null ? '' : typeof v === 'number' ? String(+v.toFixed(2)) : String(v).replace(/[\t\n]/g, ' '));
const nutrients = 'calories,protein,fat,carbs,fiber,sugar,saturatedFat,transFat,cholesterol,sodium,potassium,calcium,iron,vitaminC,vitaminA';
const pack = (file, where) => {
  const rows = db.prepare(`select ref,name,name_en,brand,src,pop,serving,grams,${nutrients} from food where ${where} order by id`).all();
  writeFileSync(join(dist, 'data', file), gzipSync(rows.map(r => { const v = Object.values(r); for (const i of [1, 2]) v[i] = v[i]?.replace(/(?<!\.)\.$/, ''); if (r.src === 3) v[0] = r.ref.replace(/^off:/, ''); return v.map(cell).join('\t').replace(/\t+$/, m => m); }).join('\n'), { level: 9 }));
  return rows;
};
const basics = pack('basics.bin', 'src<3');
pack('products.bin', 'src=3');

// Text, drawings and recipes come from the iPhone app's own files, so the two never drift apart.
const table = read(core + 'DishArt.swift').split('static let table = """')[1].split('"""')[0].trim().split('\n').map(l => { const i = l.indexOf(':'); return [l.slice(0, i).trim(), l.slice(i + 1).split('|').map(s => s.trim())]; });
const catalog = read(core + 'Recipes.swift').split('static let source = """')[1].split('"""')[0].trim().split('\n').map(l => l.trim()).concat(read('App/Resources/recipes.txt').trim().split('\n')), bookEn = {};
const plan = read(core + 'PlanRules.swift'), block = k => plan.split(`static let ${k} = """`)[1].split('"""')[0].trim().split('\n').map(l => l.trim());
const media = read(core + 'MediaCheck.swift').split('static let table = """')[1].split('"""')[0].trim().split('\n').map(l => l.trim().split('|'));
const asks = read(core + 'AskTables.swift'), told = k => asks.split(`static let ${k} = """`)[1].split('"""')[0].trim().split('\n').map(l => l.trim());
const ask = { words: told('words'), notes: told('notes').map(l => l.split('|')), chat: told('chatRules').join('\n'), recipe: told('recipeRules').join('\n') };
const providers = read(core + 'AI.swift').split('static let table = #"""')[1].split('"""#')[0].trim().split('\n').map(l => { const [id, name = '', base = '', keys = '', prefer = ''] = l.split(/ \| | \|$/).map(s => s.trim().replace(/^\|$/, '')); return { id: id.replace(/ \|.*/, ''), name, base, keys, prefer }; });
const exercises = read(core + 'Exercises.swift');
const cardio = [...exercises.matchAll(/\("([^"]+)", ([\d.]+)\)/g)].map(m => [m[1], +m[2]]);
const strength = [...exercises.split('public static let strength')[1].matchAll(/"([^"]+)"/g)].map(m => m[1]);
const assets = join(root, 'App/Assets.xcassets'), icons = {};
for (const d of readdirSync(assets).filter(d => d.startsWith('icon-'))) {
  const f = readdirSync(join(assets, d)).find(f => f.endsWith('.svg'));
  icons[d.slice(5, -9)] = readFileSync(join(assets, d, f), 'utf8').replace(/^[\s\S]*?<svg[^>]*>|<\/svg>\s*$/g, '');
}
const en = JSON.parse(read('App/Resources/en.json')), untold = [...media, ...ask.notes].flatMap(r => r.slice(2)).filter(t => t && !en[t]);
if (untold.length) throw new Error('no English for: ' + untold.join(' / '));
// What the shared recipe book needs to know a repeat: names in both languages, foods with their weights, and the kitchens.
const foodNames = [...new Set(catalog.flatMap(l => l.split('|')[5].split(';').map(x => x.split('=')[0])))], foodAt = new Map(foodNames.map((f, i) => [f, i]));
writeFileSync(join(root, 'server/src/book.gen.js'), `// Made by web/build.js\nexport const BOOK = ${JSON.stringify({ kitchens: db.prepare('select distinct brand from food where src=1 and brand is not null order by brand').all().map(r => r.brand), foods: foodNames, recipes: catalog.map(l => { const p = l.split('|'); return [[p[0], p[8] ?? en[p[0]]].filter(Boolean), p[5].split(';').map(x => { const [f, g] = x.split('='); return [foodAt.get(f), +g]; })]; }) })};\n`);
// Recipe names are looked up in both languages; the rest of the English is read only when the app is in English.
for (const p of catalog.map(l => l.split('|'))) if (p[8]) {
  const a = p[7].split(';'), b = p[10].split(';'); if (a.length !== b.length) throw new Error('steps: ' + p[0]);
  en[p[0]] = p[8]; bookEn[p[6]] = p[9]; a.forEach((s, i) => { bookEn[s] = b[i]; });
}
writeFileSync(join(dist, 'src/book.en.js'), `export const BOOK_EN=${JSON.stringify(bookEn)};`);
writeFileSync(join(dist, 'src/data.js'), `export const EN=${JSON.stringify(en)};\nexport const DISHES=${JSON.stringify(table)};\nexport const CATALOG=${JSON.stringify(catalog.map(l => l.split('|').slice(0, 8).join('|')))};\nexport const CARDIO=${JSON.stringify(cardio)};\nexport const STRENGTH=${JSON.stringify(strength)};\nexport const ICONS=${JSON.stringify(icons)};\nexport const PROVIDERS=${JSON.stringify(providers)};\nexport const PLAN=${JSON.stringify({ foods: block('foods'), kitchens: block('kitchens') })};\nexport const MEDIA=${JSON.stringify(media)};\nexport const ASK=${JSON.stringify(ask)};\nexport const SERVER=${server};\n`);
for (const f of readdirSync(join(root, 'App/Resources/Guide'))) cpSync(join(root, 'App/Resources/Guide', f), join(dist, 'guide', f.replace(/^guide-/, '')));
for (const f of readdirSync(join(root, 'App/Resources/Dishes'))) cpSync(join(root, 'App/Resources/Dishes', f), join(dist, 'dishes', f.replace(/^dish-/, '')));

// The service worker keeps every file, so the app opens and works without internet from the second visit on.
const files = [];
(function walk(d) { for (const f of readdirSync(d)) { const p = join(d, f); if (statSync(p).isDirectory()) walk(p); else files.push(p); } })(dist);
const hash = p => createHash('sha256').update(readFileSync(p)).digest('hex').slice(0, 12);
const list = files.filter(p => !/(^|\/)(sw\.js|_headers|.*\.txt)$/.test(relative(dist, p))).map(p => ['/' + relative(dist, p).replaceAll('\\', '/').replace(/^index\.html$/, ''), hash(p)]).sort();
const version = createHash('sha256').update(JSON.stringify(list)).digest('hex').slice(0, 10);
const sw = join(dist, 'sw.js');
writeFileSync(sw, readFileSync(sw, 'utf8').replace('/*FILES*/[]', JSON.stringify(Object.fromEntries(list))).replace('/*VERSION*/', version));
const size = files.reduce((n, p) => n + statSync(p).size, 0);
if (catalog.length < 180 || cardio.length < 40 || strength.length < 30 || providers.length < 15 || table.length < 200 || basics.length < 7000) throw new Error('The Swift sources changed shape: check the patterns in web/build.js');
console.log(`${files.length} files, ${(size / 1e6).toFixed(1)} MB, version ${version}`);
