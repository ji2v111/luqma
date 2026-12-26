// What happens to a question before it leaves the phone: is it about food at all, can the app answer it by itself,
// and which of the app's own foods, recipes and notes should go with it. A port of Packages/LuqmaCore Ask.swift.
import { L, tr, Lang, fold, undotted, Fmt, newID, per100g, gramIndex, portion, macros4, scale, amount, recipePerServing, recipeFood } from './core.js';
import { ASK } from './data.js';
import { STAPLES } from './staples.js';
import { Coach, Cooking, Planner, PlanRules, isDish, parsePhrase, resolveItem, TAGS, BREAKFAST, MAIN, SNACK, SWEET, SOUP, SALAD, DRINK, QUICK, HIGH_PROTEIN, VEGETARIAN } from './logic.js';

const list = line => { const m = { word: new Set(), stem: [], phrase: [], stemPhrase: [] }; for (const t of line.split(' ')) { const open = t.endsWith('*'), k = fold(t.replace(/[*_]/g, ' ')); if (k.includes(' ')) (open ? m.stemPhrase : m.phrase).push(k); else if (open) m.stem.push(k); else m.word.add(k); } return m; };
const WORDS = Object.fromEntries(ASK.words.map(l => l.split('|')).map(([k, l]) => [k, list(l)]));
const NOTES = ASK.notes.map(([id, words, text, source]) => ({ id, words: list(words), text, source }));
/** A word with and without the letters Arabic joins to its front. */
const forms = w => [w, ...['وال', 'بال', 'لل', 'ال', 'و', 'ب', 'ف', 'ل'].filter(p => w.startsWith(p) && w.length > p.length + (p === 'ال' ? 1 : 2)).map(p => w.slice(p.length))];
const fits = (m, w) => forms(w).some(f => m.word.has(f) || m.stem.some(s => f.startsWith(s)));
const count = (m, t) => { const s = ` ${t} `; return t.split(' ').filter(w => fits(m, w)).length + m.phrase.filter(p => s.includes(` ${p} `)).length + m.stemPhrase.filter(p => s.includes(' ' + p)).length; };
const said = (kind, t) => count(WORDS[kind], t) > 0;
const ASKING = /[؟?]|^(وش|ايش|اش|شنو|كيف|ليش|ليه|هل|متي|كم|what|how|why|when|is|can|should)( |$)/;

export const CHAT = 'chat', LIMITS_ASK = { text: 600, turns: 6 };
/** The words of a question that could name a food: neither commands nor small words. */
const SMALL = new Set(fold('كيف كيفيه how وش ايش شنو اسوي اطبخ نسوي طريقه طريقة في من على عن الى مع او و يا انا لي لك له هذا هذه هذي ذا ذي اللي اليوم الليله الحين بكره امس شي شيء حق كل فيه فيها فيني بس لو اذا عشان علشان بـ ب غير جدا مره كثير شوي وحده واحد واحده the a an of for in on with my me i is are do does to and or some please today tonight now it that this can you').split(' '));
const BODY = /^(سعر|كالور|بروتين|كارب|دهون|دهن|الياف|سكر|صوديوم|calor|kcal|protein|carb|fat|fib|sugar|sodium)/, LOOSE = /^(خفيف|سريع|صحي|لذيذ|سهل|حلو|اقتصادي|light|quick|healthy|easy|tasty|simple)/;
const content = t => t.split(' ').filter(w => w.length > 1 && !SMALL.has(w) && !/^\d/.test(w) && !['make', 'dish', 'pick', 'number'].some(k => fits(WORDS[k], w)));

