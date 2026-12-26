// The app's logic without any UI. A port of Packages/LuqmaCore: records have the same JSON as the iPhone app,
// so a backup file made in one opens in the other. The server imports this file too.

// ── Text ──
export const Lang = { en: false, table: {} };
/** "1 servings" reads "1 serving". */
const ONE = /(^|[^\d.,])1 (serving|recipe|kitchen|minute|hour|day|meal|step|ingredient|food|photo|option|time|week|month)s\b/g;
/** Arabic is the key; "%@" marks the arguments, exactly as in App/Resources/en.json. */
export function L(key, ...args) {
  let i = 0;
  // Without the mark, a minus sign moves to the wrong side of its number inside Arabic text.
  args = args.map(a => (/^-\d/.test(a) ? '\u200e' + a : a));
  const text = (Lang.en ? Lang.table[key] ?? key : key).replace(/%@/g, () => args[i++] ?? '');
  return Lang.en && args.some(a => a === 1 || a === '1') ? text.replace(ONE, (_, a, b) => a + '1 ' + b) : text;
}
/** For text stored or listed in Arabic. What the user typed passes through unchanged. */
export const tr = s => (Lang.en ? Lang.table[s] ?? s : s);

/** Without the full stop at the end of each line, for text that others wrote. "..." stays. */
export const undotted = s => (s ?? '').replace(/(?<!\.)\.(?=(\*\*)?[^\S\n]*$)/gm, '');
/** Text on screen ends without a full stop, so sentences that meet get theirs here and the last one stays open. */
export const sentences = (...parts) => parts.map(p => undotted(p || '')).filter(Boolean).join('. ');

