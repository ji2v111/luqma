// Everything that thinks but does not draw: phrase parsing, recipes, the planner, the coach, dish drawings,
// barcodes from Open Food Facts, recipe pages and the optional Claude API. A port of Packages/LuqmaCore.
import { L, tr, sentences, title, Lang, fold, Fmt, Day, fromRef, newID, NUTRIENTS, SOURCE, per100g, gramIndex, portion, macros4, scale, total, recipePerServing, recipeFood, Goal } from './core.js';
import { PLAN } from './data.js';

// ── Phrases ── "بيضتين وكوب حليب و100 جرام رز" → items
const GRAMS = { gram: 1, ml: 1, kilogram: 1000, liter: 1000, cup: 200, tablespoon: 15, teaspoon: 5, slice: 28, plate: 300, can: 330 };
const HINT = { cup: 'كوب', tablespoon: 'ملعقة كبيرة', teaspoon: 'ملعقة صغيرة', slice: 'شريحة', plate: 'صحن', can: 'علبة' };
const map = o => new Map(Object.entries(o).flatMap(([v, words]) => words.split(' ').map(w => [w, v])));
const NUMBERS = new Map(Object.entries({
  نص: 0.5, نصف: 0.5, ربع: 0.25, ثلث: 1 / 3, واحد: 1, واحده: 1, اثنين: 2, ثنتين: 2, اثنان: 2, ثلاث: 3, ثلاثه: 3, اربع: 4, اربعه: 4, خمس: 5, خمسه: 5, ست: 6, سته: 6, سبع: 7, سبعه: 7,
  ثمان: 8, ثمانيه: 8, تسع: 9, تسعه: 9, عشر: 10, عشره: 10, ميه: 100, مئه: 100, ميتين: 200, عشرين: 20, ثلاثين: 30, خمسين: 50,
  a: 1, an: 1, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, half: 0.5, quarter: 0.25,
}));
const UNITS = map({
  gram: 'غرام جرام جم غ غم g gram grams gr', kilogram: 'كيلو كغ كجم kg', ml: 'مل ml', liter: 'لتر l', cup: 'كوب اكواب كاس كاسه cup cups glass',
  tablespoon: 'tablespoon tablespoons tbsp ملعقه ملاعق', teaspoon: 'teaspoon teaspoons tsp', piece: 'حبه حبات حبوب قطعه قطع piece pieces رغيف فص فصوص',
  slice: 'شريحه شرايح slice slices', plate: 'صحن طبق plate', can: 'علبه can',
});
const DUALS = map({ cup: 'كوبين كاسين', tablespoon: 'ملعقتين', piece: 'حبتين قطعتين رغيفين', slice: 'شريحتين', plate: 'صحنين', can: 'علبتين' });
const NOISE = new Set('من of اكلت شربت كلت تناولت ate had i the some انا اليوم مع with and تقريبا حوالي على بعد فطرت تغديت تعشيت الفطور الغداء الغدا العشاء العشا about'.split(' '));
const FRACTIONS = { '½': 0.5, '¼': 0.25, '¾': 0.75, '⅓': 1 / 3, '⅔': 2 / 3, '⅛': 0.125 };
const isNum = s => /^\d+(\.\d+)?$/.test(s);

