// Says how alike two recipes are, so the shared book does not fill with the same dish under other names.
// No service is asked: a recipe becomes two small lists of weights, one for its name and one for what is in it.
// The name counts by letters in threes, so "الكبسة" and "كبسه" stay close, and rare words count more than "دجاج".
// The foods count by how rare they are and by the square root of their share, so changing 500 g to 450 g is still the same dish.
const fold = s => String(s ?? '').toLowerCase().normalize('NFKD').replace(/[\u0300-\u036f\u064b-\u065f\u0670\u0640]/g, '').replace(/[أإآٱ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي').replace(/گ/g, 'ك').replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
/** Words that say nothing about which dish it is. */
const PLAIN = new Set(fold('بيتي بيتية منزلي منزلية سريع سريعة خفيف خفيفة أخف صحي صحية لذيذ لذيذة شهي شهية طريقة وصفة على طريقتي أصلي أصلية تقليدي تقليدية بالفرن مقرمش مقرمشة سهل سهلة اقتصادي لايت كلاسيكي home homemade style easy quick light healthy classic traditional simple best recipe the a an of with and in my').split(' '));
const STATE = new Set(fold('مطبوخ مطبوخة مشوي مشوية مسلوق مسلوقة نيء نيئة ني جاف جافة طازج طازجة ناشف ناشفة مقلي معلب معلبة مجفف حب كامل قليل خالي الدسم عادي cooked raw fresh dried canned boiled grilled roasted ground whole low fat').split(' '));
/** One food, many names: other countries' words and English lead to the word the app uses. */
const ALIAS = new Map(`روبيان:جمبري قريدس ربيان shrimp prawn;طماطم:بندورة طماط بندوره tomato;رز:ارز تمن rice;معكرونة:مكرونة باستا سباغيتي سباغتي pasta spaghetti macaroni;طحين:دقيق flour;زبادي:روب يوغرت yogurt yoghurt;كوسة:كوسا zucchini courgette;بطاطس:بطاطا potato;لحم:لحمة meat beef lamb;بصل:onion;ثوم:garlic;دجاج:فراخ جاج chicken;بيض:egg;حليب:milk;زبدة:butter;جبن:جبنة cheese;خبز:عيش bread;ليمون:lemon;زيت:oil;جزر:carrot;خيار:cucumber;باذنجان:بتنجان eggplant aubergine;عدس:lentil;حمص:chickpea;فاصوليا:فاصولياء bean;ذرة:corn;موز:banana;شوفان:oat;مانجو:مانجا منجا mango;كبسة:kabsa;شوربة:شربة حساء soup;سلطة:salad;سمك:fish;فطر:مشروم mushroom;كزبرة:coriander cilantro;بقدونس:parsley;نعناع:mint;فلفل:pepper;سكر:sugar;عسل:honey;تمر:date;عصير:juice;كيكة:كيك كعكة cake;فطاير:فطائر pancake;سبانخ:spinach;تونة:tuna;سلمون:salmon;لبن:buttermilk`.split(';').flatMap(l => { const [w, o] = l.split(':'); return o.split(' ').map(x => [fold(x), fold(w)]); }));
const bare = w => { for (const p of ['وال', 'بال', 'كال', 'لل', 'ال']) if (w.startsWith(p) && w.length > p.length + 2) return w.slice(p.length); return /^[وبل]/.test(w) && w.length > 4 ? w.slice(1) : w; };
const words = (s, skip) => { const all = fold(s).split(' ').filter(Boolean).map(w => { const b = bare(w), s = b.replace(/(?<=[a-z]{3})(es|s)$/, ''); return ALIAS.get(b) ?? ALIAS.get(s) ?? b; }), w = all.filter(x => !skip.has(x)); return w.length ? w : all; };
const thirds = w => { const s = ` ${w} `, out = []; for (let i = 0; i + 3 <= s.length; i++) out.push(s.slice(i, i + 3)); return out; };
const cos = (a, b) => { if (a.size > b.size) [a, b] = [b, a]; let t = 0; for (const [k, v] of a) { const o = b.get(k); if (o) t += v * o; } return t; };
const unit = m => { let n = 0; for (const v of m.values()) n += v * v; n = Math.sqrt(n) || 1; for (const [k, v] of m) m.set(k, v / n); return m; };

export class Alike {
  /** book: [{ id, names: [name, ...], foods: [[name, grams], ...] }], the recipes every phone already has.
      Only the words are read here: a recipe is weighed when a new one shares enough with it, so a book of thousands costs a request little. */
  constructor(book) {
    this.n = book.length || 1; this.wf = new Map(); this.ff = new Map(); this.book = book; this.keyed = new Map(); this.signed = []; this.at = new Map();
    book.forEach((r, i) => {
      const has = k => { const l = this.at.get(k); if (l) l.push(i); else this.at.set(k, [i]); };
      for (const w of new Set(r.names.flatMap(x => words(x, PLAIN)))) { this.wf.set(w, (this.wf.get(w) ?? 0) + 1); has('n:' + w); }
      for (const f of new Set(r.foods.map(x => this.key(x[0])))) { this.ff.set(f, (this.ff.get(f) ?? 0) + 1); has('f:' + f); }
    });
  }
  key(name) { let k = this.keyed.get(name); if (k === undefined) { k = words(name, STATE).slice(0, 2).join(' '); if (this.keyed.size < 5000) this.keyed.set(name, k); } return k; }
  /** The recipes of the book that have most in common with this one, by its weighed foods and the words of its name. */
  close(r, s, most = 80) {
    const sum = new Map(), add = (k, v) => { for (const i of this.at.get(k) ?? []) sum.set(i, (sum.get(i) ?? 0) + v); };
    for (const [f, v] of s.foods) add('f:' + f, v * v);
    const w = [...new Set(r.names.flatMap(x => words(x, PLAIN)))].map(x => [x, this.rare(this.wf, x)]), all = w.reduce((t, x) => t + x[1], 0) || 1;
    for (const [x, v] of w) add('n:' + x, v / all);
    return [...sum].sort((a, b) => b[1] - a[1]).slice(0, most).map(([i]) => (this.signed[i] ??= this.sign(this.book[i])));
  }
  rare(m, k) { return Math.log(1 + this.n / (1 + (m.get(k) ?? 0))); }
  sign(r) {
    const names = r.names.filter(Boolean).map(x => { const m = new Map(); for (const w of new Set(words(x, PLAIN))) { const t = thirds(w), v = this.rare(this.wf, w) / Math.sqrt(t.length); for (const k of t) m.set(k, (m.get(k) ?? 0) + v); } return unit(m); });
    const sum = r.foods.reduce((t, x) => t + (+x[1] || 0), 0) || 1, foods = new Map();
    for (const [name, g] of r.foods) { const k = this.key(name); foods.set(k, (foods.get(k) ?? 0) + this.rare(this.ff, k) * Math.sqrt(Math.max(0, g) / sum)); }
    return { id: r.id, names, foods: unit(foods), of: r };
  }
  static score(a, b) {
    const food = cos(a.foods, b.foods); let name = 0;
    for (const x of a.names) for (const y of b.names) name = Math.max(name, cos(x, y));
    return { name, food, same: Alike.same(name, food) };
  }
  /** The limits were set on the app's own recipes: see server/test/alike.test.js. */
  static same(name, food) { return (food >= 0.97 && name >= 0.3) || (food >= 0.9 && name >= 0.45) || (food >= 0.7 && name >= 0.8) || (food >= 0.5 && name >= 0.95); }
  /** What to look a recipe up by in a table: its telling foods and the words of its name. */
  keys(r) {
    const s = this.sign(r), foods = [...s.foods].sort((a, b) => b[1] - a[1]).slice(0, 6).map(x => x[0]);
    const name = [...new Set(r.names.flatMap(x => words(x, PLAIN)))].sort((a, b) => this.rare(this.wf, b) - this.rare(this.wf, a)).slice(0, 5);
    return [...foods.map(f => 'f:' + f), ...name.map(w => 'n:' + w)];
  }
  /** Two recipes with the same print are one recipe, whatever the order of the words. */
  print(r) { return words(r.names[0], PLAIN).sort().join(' ') + '|' + [...this.sign(r).foods].sort((a, b) => b[1] - a[1]).slice(0, 3).map(x => x[0]).sort().join(','); }
  /** The few that come closest, for a closer look by someone who can read. */
  near(r, more = [], n = 6) {
    const s = this.sign(r), out = [];
    for (const o of [...this.close(r, s), ...more.map(x => this.sign(x))]) { if (o.id === r.id) continue; const x = Alike.score(s, o), v = x.food + x.name; if (v >= 0.6 || x.food >= 0.45 || x.name >= 0.4) out.push({ id: o.id, of: o.of, v, same: x.same }); }
    return out.sort((a, b) => b.same - a.same || b.v - a.v).slice(0, n);
  }
  /** The recipe that this one repeats, or null. */
  find(r, more) { const x = this.near(r, more)[0]; return x?.same ? x : null; }
}