/** Must stay in step with TextNorm.fold (Swift) and norm (Tools/build_food_db.py). */
export function fold(s) {
  return s.toLowerCase().normalize('NFKD').replace(/\p{M}/gu, '').replace(/ـ/g, '')
    .replace(/[أإآٱ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي')
    .replace(/[٠-٩]/g, c => c.charCodeAt(0) - 0x660).replace(/[۰-۹]/g, c => c.charCodeAt(0) - 0x6f0)
    .replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
}

export const Fmt = {
  /** Western digits, at most `places` decimals, no trailing zeros. */
  num(v, places = 1) {
    if (!Number.isFinite(v)) return '0';
    const s = String(+v.toFixed(places));
    return s === '-0' ? '0' : s;
  },
  int: v => Fmt.num(v, 0),
  /** With thousands separators, for display only. */
  big: v => Math.round(v || 0).toLocaleString('en-US'),
  parse(s) {
    const t = String(s).trim().replace(/[٠-٩]/g, c => c.charCodeAt(0) - 0x660).replace(/[۰-۹]/g, c => c.charCodeAt(0) - 0x6f0).replace(/[٫,]/g, '.');
    return /^-?(\d+\.?\d*|\.\d+)$/.test(t) ? +t : null;
  },
};

export const newID = () => crypto.randomUUID().toUpperCase();

// ── Days ── keys are YYYY-MM-DD in local time
const pad = n => String(n).padStart(2, '0');
export const Day = {
  key: (d = new Date()) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`,
  /** Noon, so daylight-saving changes never move a key to another day. */
  date(k) { const [y, m, d] = k.split('-').map(Number); return new Date(y, m - 1, d, 12); },
  add(k, n) { const d = Day.date(k); d.setDate(d.getDate() + n); return Day.key(d); },
  /** 1 = Sunday … 7 = Saturday */
  weekday: k => Day.date(k).getDay() + 1,
  week(k) { const s = Day.add(k, 1 - Day.weekday(k)); return Array.from({ length: 7 }, (_, i) => Day.add(s, i)); },
  last: (n, end = Day.key()) => Array.from({ length: Math.max(n, 0) }, (_, i) => Day.add(end, i - n + 1)),
  between: (a, b) => Math.round((Day.date(b) - Day.date(a)) / 864e5),
};
/** Swift writes a Date as seconds since 2001-01-01. */
const REF = 978307200;
export const toRef = (d = new Date()) => d.getTime() / 1000 - REF;
export const fromRef = s => new Date((s + REF) * 1000);

// ── Nutrients ── a missing key means "not reported", which is different from zero
export const NUTRIENTS = {
  calories: ['السعرات', 'سعرة'], carbs: ['الكربوهيدرات', 'غ'], fat: ['الدهون', 'غ'], protein: ['البروتين', 'غ'],
  fiber: ['الألياف', 'غ'], sugar: ['السكر', 'غ'], saturatedFat: ['دهون مشبعة', 'غ'], polyFat: ['دهون متعددة غير مشبعة', 'غ'],
  monoFat: ['دهون أحادية غير مشبعة', 'غ'], transFat: ['دهون متحولة', 'غ'], cholesterol: ['الكوليسترول', 'ملغ'], sodium: ['الصوديوم', 'ملغ'],
  potassium: ['البوتاسيوم', 'ملغ'], vitaminA: ['فيتامين أ', 'مكغ'], vitaminC: ['فيتامين ج', 'ملغ'], calcium: ['الكالسيوم', 'ملغ'], iron: ['الحديد', 'ملغ'],
};
export const LIMITS = new Set(['sugar', 'saturatedFat', 'transFat', 'cholesterol', 'sodium']);
export const macros4 = (calories, carbs = 0, fat = 0, protein = 0) => ({ calories, carbs, fat, protein });
export const scale = (n, k) => Object.fromEntries(Object.entries(n).map(([a, v]) => [a, v * k]));
export function total(list) {
  const t = {};
  for (const n of list) for (const k in n) t[k] = (t[k] ?? 0) + n[k];
  return t;
}
const g0 = (n, k) => n[k] ?? 0;
export const netCarbs = n => Math.max(0, g0(n, 'carbs') - g0(n, 'fiber'));

// ── Foods and portions ──
export const SOURCE = { usda: 'USDA', dish: 'تقديري', off: 'Open Food Facts', custom: 'من إضافتك', recipe: 'وصفة', ai: 'تقدير الذكاء الاصطناعي' };
export const makeFood = f => {
  const o = { id: f.id ?? newID(), name: f.name, nutrients: f.nutrients, servings: f.servings?.length ? f.servings : [{ label: 'حصة', multiplier: 1 }], source: f.source };
  for (const k of ['nameEn', 'brand', 'barcode']) if (f[k]) o[k] = f[k];
  return o;
};
/** Builds a food whose base is 100 g. */
export const per100g = f => makeFood({
  ...f, servings: [...(f.grams > 0 ? [{ label: `${f.serving || 'حصة'} (${Fmt.num(f.grams)} غ)`, multiplier: f.grams / 100 }] : []),
    { label: '100 غ', multiplier: 1 }, { label: 'غرام', multiplier: 0.01 }],
});
export const gramIndex = f => f.servings.findIndex(s => s.label === 'غرام');
export const title = f => (Lang.en ? (tr(f.name) !== f.name ? tr(f.name) : f.nameEn ?? f.name) : f.name);
/** "حبة (50 غ)" → "Piece (50 g)" */
export function servingLabel(l) {
  if (!Lang.en) return l;
  const m = l.match(/^(.*) \(([\d.]+) غ\)$/);
  return m ? `${tr(m[1])} (${m[2]} g)` : tr(l);
}
export const portion = (food, servingIndex = 0, quantity = 1, id = newID()) => ({ id, food, servingIndex, quantity });
export const amount = p => scale(p.food.nutrients, (p.food.servings[p.servingIndex]?.multiplier ?? 1) * p.quantity);
/** An estimated weight is opened in grams, so it can be corrected gram by gram. */
export const weighed = f => { const g = gramIndex(f); return g < 0 ? portion(f) : portion(f, g, Math.round(f.servings[0].multiplier / f.servings[g].multiplier)); };
export function amountText(p) {
  if (p.food.servings[p.servingIndex]?.label === 'غرام') return L('%@ غ', Fmt.num(p.quantity));
  const l = servingLabel(p.food.servings[p.servingIndex]?.label ?? 'حصة');
  return p.quantity === 1 ? l : l === '100 غ' || l === '100 g' ? `${Fmt.num(p.quantity * 100)}${l.slice(3)}` : `${Fmt.num(p.quantity, 2)} × ${l}`;
}
export const entryNutrients = e => (e.portion ? amount(e.portion) : e.quick ?? {});
export const entryTitle = e => (e.portion ? title(e.portion.food) : L('إضافة سريعة'));
export const recipePerServing = r => scale(total(r.ingredients.map(amount)), 1 / Math.max(r.servings, 0.01));
export const recipeFood = r => makeFood({ id: 'recipe:' + r.id, name: r.name, nutrients: recipePerServing(r), servings: [{ label: 'حصة', multiplier: 1 }], source: 'recipe' });

// ── Goals ──
export const ACTIVITY = {
  sedentary: ['قليل الحركة', 'أغلب اليوم جالس، مثل العمل المكتبي', 1.25, 3000], light: ['نشاط خفيف', 'أغلب اليوم واقف، مثل التدريس والبيع', 1.4, 6000],
  active: ['نشيط', 'حركة بدنية معظم اليوم', 1.6, 9000], veryActive: ['نشيط جدًا', 'مجهود بدني شاق معظم اليوم', 1.8, 12000],
};
export const MEASURES = { weight: ['الوزن', 'كغ'], neck: ['الرقبة', 'سم'], waist: ['الخصر', 'سم'], hips: ['الورك', 'سم'], bodyFat: ['نسبة الدهون', '٪'] };
export const KCAL_PER_KG = 7700;
/** The body burns less as it gets lighter: about 100 kJ a day for each kilogram (Hall et al., Lancet 2011; the NIH model). */
export const SLOWDOWN = 23.9;
/** Gains from training with weights level off near this many grams of protein per kilogram a day (Morton et al., 2018). */
export const PROTEIN_PER_KG = 1.6;
export const MUSCLE = 'أبني عضل';
export const defaultProfile = () => ({
  id: 'me', name: '', goals: [], barriers: [], activity: 'sedentary', sex: 'male', birth: 946684800 - REF, heightCm: 170, startWeightKg: 75, goalWeightKg: 70, weeklyKg: -0.5,
});
export const defaultSettings = () => ({
  id: 'me', mealNames: ['الفطور', 'الغداء', 'العشاء', 'وجبات خفيفة'], split: { carbs: 50, protein: 20, fat: 30 }, weekdayGoals: {}, mealPercents: [], nutrientGoals: {},
  addExerciseCalories: true, countStepCalories: true, netCarbs: false, waterGoalMl: 2000, cupMl: 250, stepGoal: 8000, fastingHours: 16, showFasting: false, showGLP1: false,
  usePounds: false, useKilojoules: false, showTimestamps: true, reminders: [], useTuning: true,
});
export const defaultLog = day => ({ id: day, waterMl: 0, steps: 0, foodNote: '', exerciseNote: '', isComplete: false });

/** What the user wants for their weight: down, the same, or up. The sign is the sign of the weekly rate. */
export const WAYS = { '-1': 'أنزل وزني', 0: 'أثبت وزني', 1: 'أزيد وزني' };
const RATES = { '-1': [-0.25, -0.5, -0.75, -1], 0: [0], 1: [0.25, 0.5] };
export const Goal = {
  /** Null until one is chosen. */
  way: goals => [-1, 0, 1].find(w => goals.includes(WAYS[w])) ?? null,
  rates: way => RATES[way],
  suggested: way => [-0.5, 0, 0.25][way + 1],
  /** A goal weight has to lie on the side the user chose. */
  fits: (way, goal, now) => way === 0 || (goal - now) * way > 0.05,
  target: (way, now) => Math.round(now + way * Math.max(2, now * (way < 0 ? 0.07 : 0.05))),
  /** The profile changes that make goal weight and weekly rate agree with the chosen way. */
  aim: (p, way, now, goal = p.goalWeightKg) => ({
    goals: [WAYS[way], ...p.goals.filter(g => !Object.values(WAYS).includes(g))],
    goalWeightKg: way === 0 ? now : Goal.fits(way, goal, now) ? goal : Goal.target(way, now),
    weeklyKg: RATES[way].includes(p.weeklyKg) ? p.weeklyKg : Goal.suggested(way),
  }),
  age(birthRef, now = new Date()) {
    const b = fromRef(birthRef);
    const had = now.getMonth() > b.getMonth() || (now.getMonth() === b.getMonth() && now.getDate() >= b.getDate());
    return Math.max(0, now.getFullYear() - b.getFullYear() - (had ? 0 : 1));
  },
  /** Mifflin–St Jeor */
  bmr: (sex, kg, cm, age) => 10 * kg + 6.25 * cm - 5 * age + (sex === 'male' ? 5 : -161),
  minimum: sex => (sex === 'male' ? 1500 : 1200),
  maintenance: (p, kg, now) => Goal.bmr(p.sex, kg, p.heightCm, Goal.age(p.birth, now)) * ACTIVITY[p.activity][2],
  /** `tuned` is what the user's own diary says the formula misses. */
  calories: (p, kg, tuned = 0, now) => Math.max(Goal.minimum(p.sex), Math.round((Goal.maintenance(p, kg, now) + tuned + p.weeklyKg * KCAL_PER_KG / 7) / 10) * 10),
  /** With `grams`: at least that much protein, but no more than 35% of the calories; carbs and fat share the rest as before. */
  macros(c, s, grams = 0) {
    const n = macros4(c, c * s.carbs / 400, c * s.fat / 900, c * s.protein / 400), g = Math.min(grams, c * 0.35 / 4);
    if (!(g > n.protein) || !(s.carbs + s.fat > 0)) return n;
    const left = (c - g * 4) / (c - n.protein * 4);
    return macros4(c, n.carbs * left, n.fat * left, g);
  },
  micros: (sex, c) => ({
    fiber: sex === 'male' ? 38 : 25, sugar: c * 0.15 / 4, saturatedFat: c * 0.1 / 9, transFat: 0, cholesterol: 300, sodium: 2300, potassium: 3500,
    vitaminA: 900, vitaminC: 90, calcium: 1000, iron: sex === 'male' ? 8 : 18,
  }),
  /** Change slows down with time instead of going on in a line. */
  projected: (kg, maintenance, net, days = 35) => kg + (net - maintenance) / SLOWDOWN * (1 - Math.exp(-SLOWDOWN * days / KCAL_PER_KG)),
  /** Days until the goal weight when the calorie goal is kept and recalculated every 4.5 kg, as the app offers. Null when it is over five years away. */
  daysToGoal(p, kg, tuned = 0, now) {
    const way = p.goalWeightKg - kg;
    if (!(way * p.weeklyKg > 0)) return null;
    const burn = Goal.maintenance(p, kg, now) + tuned;
    let w = kg, base = kg, eat = Goal.calories(p, kg, tuned, now);
    for (let d = 1; d <= 1825; d++) {
      w += (eat - burn - SLOWDOWN * (w - kg)) / KCAL_PER_KG;
      if ((p.goalWeightKg - w) * way <= 0) return d;
      if (Math.abs(w - base) >= 4.5) { base = w; eat = Goal.calories(p, w, tuned, now); }
    }
    return null;
  },
  /** What the diary shows the formula misses, in kcal a day. `net` holds the well-logged days, `weights` the weigh-ins as [day number, kg].
   *  A weigh-in trend is noisy, so the less certain it is the less it counts. Null without enough data. */
  correction(net, weights, maintenance) {
    const xs = weights.map(w => w[0]), n = weights.length, sum = a => a.reduce((t, v) => t + v, 0);
    if (net.length < 14 || n < 4 || Math.max(...xs) - Math.min(...xs) < 14) return null;
    const mx = sum(xs) / n, my = sum(weights.map(w => w[1])) / n, sxx = sum(xs.map(x => (x - mx) ** 2)), slope = sum(weights.map(([x, y]) => (x - mx) * (y - my))) / sxx;
    const sse = sum(weights.map(([x, y]) => (y - my - slope * (x - mx)) ** 2)), noise = KCAL_PER_KG ** 2 * Math.max(sse / (n - 2), 0.09) / sxx + 1e4, spread = 62500;
    const raw = sum(net) / net.length - slope * KCAL_PER_KG - maintenance(my);
    return Math.round(Math.min(400, Math.max(-400, raw * spread / (spread + noise))) / 10) * 10 || 0;
  },
  stepCalories: (steps, kg, activity) => Math.max(0, steps - ACTIVITY[activity][3]) * kg * 0.00057,
  exercise: (met, kg, minutes) => met * kg * minutes / 60,
};

// ── Store ── records in memory; `disk` (IndexedDB in the browser) keeps them and is written behind
/** Plain foods people have at breakfast, lunch, dinner and in between, for a diary with no habits yet. */
export const MEAL_IDEAS = [['بيض مسلوق', 'فول مدمس', 'خبز عربي بر', 'لبنة', 'شكشوكة', 'شوفان جاف', 'تميس'], ['كبسة دجاج', 'صدر دجاج مشوي', 'رز بسمتي مطبوخ', 'سلطة خضراء', 'مندي دجاج', 'لبن'], ['شوربة عدس', 'شيش طاووق', 'سلطة خضراء', 'سلمون مطبوخ', 'شاورما دجاج', 'زبادي يوناني'], ['تمر', 'تفاح', 'موز', 'لوز', 'قهوة عربية', 'زبادي يوناني']];

/** Only these leave the device, and only the last week: enough for Claude, and nothing is kept for long. */
export const SYNC_KINDS = new Set(['profile', 'settings', 'entry', 'exercise', 'day', 'measure', 'fast']);
export const SYNC_DAYS = 7;

export const recordDay = (kind, r) => (kind === 'day' ? r.id : r.date ?? null);
export class Store {
  constructor(disk = null) { this.disk = disk; this.rows = new Map(); this.outbox = new Map(); this.meta = {}; this.rev = 0; this.pulling = false; this.onchange = null; }
  load({ rows = [], outbox = [], meta = {} }) {
    for (const r of rows) this.#kind(r.kind).set(r.id, r.value);
    for (const o of outbox) { this.outbox.set(o.key, o.rev); this.rev = Math.max(this.rev, o.rev); }
    this.meta = meta;
  }
  #kind(k) { let m = this.rows.get(k); if (!m) this.rows.set(k, m = new Map()); return m; }
  #queue(kind, id) {
    if (this.pulling || !SYNC_KINDS.has(kind)) return;
    const key = kind + '|' + id;
    this.outbox.set(key, ++this.rev);
    this.disk?.putOut(key, this.rev);
  }
  save(kind, value) { this.#kind(kind).set(value.id, value); this.disk?.put(kind, value.id, value); this.#queue(kind, value.id); this.onchange?.(); return value; }
  delete(kind, id) { if (this.#kind(kind).delete(id)) { this.disk?.del(kind, id); this.#queue(kind, id); this.onchange?.(); } }
  get(kind, id) { return this.#kind(kind).get(id); }
  all(kind) { return [...this.#kind(kind).values()]; }
  on(kind, day) { return this.all(kind).filter(r => recordDay(kind, r) === day); }
  /** In day order; the order of entry is kept inside a day. */
  between(kind, a, b) {
    return this.all(kind).filter(r => { const d = recordDay(kind, r); return d >= a && d <= b; }).sort((x, y) => (recordDay(kind, x) < recordDay(kind, y) ? -1 : recordDay(kind, x) > recordDay(kind, y) ? 1 : 0));
  }
  setMeta(k, v) { if (v == null) delete this.meta[k]; else this.meta[k] = v; this.disk?.putMeta(this.meta); }

  /** `photos` holds progress photos by name, as base64 JPEG. */
  backup(photos) {
    const items = [];
    for (const [kind, m] of this.rows) for (const [id, v] of m) { const day = recordDay(kind, v); items.push({ kind, id, ...(day && { day }), json: JSON.stringify(v) }); }
    return JSON.stringify({ format: 'luqma-backup', version: 1, items, ...(photos && { photos }) });
  }
  /** Replaces everything. The old data stays if the file is not a valid backup. */
  restore(text) {
    let d;
    try { d = JSON.parse(text); d.items = d.items.map(i => ({ kind: i.kind, id: i.id, value: JSON.parse(i.json) })); } catch { d = null; }
    if (d?.format !== 'luqma-backup' || d.version !== 1 || d.items.some(i => typeof i.kind !== 'string' || i.value?.id !== i.id)) throw new Error(L('ملف غير معروف'));
    this.eraseAll();
    for (const i of d.items) this.save(i.kind, i.value);
    return d.photos ?? {};
  }
  eraseAll() { for (const [k, m] of this.rows) for (const id of [...m.keys()]) this.delete(k, id); }

  // ── Sync ── the same contract as Sync.swift
  #recent(kind, id) { const v = this.get(kind, id), d = v && recordDay(kind, v); return !d || d >= Day.add(Day.key(), -SYNC_DAYS); }
  pending() {
    for (const key of [...this.outbox.keys()]) { const [k, id] = split(key); if (!this.#recent(k, id)) this.#drop(key); }
    return this.outbox.size;
  }
  #drop(key) { this.outbox.delete(key); this.disk?.delOut(key); }
  queueAll() {
    this.setMeta('cursor', null); this.setMeta('lastSync', null);
    this.requeue();
  }
  requeue() { for (const k of SYNC_KINDS) for (const r of this.all(k)) if (this.#recent(k, r.id)) this.#queue(k, r.id); }
  /** Sends the queue and takes what is new. Records edited meanwhile stay queued and win. */
  async sync(send, extra = {}, batch = 200) {
    let changed = false, resets = 0;
    this.pending();
    for (;;) {
      const out = [...this.outbox].sort((a, b) => a[1] - b[1]).slice(0, batch);
      const cursor = this.meta.cursor ?? 0;
      const r = await send({
        ...extra, cursor, changes: out.map(([key]) => {
          const [kind, id] = split(key), v = this.get(kind, id), day = v && recordDay(kind, v);
          return { kind, id, ...(day && { day }), ...(v && { json: JSON.stringify(v) }) };
        }),
      });
      for (const [key, rev] of out) if (this.outbox.get(key) === rev) this.#drop(key);
      this.pulling = true;
      try {
        for (const c of r.changes) {
          if (this.outbox.has(c.kind + '|' + c.id)) continue;
          if (c.json) this.save(c.kind, JSON.parse(c.json)); else this.delete(c.kind, c.id);
        }
      } finally { this.pulling = false; }
      this.setMeta('cursor', r.cursor);
      changed ||= r.changes.length > 0;
      // The server had already removed this device's data: send the last week again.
      if (r.reset && resets++ === 0) { this.requeue(); continue; }
      if (out.length < batch && !(r.more && r.cursor > cursor)) break;
    }
    this.setMeta('lastSync', Date.now());
    return changed;
  }
}
const split = key => { const i = key.indexOf('|'); return [key.slice(0, i), key.slice(i + 1)]; };

// ── Journal ── everything the app does to the user's data
export class Journal {
  constructor(store) { this.store = store; }
  get profile() { return { ...defaultProfile(), ...this.store.get('profile', 'me') }; }
  get settings() { return { ...defaultSettings(), ...this.store.get('settings', 'me') }; }
  get isSetUp() { return !!this.store.get('profile', 'me'); }
  setProfile(p) { this.store.save('profile', p); }
  setSettings(change) { const s = { ...this.settings, ...change }; for (const k in s) if (s[k] == null) delete s[k]; this.store.save('settings', s); }
  setUp(p, today = Day.key()) { this.setProfile(p); this.logMeasure('weight', p.startWeightKg, today); this.setSettings({ recalcWeightKg: p.startWeightKg }); this.retune(today); }

  weight(day = Day.key()) { return this.measures('weight').filter(m => m.date <= day).at(-1)?.value ?? this.fallbackWeight ?? this.profile.startWeightKg; }
  /** The goal only moves when the user accepts a recalculation, so it is based on `recalcWeightKg`. */
  get suggestedCalories() { return Goal.calories(this.profile, this.settings.recalcWeightKg ?? this.profile.startWeightKg, this.tunedCalories); }
  get tunedCalories() { const s = this.settings; return s.useTuning ? s.tuning?.kcal ?? 0 : 0; }
  /** Grams for someone who trains with weights; on by itself while the macros are the app's own. */
  get tunedProtein() { const s = this.settings, m = s.split; return s.proteinByWeight ?? (m.carbs === 50 && m.protein === 20 && m.fat === 30) ? s.tuning?.proteinG ?? 0 : 0; }
  /** Once a week, compares what was eaten with how the weight moved over the last four weeks. Returns how far the calorie goal moved. */
  retune(today = Day.key()) {
    const week = Day.add(today, 1 - Day.weekday(today));
    if (!this.isSetUp || this.settings.tuning?.day === week) return 0;
    const old = this.suggestedCalories, p = this.profile, first = Day.add(week, -28), days = Array.from({ length: 28 }, (_, i) => Day.add(first, i));
    const net = days.map(d => this.summary(d)).filter(s => s.food.calories >= 800).map(s => s.net);
    const weights = this.measures('weight').map(m => [days.indexOf(m.date), m.value]).filter(w => w[0] >= 0);
    const lifts = this.store.between('exercise', first, today).filter(e => !e.isCardio).length;
    this.setSettings({ tuning: { day: week, kcal: Goal.correction(net, weights, kg => Goal.maintenance(p, kg)) ?? 0, ...((lifts >= 2 || p.goals.includes(MUSCLE)) && { proteinG: Math.round(this.weight(today) * PROTEIN_PER_KG) }) } });
    return this.settings.customCalories == null ? this.suggestedCalories - old : 0;
  }
  needsRecalculation() { const s = this.settings; return s.customCalories == null && Math.abs(this.weight() - (s.recalcWeightKg ?? this.profile.startWeightKg)) >= 4.5; }
  /** The correction belongs to the old plan, so it is worked out again. */
  recalculate() { this.setSettings({ recalcWeightKg: this.weight(), customCalories: null, tuning: null }); this.retune(); }
  goal(day, exercise = 0) {
    const s = this.settings, own = s.weekdayGoals[Day.weekday(day)], grams = own ? 0 : this.tunedProtein, d = own ?? { calories: s.customCalories ?? this.suggestedCalories, split: s.split };
    const full = c => ({ ...Goal.micros(this.profile.sex, c), ...Goal.macros(c, d.split, grams), ...s.nutrientGoals });
    return { base: full(d.calories), target: full(d.calories + (s.addExerciseCalories ? exercise : 0)) };
  }

  log(day) { return { ...defaultLog(day), ...this.store.get('day', day) }; }
  updateLog(day, change) { return this.store.save('day', { ...this.log(day), ...change }); }
  summary(day) {
    const entries = this.store.on('entry', day), exercises = this.store.on('exercise', day), log = this.log(day);
    const stepCalories = this.settings.countStepCalories ? Goal.stepCalories(log.steps, this.weight(day), this.profile.activity) : 0;
    const burned = exercises.filter(e => e.isCardio).reduce((t, e) => t + e.calories, 0) + stepCalories;
    const goal = this.goal(day, burned), food = { ...macros4(0), ...total(entries.map(entryNutrients)) };
    const meal = i => entries.filter(e => e.meal === i);
    return { day, entries, exercises, log, stepCalories, exerciseCalories: burned, goal, food, remaining: goal.target.calories - food.calories, net: food.calories - burned, meal, mealTotal: i => ({ ...macros4(0), ...total(meal(i).map(entryNutrients)) }) };
  }
  streak(today = Day.key()) {
    const days = new Set([...this.store.all('entry'), ...this.store.all('exercise')].map(e => e.date));
    let d = days.has(today) ? today : Day.add(today, -1), n = 0;
    while (days.has(d)) { n++; d = Day.add(d, -1); }
    return n;
  }
  /** Returns the five-week projection, or null when intake is too low to project from. */
  complete(day) {
    this.updateLog(day, { isComplete: true });
    const s = this.summary(day), w = this.weight(day);
    return s.food.calories < 1000 ? null : Goal.projected(w, Goal.maintenance(this.profile, w) + this.tunedCalories, s.net);
  }

  add(portions, day, meal, at = new Date()) { return portions.map(p => this.store.save('entry', { id: newID(), date: day, meal, portion: { ...p, id: newID() }, loggedAt: toRef(at) })); }
  quickAdd(n, day, meal) { return this.store.save('entry', { id: newID(), date: day, meal, quick: n, loggedAt: toRef() }); }
  copy(entries, day, meal) { for (const e of entries) this.store.save('entry', { ...e, id: newID(), date: day, meal: meal ?? e.meal, loggedAt: toRef() }); }

  /** What to offer first for a meal: the user's own habits there, then common foods. `named` finds a food by its name. */
  ideas(meal, named, limit = 5) {
    const own = this.history({ meal, byFrequency: true, limit: limit - 1 }), have = new Set(own.map(p => p.food.id));
    return [...own, ...MEAL_IDEAS[Math.min(meal, 3)].map(named).filter(f => f && !have.has(f.id)).map(f => portion(f))].slice(0, limit);
  }
  /** Foods from the last 90 days; each keeps the amount last used. */
  history({ meal, byFrequency = false, limit = 60 } = {}) {
    const seen = new Map();
    for (const e of this.store.between('entry', Day.add(Day.key(), -90), '9999')) {
      if (!e.portion || (meal != null && e.meal !== meal)) continue;
      const id = e.portion.food.id, o = seen.get(id);
      if (!o) seen.set(id, { p: e.portion, n: 1, at: e.loggedAt }); else { o.n++; if (e.loggedAt >= o.at) { o.at = e.loggedAt; o.p = e.portion; } }
    }
    return [...seen.values()].sort((a, b) => (byFrequency && b.n - a.n) || b.at - a.at).slice(0, limit).map(o => o.p);
  }
  averages(days) {
    const s = days.map(d => this.summary(d)).filter(x => x.entries.length);
    return { average: s.length ? scale(total(s.map(x => x.food)), 1 / s.length) : macros4(0), logged: s.length };
  }
  topFoods(nutrient, days, limit = 5) {
    const t = new Map();
    for (const e of this.store.between('entry', days[0], days.at(-1))) t.set(entryTitle(e), (t.get(entryTitle(e)) ?? 0) + g0(entryNutrients(e), nutrient));
    return [...t].filter(x => x[1] > 0).sort((a, b) => b[1] - a[1]).slice(0, limit).map(([name, amount]) => ({ name, amount }));
  }
  measures(type) { return this.store.between('measure', '0', '9999').filter(m => m.type === type); }
  /** One value per kind per day; a second weigh-in replaces the first. */
  logMeasure(type, value, day) { const id = `${day}:${type}`; this.store.save('measure', { ...this.store.get('measure', id), id, date: day, type, value }); }
  activeFast() { return this.store.all('fast').filter(f => f.end == null).at(-1); }

  csv(a, b) {
    const cell = v => {
      let s = String(v ?? '');
      if (/^[=+\-@]/.test(s) && Number.isNaN(+s)) s = "'" + s; // would run as a formula in a spreadsheet
      return /[,"\n\r]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
    };
    const file = rows => '\uFEFF' + rows.map(r => r.map(cell).join(',')).join('\r\n') + '\r\n', keys = Object.keys(NUTRIENTS), names = this.settings.mealNames;
    const food = [[...['التاريخ', 'الوجبة', 'الصنف', 'الكمية'].map(tr), ...keys.map(k => `${tr(NUTRIENTS[k][0])} (${tr(NUTRIENTS[k][1])})`)]];
    for (const e of this.store.between('entry', a, b)) { const n = entryNutrients(e); food.push([e.date, tr(names[e.meal] ?? String(e.meal + 1)), entryTitle(e), e.portion ? amountText(e.portion) : '', ...keys.map(k => (n[k] == null ? '' : Fmt.num(n[k], 2)))]); }
    const ex = [['التاريخ', 'التمرين', 'النوع', 'الدقائق', 'السعرات', 'المجموعات', 'التكرارات', 'الوزن كغ'].map(tr)];
    for (const e of this.store.between('exercise', a, b)) ex.push([e.date, tr(e.name), tr(e.isCardio ? 'كارديو' : 'مقاومة'), Fmt.num(e.minutes), Fmt.num(e.calories), e.sets, e.reps, Fmt.num(e.weightKg)]);
    const me = [['التاريخ', 'القياس', 'القيمة', 'الوحدة'].map(tr)];
    for (const m of this.store.between('measure', a, b)) me.push([m.date, tr(MEASURES[m.type][0]), Fmt.num(m.value, 2), tr(MEASURES[m.type][1])]);
    return [['food.csv', file(food)], ['exercise.csv', file(ex)], ['measurements.csv', file(me)]];
  }
}
export const fastHours = (f, now = Date.now()) => Math.max(0, ((f.end ?? now / 1000 - REF) - f.start) / 3600);