/** Words of the question that are in the name of a food, the longest names first. */
function named(q, env) {
  const w = fold(q).split(' '), out = [], used = new Set();
  for (let n = 4; n > 0; n--) for (let i = 0; i + n <= w.length; i++) {
    if (Array.from({ length: n }, (_, k) => i + k).some(k => used.has(k))) continue;
    const words = w.slice(i, i + n), t = words.join(' ');
    if (n === 1 && (t.length < 2 || forms(t).some(f => BODY.test(f)) || SMALL.has(t) || ['make', 'pick', 'number', 'change'].some(k => fits(WORDS[k], t)))) continue;
    if (words.some(x => SMALL.has(x)) && n > 1 && (SMALL.has(words[0]) || SMALL.has(words.at(-1)))) continue;
    const rest = words.slice(1), bare = rest.map(x => (x.startsWith('ال') && x.length > 4 ? x.slice(2) : x)), hit = forms(words[0]).flatMap(f => [[f, ...rest], [f, ...bare]].map(x => x.join(' '))).find(x => env.known(x));
    if (hit) { out.push(hit); for (let k = 0; k < n; k++) used.add(i + k); }
  }
  return out;
}

const bans = t => [...t.matchAll(/(?:^| )(?:بدون|بلا|without|no) (\S+)(?: (?:و|and |او |or )(\S+))?/g)].flatMap(m => m.slice(1).filter(Boolean)).flatMap(forms);

