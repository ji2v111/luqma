// The packed food table, shared by the page (basic foods) and the worker (packaged products).
import { fold, per100g } from './core.js';
const KEYS = ['calories', 'protein', 'fat', 'carbs', 'fiber', 'sugar', 'saturatedFat', 'transFat', 'cholesterol', 'sodium', 'potassium', 'calcium', 'iron', 'vitaminC', 'vitaminA'];

export async function unpack(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(url);
  return new Response(r.body.pipeThrough(new DecompressionStream('gzip'))).text();
}
/** ref, name, English name, brand, source, rank, serving, grams, then the nutrients per 100 g. */
export function row(line) {
  const c = line.split('\t'), off = c[4] === '3', nutrients = {};
  KEYS.forEach((k, i) => { if (c[8 + i]) nutrients[k] = +c[8 + i]; });
  return per100g({
    id: off ? 'off:' + c[0] : c[0], name: c[1], nameEn: c[2], brand: c[3], barcode: off ? c[0].replace(/^0+/, '') : '',
    nutrients, serving: c[6], grams: c[7] ? +c[7] : null, source: off ? 'off' : c[4] === '1' ? 'dish' : 'usda',
  });
}
/** Drops the Arabic article so "الرز" also finds "رز". */
const stem = w => (w.length > 4 && w.startsWith('ال') ? w.slice(2) : w);
export const words = text => fold(text).split(' ').filter(Boolean).map(stem);

/** Each word must start a word of the name or brand. One long string is scanned for the longest word; the rest are checked per line. */
export class Table {
  constructor(text) {
    this.lines = text.split('\n');
    this.at = new Uint32Array(this.lines.length + 1);
    const parts = this.lines.map(l => { const c = l.split('\t', 4); return ' ' + fold(`${c[1]} ${c[2]} ${c[3]}`); });
    let n = 0;
    parts.forEach((p, i) => { this.at[i] = n; n += p.length + 1; });
    this.at[parts.length] = n;
    this.hay = parts.join('\n') + '\n';
  }
  #line(pos) { let a = 0, b = this.lines.length - 1; while (a < b) { const m = (a + b + 1) >> 1; if (this.at[m] <= pos) a = m; else b = m - 1; } return a; }
  search(text, limit = 40) {
    const w = words(text);
    if (!w.length) return [];
    const key = ' ' + w.reduce((a, b) => (b.length > a.length ? b : a)), rest = w.map(x => ' ' + x).filter(x => x !== key), exact = text.trim().toLowerCase(), hits = [];
    for (let p = this.hay.indexOf(key); p >= 0;) {
      const i = this.#line(p), line = this.hay.slice(this.at[i], this.at[i + 1] - 1);
      if (rest.every(x => line.includes(x))) {
        const c = this.lines[i].split('\t', 6), whole = w.reduce((n, x) => n + ((line + ' ').includes(` ${x} `) ? 1 : 0), 0) / w.length;
        // Whole-name and whole-word hits first, then common foods, then short names.
        hits.push([+c[5] + (c[1].toLowerCase() === exact ? 700 : 0) + whole * 120 + (line.startsWith(' ' + w[0]) ? 60 : 0) - c[1].length * 4, i]);
      }
      p = this.hay.indexOf(key, this.at[i + 1] - 1);
    }
    return hits.sort((a, b) => b[0] - a[0] || a[1] - b[1]).slice(0, limit).map(([score, i]) => ({ score, food: row(this.lines[i]) }));
  }
}