function expand(s) {
  let t = '', prev = ' ';
  for (const ch of s) {
    if (FRACTIONS[ch]) { t += ` ${FRACTIONS[ch]} `; prev = ' '; continue; }
    const n = /\p{Nd}/u, l = /\p{L}/u;
    if ((n.test(prev) && l.test(ch)) || (l.test(prev) && prev !== 'و' && n.test(ch))) t += ' ';   // "100g", "100جرام"
    t += ch; prev = ch;
  }
  return t.split(/\s+/).filter(Boolean).flatMap(tok => {
    if (tok === '|') return [tok];
    const i = tok.indexOf('/');
    if (i > 0) { const a = Fmt.parse(tok.slice(0, i)), b = Fmt.parse(tok.slice(i + 1)); if (a != null && b > 0) return [String(a / b)]; }
    const v = Fmt.parse(tok);
    return v != null ? [String(v)] : fold(tok).split(' ').filter(Boolean);
  });
}
function item(words) {
  let qty = null, unit = null;
  const rest = [];
  words.forEach((w, i) => {
    if (!rest.length || i === words.length - 1 || !unit) {
      if (w[0] === '+' && NUMBERS.has(w.slice(1))) { qty = (qty ?? 1) + NUMBERS.get(w.slice(1)); return; }
      if (isNum(w)) { const v = +w; qty = qty == null ? v : qty < 1 || v >= 1 ? qty * v : qty + v; return; }
      if (NUMBERS.has(w)) { qty = (qty ?? 1) * NUMBERS.get(w); return; }
      if (DUALS.has(w)) { qty = (qty ?? 1) * 2; unit = DUALS.get(w); return; }
      if (UNITS.has(w) && !unit) { unit = UNITS.get(w); return; }
    }
    if (w === 'صغيره' && unit === 'tablespoon') { unit = 'teaspoon'; return; }
    if (w === 'كبيره' && unit === 'tablespoon') return;
    if (NOISE.has(w)) return;
    if (!rest.length && qty == null && w.length > 5 && w.endsWith('تين')) { qty = 2; rest.push(w.slice(0, -3)); return; }   // بيضتين → 2 × بيض
    rest.push(w);
  });
  return rest.length ? { quantity: qty ?? 1, unit, query: rest.join(' ') } : null;
}
export function parsePhrase(text, isFood = () => false) {
  const parts = [[]], countable = w => isNum(w) || NUMBERS.has(w) || UNITS.has(w) || DUALS.has(w), last = () => parts[parts.length - 1];
  for (const raw of expand(text.replace(/[،,\n+;؛]/g, ' | '))) {
    if (['|', 'و', 'and', 'with', 'مع'].includes(raw)) { parts.push([]); continue; }
    if (raw.length > 1 && raw[0] === 'و') {
      const rest = raw.slice(1), frac = ['نص', 'نصف', 'ربع'].includes(rest);
      if (countable(rest) && !frac) { parts.push([rest]); continue; }
      if (NUMBERS.has(rest) && last().length) {   // "كوب ونص" adds to the amount; after a food name it starts a new item
        if (last().every(countable)) last().push('+' + rest); else parts.push([rest]);
        continue;
      }
      if (last().length && rest.length > 1 && !isFood(raw)) { parts.push([rest]); continue; }
    }
    last().push(raw);
  }
  return parts.map(item).filter(Boolean);
}
/** One ingredient line, never split. */
export const parseLine = text => { const m = text.search(/[(,،]/); return item(expand(m > 0 ? text.slice(0, m) : text)); };
/** Finds the best food and turns the spoken unit into one of its servings. */
export async function resolveItem(it, foods, extra = []) {
  const q = fold(it.query);
  let f = extra.find(x => fold(x.name) === q) ?? await foods.first(it.query);
  for (let w = it.query.split(' '); !f && w.length > 1;) { w = w.slice(0, -1); f = await foods.first(w.join(' ')); }
  if (!f) return null;
  if (it.unit && it.unit !== 'piece') {
    const hint = HINT[it.unit], i = hint ? f.servings.findIndex(s => s.label.includes(hint)) : -1;
    if (i >= 0) return portion(f, i, it.quantity);
    const g = gramIndex(f);
    if (g >= 0) return portion(f, g, it.quantity * GRAMS[it.unit]);
  }
  return portion(f, 0, it.quantity);
}

// ── Dish drawings ──
let phrases = new Map();
export const setDishes = table => {
  phrases = new Map();
  for (const [kind, list] of table) for (const p of list) { const k = fold(p); if (k && !phrases.has(k)) phrases.set(k, kind); }
};
function findDish(w) {
  const hit = phrases.get(w.join(' '));
  if (hit) return hit;
  const last = w.at(-1), first = w[0], head = w.slice(0, -1);
  for (const [end, sub] of [['ies', 'y'], ['es', ''], ['s', ''], ['ات', 'ه'], ['ات', '']]) {
    if (last.length > end.length + 2 && last.endsWith(end)) { const k = phrases.get([...head, last.slice(0, -end.length) + sub].join(' ')); if (k) return k; }
  }
  if (first.startsWith('ال') && first.length > 4) return phrases.get(w.map(x => (x.startsWith('ال') && x.length > 4 ? x.slice(2) : x)).join(' '));
}
export const isDish = t => !!findDish(t.split(' '));
/** Longest phrase wins. Arabic puts the dish first, English last, USDA before the first comma. */
export function dishKind(name) {
  const arabic = /[\u0600-\u06ff]/.test(name);
  for (const part of name.split(/[,،(\-–]/)) {
    let w = fold(part).split(' ').filter(Boolean);
    if (arabic) { for (let i = 0; i < w.length; i++) for (let n = Math.min(4, w.length - i); n > 0; n--) { const k = findDish(w.slice(i, i + n)); if (k) return k; } } else {
      const cut = w.findIndex(x => ['with', 'in', 'from', 'without'].includes(x));
      if (cut > 0) w = w.slice(0, cut);
      for (let e = w.length; e > 0; e--) for (let n = Math.min(3, e); n > 0; n--) { const k = findDish(w.slice(e - n, e)); if (k) return k; }
    }
  }
  return null;
}
const kinds = new Map();
export function foodKind(f) {
  if (!f) return null;
  const k = f.name + '|' + (f.nameEn ?? '');
  if (!kinds.has(k)) kinds.set(k, dishKind(f.name) ?? (f.nameEn ? dishKind(f.nameEn) : null));
  return kinds.get(k);
}

// ── Recipes and the weekly plan ──
export const TAGS = ['فطور', 'وجبة رئيسية', 'سناك', 'بروتين عالي', 'نباتي', 'سريعة', 'شوربات', 'سلطات', 'حلويات', 'مشروبات'];
export const [BREAKFAST, MAIN, SNACK, HIGH_PROTEIN, VEGETARIAN, QUICK, SOUP, SALAD, SWEET, DRINK] = TAGS;
/** One line of Recipes.swift each; its first comment names the columns. */
/** The book has thousands of recipes made of some hundreds of foods, so each food is read once, and what one page needs of a recipe is worked out when asked. */
export const loadCatalog = (source, foods) => {
  const known = new Map(), food = n => { let k = known.get(n); if (!k) { const f = foods.named(n), g = f ? gramIndex(f) : -1; known.set(n, k = { f, g, one: f?.servings[g]?.multiplier ?? 1, of: Object.entries(f?.nutrients ?? {}) }); } return k; };
  return source.map(line => {
    const [name, tags, kitchen, min, servings, ing, about, steps] = line.split('|'), ingredients = [], per = {}, share = 1 / Math.max(+servings, 0.01);
    for (const s of ing.split(';')) {
      const [n, g] = s.split('='), k = food(n); if (!k.f) return null;
      ingredients.push(portion(k.f, k.g, +g, n));
      for (const [a, v] of k.of) per[a] = (per[a] ?? 0) + v * (k.one * +g);
    }
    for (const a in per) per[a] *= share;
    const kitchens = kitchen.split(','), recipe = { id: 'cat:' + name, name, servings: +servings, ingredients, steps: steps.split(';') };
    let whole; return { id: recipe.id, recipe, kitchen: kitchens[0], kitchens, about, tags: tags.split(','), minutes: +min, per, get food() { return (whole ??= recipeFood(recipe)); } };
  }).filter(Boolean);
};

/** What the cooking pages work out from a recipe's own text. Must stay in step with Cooking.swift. */
const PLAIN = new Set(['صدر', 'فخذ', 'حب', 'جاف', 'كامل', 'قليل', 'الدسم', 'زيتون', 'عربي', 'دوار']);
const said = s => new Set(fold(s).split(' ').flatMap(w => [w, ...['وال', 'بال', 'لل', 'ال', 'و', 'ب'].filter(p => w.startsWith(p) && w.length > p.length + 1).map(p => w.slice(p.length))]));
const measure = (v, cup) => {
  const en = Lang.en;
  // A thin slice of a cup is easier to measure with a spoon, and less than a quarter of a spoon is a pinch.
  if (cup && v < 0.2) { const n = Math.max(1, Math.round(v * 16)); return en ? `${n} tbsp of` : n === 1 ? 'ملعقة كبيرة' : n === 2 ? 'ملعقتين كبيرة' : `${n} ملاعق كبيرة`; }
  const q = Math.round(v * 4) / 4, whole = Math.floor(q), part = ['', '¼', '½', '¾'][(q - whole) * 4], one = cup ? 'كوب' : 'ملعقة';
  if (q < 0.25) return en ? 'a pinch of' : 'رشة';
  if (en) return `${whole || ''}${part} ${cup ? 'cup' : 'spoon'}${q > 1 ? 's' : ''} of`;
  return { 0.25: 'ربع ' + one, 0.5: 'نصف ' + one, 1: one, 2: cup ? 'كوبين' : 'ملعقتين' }[q] ?? (!part && whole <= 10 ? `${whole} ${cup ? 'أكواب' : 'ملاعق'}` : `${whole || ''}${part} ${one}`);
};
/** The number of steps in copied text, in any region's digits: "8,432.5", "٨٬٤٣٢ خطوة". Null for anything else. */
export function stepsIn(text) {
  const t = text.replace(/[٠-٩]/g, d => d.charCodeAt(0) - 0x660).replace(/٫/g, '.').replace(/[٬,](?=\d{3})/g, '').trim(), m = t.match(/^(\d+(?:\.\d+)?)(?: *(?:steps?|count|خطوة|خطوات))?$/i);
  return m && +m[1] <= 200000 ? Math.round(+m[1]) : null;
}
export const Cooking = {
  /** "أضف {4c} ماء" is written for the whole recipe: cups (c) and spoons (s) follow the number of people. */
  step: (text, k = 1) => tr(text).replace(/\{([\d.]+)([cs])\}/g, (_, v, u) => measure(v * k, u === 'c')),
  minutes: step => { const m = step.match(/(\d+) (?:دقيق|دقائق|min)/); return m ? +m[1] : null; },
  used(step, all) {
    const w = said(step);
    return all.filter(p => { const n = fold(p.food.name).split(' ').filter(x => !PLAIN.has(x)); return n.length ? w.has(n[0]) || (['جبن', 'صوص', 'لحم', 'رز'].includes(n[0]) && w.has(n[1])) : w.has(fold(p.food.name)); });
  },
  cooked: name => !name.startsWith('بيض ') && /مطبوخ|مشوي|مسلوق/.test(name),
  /** "رز بسمتي مطبوخ" → "رز بسمتي": a list of ingredients names what you buy. */
  name(f) { const t = title(f); return Lang.en ? t.replace(/^(Cooked|Grilled|Boiled|Baked|Roast) (.)/, (_, a, b) => b.toUpperCase()) : t.replace(/ (مطبوخ|مشوي|مسلوق)ة?$/, ''); },
  /** About how much to weigh before cooking, from the cooked weight a recipe counts with. */
  raw(name, grams) {
    if (!Cooking.cooked(name) || name.includes('خضراء')) return null;
    const k = [['رز', 2.9], ['معكرونة', 2.2], ['نودلز', 2.5], ['عدس', 2.4], ['حمص', 2.4], ['فاصوليا', 2.4], ['برغل', 2.8], ['كينوا', 2.8], ['كسكس', 2.5], ['دجاج', 0.72], ['لحم', 0.72], ['سلمون', 0.8], ['سمك', 0.8], ['هامور', 0.8], ['تونة', 0.8], ['روبيان', 0.8]].find(x => name.includes(x[0]))?.[1];
    return k ? Math.round(grams / k / 10) * 10 : null;
  },
  home(p, grams) {
    const s = p.food.servings[0], label = s?.label.split(' (')[0];
    if (!s || !['حبة', 'ملعقة كبيرة', 'كوب', 'شريحة', 'رغيف'].includes(label) || !(s.multiplier > 0)) return null;
    const n = Math.round(grams / (s.multiplier * 100) * 2) / 2;
    return n >= 0.5 && n <= 24 ? [n, label] : null;
  },
};

const pick = a => a[Math.floor(Math.random() * a.length)];
const SPLIT = w => (w.length > 4 && w.startsWith('ال') ? w.slice(2) : w), wordsOf = t => fold(t).split(' ').map(SPLIT);
/** What can be left out of the plan, and the kitchens in their groups. Both tables are the iPhone app's own. */
export const PlanRules = {
  foods: PLAN.foods.map(l => { const [id, name, words] = l.split('|'), w = words.split(' '); return { id, name, on: new Set(w.filter(x => x[0] !== '-').map(x => SPLIT(fold(x)))), off: new Set(w.filter(x => x[0] === '-').map(x => SPLIT(fold(x.slice(1))))) }; }),
  meats: ['red', 'bird', 'fish', 'sea'],
  kitchens: PLAN.kitchens.reduce((out, l) => { const [name, part, list] = l.split('>'), at = out.at(-1)?.name === name ? out.at(-1) : (out.push({ name, parts: [] }), out.at(-1)); at.parts.push({ name: part, kitchens: list.split(',') }); return out; }, []),
  groups(ingredient) { const w = wordsOf(ingredient); return PlanRules.foods.filter(g => !w.some(x => g.off.has(x)) && w.some(x => g.on.has(x))).map(g => g.id); },
  banned(out, names) { const o = new Set(out); return new Set(o.size ? names.filter(n => o.has(n) || PlanRules.groups(n).some(g => o.has(g))) : []); },
};
const REGION = Object.fromEntries(PlanRules.kitchens.flatMap(g => g.parts.flatMap(p => p.kitchens.map(k => [k, p.name]))));
const USUAL = { 0: 0.25, 1: 0.35, 2: 0.30, 3: 0.10 };
export const planDefaults = () => ({ meals: [0, 1, 2], snacks: 1, sizes: {}, days: 7, minutes: 0, out: [], kitchens: [], skip: [], moreProtein: false, cookTwice: false });
const kindOf = meal => (meal === 0 ? BREAKFAST : meal >= 3 ? SNACK : MAIN), has = (c, ...t) => t.some(x => c.tags.includes(x));
const isSide = (c, meal) => (meal === 0 ? has(c, SNACK, DRINK) && !has(c, BREAKFAST, MAIN) : meal >= 3 ? has(c, DRINK) && !has(c, MAIN) : has(c, SOUP, SALAD, SNACK, SWEET) && !has(c, MAIN, BREAKFAST));
const clamp = (a, lo, hi) => Math.min(hi, Math.max(lo, a));
export const Planner = {
  /** How the day is divided. A meal that is left out is shared among the others by their usual size, so breakfast never grows to the size of lunch. */
  slots(o) {
    const list = [...[...o.meals].sort().map(m => [m, USUAL[m] * (o.sizes[m] ?? 1)]), ...Array.from({ length: o.snacks }, () => [3, USUAL[3]])], sum = list.reduce((t, x) => t + x[1], 0);
    return sum > 0 ? list.map(([meal, w]) => ({ meal, share: w / sum, times: w / sum / USUAL[meal] })) : [];
  },
  /** The recipes that the choices leave. */
  allowed(catalog, o) {
    const banned = PlanRules.banned(o.out, [...new Set(catalog.flatMap(c => c.recipe.ingredients.map(p => p.food.name)))]), places = new Set(o.kitchens);
    return catalog.filter(c => (!o.minutes || c.minutes <= o.minutes) && (!places.size || c.kitchens.some(k => places.has(k))) && !has(c, ...o.skip) && !c.recipe.ingredients.some(p => banned.has(p.food.name)));
  },
  /** Fills every meal of the day on its own share of calories and protein, and hands what one meal missed to the next.
   *  A share too big for one plate gets something beside it before the plate grows. */
  plan(days, goal, catalog, options = {}) {
    const o = { ...planDefaults(), ...options }, ok = Planner.allowed(catalog, o), slots = Planner.slots(o), used = {}, out = [];
    let before = [];
    if (!slots.length || !slots.every(s => ok.some(c => c.tags.includes(kindOf(s.meal))))) return [];
    days.forEach((day, n) => {
      const g = goal(day), again = o.cookTwice && n % 2 === 1, today = [];
      let kcal = 0, protein = 0;
      for (const s of slots) {
        const wantK = g.calories * s.share + kcal, wantP = g.protein * s.share + protein;
        let got = again && (s.meal === 1 || s.meal === 2) ? before.filter(x => x[0] === s.meal).map(x => [x[1], x[2]]) : [];
        if (!got.length) got = Planner.fill(s.meal, wantK, wantP, ok, o, used, new Set(today.map(x => x[1].id)));
        for (const [c, q] of got) { used[c.id] = (used[c.id] ?? 0) + 1; today.push([s.meal, c, q]); out.push({ id: newID(), date: day, meal: s.meal, recipe: c.recipe, servings: q, logged: false }); }
        const sum = k => got.reduce((t, [c, q]) => t + (c.per[k] ?? 0) * q, 0);
        kcal = clamp(wantK - sum('calories'), -200, 200); protein = clamp(wantP - sum('protein'), -10, 25);
      }
      before = today;
    });
    return out;
  },
  /** Dishes for one meal, near the wanted calories and protein. The first is the main one. */
  fill(meal, kcal, protein, ok, o, used = {}, today = new Set()) {
    const mains = ok.filter(c => c.tags.includes(kindOf(meal))), sides = ok.filter(c => isSide(c, meal)), sizes = [0.5, 0.75, 1, 1.25, 1.5];
    if (!mains.length) return [];
    const most = !sides.length ? 0 : meal >= 3 ? (kcal > 300 ? 1 : 0) : kcal > 1000 ? 3 : kcal > 650 ? 2 : kcal > 380 ? 1 : 0;
    let best = null;
    for (let n = 0; n < 500; n++) {
      const p = [[pick(mains), pick(sizes)]];
      for (let k = Math.floor(Math.random() * (most + 1)); k > 0; k--) { const c = pick(sides); if (!p.some(x => x[0] === c) && !(has(c, SWEET) && p.some(x => has(x[0], SWEET)))) p.push([c, pick([0.5, 1, 1, 1.5])]); }
      const sum = k => p.reduce((t, [c, q]) => t + (c.per[k] ?? 0) * q, 0), place = REGION[p[0][0].kitchen];
      let score = Math.abs(sum('calories') - kcal) / Math.max(kcal, 1) * 3 + Math.max(0, protein - sum('protein')) / Math.max(protein, 1) * (o.moreProtein ? 2.5 : 1);
      p.forEach(([c, q], i) => {
        score += (used[c.id] ?? 0) * (i ? 0.12 : 0.3) + (today.has(c.id) ? 1 : 0) + Math.abs(q - 1) * 0.08;
        if (i) score += 0.03 + (has(c, SWEET) ? 0.12 : 0) + (REGION[c.kitchen] === place || c.kitchen === 'صحي ونباتي' ? 0 : 0.1);
      });
      if (!best || score < best.score) best = { score, p };
    }
    // Still short with everything on the table: a bigger plate, but never more than two and a half.
    const p = best.p, have = p.reduce((t, [c, q]) => t + c.per.calories * q, 0), first = p[0][0].per.calories;
    if (have < kcal * 0.88 && first > 0) p[0][1] = Math.min(2.5, Math.round((p[0][1] + (kcal - have) / first) * 4) / 4);
    return p;
  },
  /** Other recipes for a place in the plan, the closest in calories and protein first. */
  options(meal, calories, protein, catalog, o, side = false) {
    const far = c => { const q = Planner.servings(c, calories); return Math.abs(c.per.calories * q - calories) / Math.max(calories, 1) + Math.max(0, protein - (c.per.protein ?? 0) * q) / Math.max(protein, 20) + Math.abs(q - 1) * 0.3; };
    return Planner.allowed(catalog, o).filter(c => (side ? isSide(c, meal) : c.tags.includes(kindOf(meal)))).map(c => [c, far(c)]).sort((a, b) => a[1] - b[1]).map(x => x[0]);
  },
  isSide, kindOf,
  servings: (c, calories) => (c.per.calories > 0 ? clamp(Math.round(calories / c.per.calories * 4) / 4, 0.5, 2.5) : 1),
  /** What to buy: cooked weights go back to what they weigh in the shop. */
  groceries(meals) {
    const t = {};
    for (const m of meals) for (const p of m.recipe.ingredients) t[p.food.name] = (t[p.food.name] ?? 0) + p.quantity * (p.food.servings[p.servingIndex]?.multiplier ?? 1) * 100 * m.servings / Math.max(m.recipe.servings, 0.01);
    const buy = {};
    for (const [name, g] of Object.entries(t)) buy[name] = Cooking.raw(name, g) ?? g;
    return Object.keys(buy).sort((a, b) => a.localeCompare(b, 'ar')).map(name => ({ name, grams: buy[name] }));
  },
  suggestions(catalog, left, limit = 4) {
    if (!(left.calories > 80)) return [];
    const aim = Math.min(left.calories, 650), score = c => Math.abs(aim - c.per.calories) / aim + Math.max(0, Math.min(left.protein, 45) - c.per.protein) / 45;
    return catalog.filter(c => c.per.calories <= left.calories * 1.05).sort((a, b) => score(a) - score(b)).slice(0, limit);
  },
};

// ── Coach ── offline advice worked out from the diary
export const Coach = {
  week(j, day = Day.key()) {
    const days = Day.last(7, day), logged = days.map(d => j.summary(d)).filter(s => s.entries.length), n = logged.length, out = [];
    const say = (tone, title, body) => out.push({ tone, title, body });
    if (n < 2) { say('info', L('نحتاج بيانات أكثر'), L('سجّل أكلك يومين على الأقل هذا الأسبوع ويطلع لك التحليل')); return out; }
    const avg = scale(total(logged.map(s => s.food)), 1 / n), goal = scale(total(logged.map(s => s.goal.target)), 1 / n), a = k => avg[k] ?? 0;
    const diff = avg.calories - goal.calories;
    if (Math.abs(diff) <= goal.calories * 0.07) say('good', L('سعراتك قريبة من هدفك'), L('متوسطك %@ سعرة، وهدفك %@', Fmt.big(avg.calories), Fmt.big(goal.calories)));
    else {
      const top = j.topFoods('calories', days, 1)[0];
      if (diff > 0) say('warn', L('فوق هدف السعرات'), sentences(L('متوسطك %@ سعرة، أعلى من هدفك بـ%@', Fmt.big(avg.calories), Fmt.big(diff)), top && L('أكبر مصدر هو %@ (%@ سعرة بالأسبوع)', top.name, Fmt.big(top.amount))));
      else say('warn', L('تحت هدف السعرات'), sentences(L('متوسطك %@ سعرة، أقل من هدفك بـ%@', Fmt.big(avg.calories), Fmt.big(-diff)), L('الأكل القليل جدًا يصعّب الاستمرار، زد وجبة خفيفة')));
    }
    if (a('protein') < goal.protein * 0.85) say('warn', L('بروتينك ناقص'), L('متوسطك %@غ من %@غ. 120غ صدر دجاج تعطيك حوالي 37غ', Fmt.int(a('protein')), Fmt.int(goal.protein)));
    else say('good', L('بروتينك ممتاز'), L('متوسطك %@غ يوميًا', Fmt.int(a('protein'))));
    if (a('fiber') < goal.fiber * 0.7) say('warn', L('أليافك قليلة'), L('متوسطك %@غ من %@غ. زد العدس والخضار وخبز البر', Fmt.int(a('fiber')), Fmt.int(goal.fiber)));
    if (a('sodium') > goal.sodium) { const top = j.topFoods('sodium', days, 1)[0]; say('warn', L('صوديوم مرتفع'), sentences(L('متوسطك %@ ملغ', Fmt.int(a('sodium'))), top && L('أكثره من %@', top.name))); }
    const water = logged.reduce((t, s) => t + s.log.waterMl, 0) / n, want = j.settings.waterGoalMl;
    if (water < want * 0.7) say('info', L('اشرب ماء أكثر'), L('متوسطك %@ مل من %@ مل', Fmt.int(water), Fmt.int(want)));
    const w = j.measures('weight').filter(m => m.date >= Day.add(day, -28) && m.date <= day), first = w[0], end = w.at(-1), span = w.length > 1 ? Day.between(first.date, end.date) : 0;
    if (span >= 7) {
      const rate = (end.value - first.value) / span * 7, plan = j.profile.weeklyKg, ok = Math.abs(rate - plan) <= 0.25;
      say(ok ? 'good' : 'info', ok ? L('وزنك ماشي حسب الخطة') : L('وزنك يتغير بغير المعدل المطلوب'), L('معدلك %@ كغ بالأسبوع، والمطلوب %@', Fmt.num(rate, 2), Fmt.num(plan, 2)));
    }
    if (n < 6) say('info', L('سجّلت %@ من 7 أيام', n), L('كل ما زادت أيام التسجيل صار المتوسط أدق'));
    return out;
  },
  /** Sent to Claude with a question, only when the user has saved a key. */
  context(j, today = Day.key()) {
    const p = j.profile, s = j.summary(today), a = j.averages(Day.last(7, today));
    const line = n => { const g = k => Fmt.int(n[k] ?? 0); return `${g('calories')} سعرة، بروتين ${g('protein')}غ، كارب ${g('carbs')}غ، دهون ${g('fat')}غ، ألياف ${g('fiber')}غ، صوديوم ${g('sodium')}ملغ`; };
    return `الجنس: ${p.sex === 'male' ? 'ذكر' : 'أنثى'}، العمر: ${Goal.age(p.birth)}، الطول: ${Fmt.num(p.heightCm)} سم، الوزن: ${Fmt.num(j.weight())} كغ، الوزن المستهدف: ${Fmt.num(p.goalWeightKg)} كغ، المعدل المطلوب: ${Fmt.num(p.weeklyKg, 2)} كغ أسبوعيًا.
هدف اليوم: ${line(s.goal.target)}.
أكل اليوم: ${line(s.food)}. الأصناف: ${s.entries.map(e => e.portion?.food.name ?? 'إضافة سريعة').join('، ')}.
متوسط آخر 7 أيام (${a.logged} أيام مسجلة): ${line(a.average)}`;
  },
};

// ── Open Food Facts ──
/** EAN-13 codes that start with zero are the same product as their UPC-A form. */
export const normalizeBarcode = c => String(c).replace(/[٠-٩]/g, x => x.charCodeAt(0) - 0x660).replace(/\D/g, '').replace(/^0+/, '');
const FIELDS = 'code,product_name,product_name_ar,product_name_en,brands,serving_quantity,nutriments';
const G = { carbs: 'carbohydrates', fat: 'fat', protein: 'proteins', fiber: 'fiber', sugar: 'sugars', saturatedFat: 'saturated-fat', polyFat: 'polyunsaturated-fat', monoFat: 'monounsaturated-fat', transFat: 'trans-fat' };
const MG = { cholesterol: 'cholesterol', sodium: 'sodium', potassium: 'potassium', vitaminC: 'vitamin-c', calcium: 'calcium', iron: 'iron' };
export function offFood(p) {
  const n = p?.nutriments;
  if (!n) return null;
  const num = v => (v == null || v === '' || !Number.isFinite(+v) ? null : +v), g = k => num(n[k + '_100g']);
  const name = [p.product_name_ar, p.product_name, p.product_name_en].map(s => s?.trim()).find(Boolean), kj = g('energy-kj') ?? g('energy');
  const kcal = g('energy-kcal') ?? (kj == null ? null : kj / 4.184);
  if (!name || kcal == null || kcal < 0 || kcal > 950) return null;
  const out = { calories: kcal }, put = (k, v, m = 1) => { if (v != null) out[k] = v * m; };
  for (const k in G) put(k, g(G[k]));
  for (const k in MG) put(k, g(MG[k]), 1000);
  put('vitaminA', g('vitamin-a'), 1e6);
  const code = p.code ?? newID();
  return per100g({ id: 'off:' + code, name, brand: p.brands?.split(',')[0].trim(), barcode: normalizeBarcode(code), nutrients: out, grams: num(p.serving_quantity), source: 'off' });
}
const getJSON = async url => { const r = await fetch(url, { signal: AbortSignal.timeout(12000) }); if (r.status === 404) return {}; if (!r.ok) throw new Error(r.status); return r.json(); };
export const offProduct = async code => offFood((await getJSON(`https://world.openfoodfacts.org/api/v2/product/${normalizeBarcode(code) && String(code).replace(/\D/g, '')}.json?fields=${FIELDS}`)).product);
export const offSearch = async text => ((await getJSON('https://world.openfoodfacts.org/cgi/search.pl?' + new URLSearchParams({ search_terms: text, search_simple: 1, action: 'process', json: 1, page_size: 30, fields: FIELDS }))).products ?? []).map(offFood).filter(Boolean);

// ── Recipe pages ── schema.org Recipe data (JSON-LD)
const clean = s => String(s).replace(/<[^>]+>/g, ' ').replace(/&(amp|nbsp|#39|quot|frac12|frac14);/g, (_, e) => ({ amp: '&', nbsp: ' ', '#39': "'", quot: '"', frac12: '½', frac14: '¼' })[e]).replace(/\s+/g, ' ').trim();
const findRecipe = j => {
  if (Array.isArray(j)) { for (const x of j) { const r = findRecipe(x); if (r) return r; } return null; }
  if (!j || typeof j !== 'object') return null;
  if ([j['@type']].flat().includes('Recipe') && j.recipeIngredient) return j;
  return findRecipe(j['@graph']) ?? findRecipe(j.mainEntity);
};
const steps = j => (typeof j === 'string' ? j.split('\n').map(clean).filter(Boolean) : Array.isArray(j) ? j.flatMap(steps) : j?.itemListElement ? steps(j.itemListElement) : j?.text ? [clean(j.text)] : []);
export function parseRecipePage(html) {
  for (const m of html.matchAll(/application\/ld\+json[^>]*>([\s\S]*?)<\/script/gi)) {
    let r = null;
    try { r = findRecipe(JSON.parse(m[1].trim())); } catch { /* a broken block: try the next */ }
    if (r) return { name: clean(r.name ?? 'وصفة'), servings: +(String([r.recipeYield].flat()[0] ?? '').match(/\d+/)?.[0]) || 1, ingredients: [r.recipeIngredient].flat().map(clean), steps: steps(r.recipeInstructions) };
  }
  return null;
}

export { NUTRIENTS, SOURCE, fromRef, tr };