export const Ask = {
  words: WORDS, notes: NOTES,
  /** 'hello', 'ok', 'off' for another subject, 'unsure' when nothing in it speaks of food. */
  judge(q, env, going = false) {
    const t = fold(q); if (!t) return 'unsure';
    const off = count(WORDS.off, t), on = count(WORDS.on, t) + NOTES.filter(x => x.id.startsWith('app-') && count(x.words, t)).length + ['left', 'plan', 'drank', 'ate'].filter(k => said(k, t)).length + named(q, env).length, words = t.split(' ').length;
    if (off && off >= on) return 'off';
    if (on) return 'ok';
    if (said('hello', t) && words <= 5) return 'hello';
    return going && words <= 6 ? 'ok' : 'unsure';
  },
  /** The app's own foods, recipes and notes that fit the question. */
  find(q, env) {
    const t = fold(q), ban = bans(t), names = named(q, env).filter(n => !ban.includes(n)), foods = [], seen = new Set();
    for (const n of names) { const f = env.food(n); if (f && !seen.has(f.id)) { seen.add(f.id); foods.push(f); } if (foods.length === 5) break; }
    const scored = NOTES.map(n => [count(n.words, t), n]).filter(x => x[0]).sort((a, b) => b[0] - a[0]);
    return { foods, notes: scored.filter(x => x[0] >= Math.max(1, scored[0][0] - 1)).slice(0, 3).map(x => x[1]), recipes: Ask.recipes(q, env) };
  },
  recipes(q, env, most = 5) {
    const t = fold(q), ban = bans(t), groups = new Set(ban.flatMap(b => PlanRules.groups(b)));
    const names = named(q, env).filter(n => !ban.includes(n)), words = [...new Set([...names.flatMap(n => n.split(' ')), ...content(t).filter(w => !ban.includes(w))])], kcal = +(t.match(/(\d{2,4}) ?(?:سعر|كالور|cal|kcal)/)?.[1] ?? 0);
    const tags = [[/فطور|افطر|breakfast/, BREAKFAST], [/عشا|غدا|اتعش|اتغد|dinner|lunch/, MAIN], [/سناك|تصبير|snack/, SNACK], [/حلا|حلو|حلي|sweet|dessert/, SWEET], [/شورب|soup/, SOUP], [/سلط|salad/, SALAD], [/عصير|مشروب|juice|drink/, DRINK], [/سريع|quick|fast/, QUICK], [/بروتين|protein/, HIGH_PROTEIN], [/نباتي|vegetarian|vegan|(بدون|بلا) (ال)?لحوم/, VEGETARIAN]].filter(([r]) => r.test(t)).map(x => x[1]);
    const out = [];
    for (const c of env.catalog) {
      const i = env.index(c);
      if (kcal && c.per.calories > kcal * 1.05) continue;
      if (ban.length && c.recipe.ingredients.some(p => { const n = fold(p.food.name).split(' '); return ban.some(b => n.includes(b)) || PlanRules.groups(p.food.name).some(g => groups.has(g)); })) continue;
      let s = words.reduce((n, w) => n + (forms(w).some(f => i.name.has(f)) ? 5 : forms(w).some(f => i.place.has(f)) ? 4 : forms(w).some(f => i.parts.has(f)) ? 2 : 0), 0) + tags.filter(x => c.tags.includes(x)).length * 2;
      if (!s && !kcal && !ban.length) continue;
      const near = Math.max(env.left.calories, 250); s += 1 - Math.min(1, Math.abs(c.per.calories - Math.min(near, 700)) / 700);
      if (kcal) s += c.per.calories / kcal;
      if (env.near.has(c.kitchen)) s += 0.6;
      out.push([s, c]);
    }
    const best = out.sort((a, b) => b[0] - a[0]).slice(0, most).map(x => x[1]);
    return best.length || !(said('meal', t) && said('pick', t)) ? best : Planner.suggestions(env.catalog, env.left, most);
  },
  /** Recipes whose name holds every food word of the request. */
  same(q, env) {
    const words = content(fold(q)).filter(w => !forms(w).some(f => LOOSE.test(f)) && !fits(WORDS.meal, w)); if (!words.length) return [];
    return env.catalog.filter(c => { const i = env.index(c); return words.every(w => forms(w).some(f => i.name.has(f) || i.place.has(f))) && words.some(w => forms(w).some(f => i.name.has(f))); }).slice(0, 6);
  },
  /** What the question needs. `do` is one of: say, food, left, recipes, log, water, weight, plan, write, ask, none. */
  async plan(q, env, before = null) {
    const t = fold(q), n = t.split(' ').length, asking = ASKING.test(q.trim()) || ASKING.test(t);
    const kind = Ask.judge(q, env, !!before);
    if (before?.recipes?.length && n <= 14 && said('change', t) && kind !== 'off' && !asking) return { do: 'write', from: before.recipes[0] };
    if (kind === 'hello') return { do: 'say', text: /شكر|مشكور|تسلم|عافي|thank/.test(t) ? L('حياك الله، أنا موجود متى ما احتجتني') : L('يا هلا! اسألني عن أكلك أو قل لي وش تبي تطبخ') };
    if (kind !== 'ok') return { do: 'off', sure: kind === 'off' };
    const kg = t.match(/^(?:سجل |log )?(?:وزني|my weight(?: is)?|i weigh|weight) ?(?:اليوم|الحين|صار|now|today(?: is)?)? ?(\d{2,3}(?: \d)?)(?: ?(?:كيلو|كجم|كغ|kg|kilos?))?$/);
    if (kg) { const v = +kg[1].replace(' ', '.'); if (v >= 25 && v <= 350) return { do: 'weight', kg: v }; }
    if (!asking && said('drank', t) && /(^| )(ال)?(ماء|مويه|مويا|water)( |$)/.test(t)) {
      const it = parsePhrase(q).find(x => /ماء|مويه|مويا|water/.test(x.query)), ml = Math.round((it?.quantity ?? 1) * ({ ml: 1, liter: 1000, can: 330 }[it?.unit] ?? (it?.quantity >= 50 ? 1 : 250)));
      if (ml >= 50 && ml <= 5000) return { do: 'water', ml };
    }
    if (!asking && said('ate', t) && !said('dish', t)) {
      const items = parsePhrase(q.replace(/سجّ?لي? (لي )?|(^| )log /g, ' '), w => env.known(w)), got = [];
      for (const it of items) { if (!named(it.query, env).length) break; const p = await resolveItem(it, env.foods, env.mine); if (!p) break; got.push(p); }
      if (got.length && got.length === items.length) return { do: 'log', items: got };
    }
    if (said('plan', t)) return { do: 'plan' };
    const dish = said('dish', t), strict = /\d/.test(t) || /(^| )(بدون|بلا|without) /.test(t) || /جديد|ابتكر|اخترع|new|invent/.test(t);
    if (dish || (said('make', t) && !said('pick', t) && named(q, env).length && !asking && !said('meal', t))) { const have = strict ? [] : Ask.same(q, env); return have.length ? { do: 'recipes', recipes: have, write: true } : { do: 'write' }; }
    if ((said('left', t) && (said('number', t) || n <= 4)) && !named(q, env).length) return { do: 'left' };
    if (said('number', t) && t.split(' ').some(w => forms(w).some(f => BODY.test(f)))) { const f = named(q, env).map(env.food).filter(Boolean); if (f.length) return { do: 'food', foods: f.slice(0, 3) }; }
    return { do: 'ask' };
  },
  /** The text that goes with a question: the user's day, then the references with a mark for each. */
  facts(q, env) {
    const r = Ask.find(q, env), n = x => Fmt.num(x ?? 0, 0), lines = [];
    r.recipes.forEach((c, i) => lines.push(`R${i + 1} وصفة ${c.recipe.name}، ${c.kitchen}، ${c.minutes} دقيقة، للحصة ${n(c.per.calories)} سعرة وبروتين ${n(c.per.protein)} وكارب ${n(c.per.carbs)} ودهون ${n(c.per.fat)} غ، فيها: ${c.recipe.ingredients.slice(0, 7).map(p => p.food.name).join('، ')}`));
    r.foods.forEach((f, i) => { const a = scale(f.nutrients, f.servings[0]?.multiplier ?? 1); lines.push(`F${i + 1} ${f.name}، ${f.servings[0]?.label ?? '100 غ'}: ${n(a.calories)} سعرة وبروتين ${n(a.protein)} وكارب ${n(a.carbs)} ودهون ${n(a.fat)} غ`); });
    r.notes.forEach((x, i) => lines.push(`N${i + 1} ${x.text} (${x.source})`));
    return { ...r, text: `بيانات المستخدم\n${Coach.context(env.journal)}${env.out.length ? `\nما لا يأكله: ${env.out.join('، ')}` : ''}\n\nالمراجع\n${lines.join('\n') || 'لا يوجد مرجع مطابق'}` };
  },
  /** Takes the marks out of an answer and says which references it used. */
  cite(text, found) {
    const at = (k, all) => [...new Set([...text.matchAll(/\[([^\]]{1,24})\]/g)].flatMap(m => [...m[1].matchAll(/([RFN])(\d)/g)]).filter(m => m[1] === k).map(m => all[m[2] - 1]))].filter(Boolean);
    return { text: undotted(text.replace(/ ?[\[(](?:[RFN]\d+(?:[،,; ]+|$)?)+[\])]/g, '').replace(/ +([.,،])/g, '$1').trim()), recipes: at('R', found.recipes), foods: at('F', found.foods), notes: at('N', found.notes) };
  },

  // ── A recipe written by the AI ──
  prompt(env) { return ASK.recipe.replace('%LANG%', Lang.en ? 'الإنجليزية' : 'العربية').replace('%KITCHENS%', env.kitchens.join('، ')).replace('%TAGS%', TAGS.join('، ')) + (env.out.length ? `\nما لا يأكله المستخدم: ${env.out.join('، ')}` : '') + `\nالمتبقي له اليوم: ${Math.max(0, Math.round(env.left.calories))} سعرة و${Math.round(env.left.protein)} غ بروتين`; },
  schema(env) {
    const s = { type: 'string' }, n = { type: 'number' }, o = p => ({ type: 'object', additionalProperties: false, properties: p, required: Object.keys(p) }), a = items => ({ type: 'array', items });
    return o({ reply: s, recipes: a(o({ name: s, about: s, kitchen: { type: 'string', enum: env.kitchens }, tags: a({ type: 'string', enum: TAGS }), minutes: n, servings: n, ingredients: a(o({ name: s, grams: n, calories: n, protein: n, carbs: n, fat: n })), steps: a(o({ text: s, minutes: n })) })) });
  },
  /** The recipe as it goes back with a request to change it. */
  plain: c => JSON.stringify({ name: c.recipe.name, about: c.about, kitchen: c.kitchen, tags: c.tags, minutes: c.minutes, servings: c.recipe.servings, ingredients: c.recipe.ingredients.map(p => { const a = amount(p), r = x => Math.round((x ?? 0) * 10) / 10; return { name: p.food.name, grams: Math.round(p.quantity * (p.food.servings[p.servingIndex]?.multiplier ?? 1) * 100), calories: r(a.calories), protein: r(a.protein), carbs: r(a.carbs), fat: r(a.fat) }; }), steps: c.recipe.steps.map(x => ({ text: x, minutes: Cooking.minutes(x) ?? 0 })) }),
  /** The app's own food for an ingredient, when the name starts alike and the calories agree. */
  own(name, kcal, env) {
    const w = fold(name).split(' ').filter(Boolean), exact = env.foods.named(name), near = f => Math.abs((f.nutrients.calories ?? 0) - kcal);
    if (!w.length) return null;
    const ok = f => f && gramIndex(f) >= 0 && f.source !== 'off' && near(f) <= Math.max(20, kcal * 0.25);
    if (ok(exact)) return exact;
    const key = forms(w[0]);
    return env.foods.quick(name, 8).map(h => h.food).filter(f => ok(f) && (key.some(k => fold(f.name).split(' ')[0] === k) || (f.nameEn && w.every(x => fold(f.nameEn).split(' ').some(y => y.startsWith(x.replace(/s$/, ''))))))).sort((a, b) => near(a) - near(b))[0] ?? null;
  },
  /** Turns the reply into the app's own shape and says what to look at. Null when it is not a usable recipe. */
  read(raw, env) {
    const num = v => { const x = typeof v === 'string' ? Fmt.parse(v) : v; return Number.isFinite(x) && x > 0 ? x : 0; }, str = (v, n) => undotted(String(v ?? '').replace(/[{}]/g, '').replace(/[٠-٩]/g, d => d.charCodeAt(0) - 0x660).replace(/\s+/g, ' ').trim().slice(0, n)), arr = v => (Array.isArray(v) ? v : []);
    const ingredients = arr(raw?.ingredients).slice(0, 30).flatMap(i => {
      const name = str(i?.name, 60), grams = Math.min(num(i?.grams), 20000); if (!name || !grams) return [];
      const n = macros4(num(i.calories), num(i.carbs), num(i.fat), num(i.protein)), one = scale(n, 100 / grams), own = Ask.own(name, one.calories, env);
      if (own) return [portion(own, gramIndex(own), Math.round(grams * 10) / 10)];
      const f = per100g({ id: 'ai:' + newID(), name, nutrients: one, serving: 'الكمية المقدرة', grams, source: 'ai' }); return [portion(f, gramIndex(f), Math.round(grams * 10) / 10)];
    });
    const steps = arr(raw?.steps).slice(0, 20).flatMap(s => { const t = str(typeof s === 'string' ? s : s?.text, 400).replace(/^\d+[.):\-] */, ''), m = Math.round(num(s?.minutes)); return t ? [m && m <= 1440 && Cooking.minutes(t) == null ? t + (/[\u0600-\u06ff]/.test(t) ? `، ${m} دقيقة` : `, ${m} minutes`) : t] : []; });
    const name = str(raw?.name, 70); if (!name || ingredients.length < 2 || steps.length < 2) return null;
    const servings = Math.min(30, Math.max(1, Math.round(num(raw.servings)) || 1)), minutes = Math.min(1440, Math.round(num(raw.minutes))) || steps.reduce((t, s) => t + (Cooking.minutes(s) ?? 0), 0);
    const recipe = { id: newID(), name, servings, ingredients, steps, about: str(raw.about, 120), kitchen: env.kitchens.includes(raw.kitchen) ? raw.kitchen : '', tags: TAGS.filter(t => arr(raw.tags).includes(t)), minutes, by: CHAT };
    return { ...userRecipe(recipe), checks: Ask.check(recipe, env) };
  },
  /** What the user should look at before adding it. A 'bad' line stops it. */
  check(r, env) {
    const guess = r.ingredients.filter(p => p.food.source === 'ai'), known = r.ingredients.length - guess.length, odd = guess.filter(p => { const n = p.food.nutrients, k = n.calories ?? 0, sum = (n.protein ?? 0) * 4 + (n.carbs ?? 0) * 4 + (n.fat ?? 0) * 9; return k > 905 || (k > 40 && Math.abs(sum - k) > k * 0.35); }).map(p => p.food.name);
    const per = recipePerServing(r), out = [], say = (state, text) => out.push({ state, text });
    const no = t => t.split(' ').some(w => forms(w).some(f => /^(خنزير|نبيذ|بيره|ويسكي|فودكا|pork|lard|bacon|wine|beer|whisky|whiskey|vodka|rum|brandy|prosciutto)$/.test(f))) && !/حلال|بقري|شعير|beef|turkey|halal/.test(t);
    if ([r.name, ...r.ingredients.map(p => p.food.name)].some(x => no(fold(x)))) say('bad', L('فيها مكوّن غير حلال'));
    const out2 = [...PlanRules.banned(env.outIds, r.ingredients.map(p => p.food.name))];
    if (out2.length) say('bad', L('فيها %@ وأنت شايله من أكلك', out2.map(tr).join(L('، '))));
    if (env.catalog.some(c => fold(c.recipe.name) === fold(r.name))) say('warn', L('عندك وصفة بنفس الاسم'));
    if (per.calories < 30 || per.calories > 1500) say('warn', L('سعرات الحصة %@، راجع الأوزان وعدد الأشخاص', Fmt.big(per.calories)));
    if (odd.length) say('warn', L('قيم %@ ما تتطابق مع بعضها، افتحها وراجعها', odd.slice(0, 3).join(L('، '))));
    if (!r.steps.some(s => Cooking.minutes(s))) say('warn', L('الخطوات ما فيها أوقات'));
    say(known * 2 >= r.ingredients.length ? 'ok' : 'warn', known === r.ingredients.length ? L('كل المكونات بقيم من قاعدة لقمة') : L('%@ من %@ مكونات بقيم من قاعدة لقمة، والباقي تقدير', known, r.ingredients.length));
    if (out.every(x => x.state === 'ok')) say('ok', L('المقادير والسعرات متناسقة'));
    return out;
  },
};

/** A recipe the user keeps, in the shape of the built-in ones. */
export const userRecipe = r => ({ id: r.id, recipe: r, kitchen: r.kitchen ?? '', kitchens: r.kitchen ? [r.kitchen] : [], about: r.about ?? '', tags: r.tags ?? [], minutes: r.minutes ?? 0, per: recipePerServing(r), food: recipeFood(r), mine: true, chat: r.by === CHAT });

/** Everything a question may be answered from. */
export function askEnv({ foods, catalog, journal, left, out = [], outNames = [], mine = [], kitchens = [] }) {
  foods.askNames ??= new Set([...foods.base.lines].flatMap(l => { const c = l.split('\t', 5); return +c[4] < 2 ? [fold(c[1]), fold(c[2] ?? '')] : []; }).filter(Boolean));
  const own = new Map(mine.map(f => [fold(f.name), f])), set = s => new Set(fold(s).split(' ').flatMap(forms)), cache = (foods.askIndex ??= new Map());
  const env = {
    foods, catalog, journal, left, out: outNames, outIds: out, mine, near: new Set(kitchens.length ? kitchens : PlanRules.kitchens[0].parts.flatMap(p => p.kitchens)), kitchens: foods.kitchens.map(k => k.name),
    known: t => own.has(t) || foods.askNames.has(t) || STAPLES.has(t) || (t.length > 2 && isDish(t)),
    food: t => own.get(t) ?? foods.quick(t, 1)[0]?.food ?? null,
    index: c => { if (!cache.has(c.id)) cache.set(c.id, { name: set(c.recipe.name + ' ' + (c.mine ? '' : tr2(c.recipe.name))), place: set(c.kitchen + ' ' + tr2(c.kitchen)), parts: set(c.recipe.ingredients.map(p => p.food.name + ' ' + (p.food.nameEn ?? '')).join(' ')) }); return cache.get(c.id); },
  };
  return env;
}
const tr2 = s => Lang.table?.[s] ?? '';
