// Finds the food behind a misheard or misspelt name: "كبسه دجاد" is "كبسة دجاج". The iPhone app has the same rules in NameRepair.swift.
import { fold } from './core.js';
/** Letters that sound alike, or that people write for one another. */
const ALIKE = ['ثسصز', 'ذدضظز', 'تطث', 'قكغجخ', 'هحخ', 'اعه', 'يا', 'وا', 'بف', 'نم'];
/** Edits between two words; a letter that sounds alike counts half. Stops early past `most`. */
export function distance(a, b, most) {
  if (Math.abs(a.length - b.length) > most) return Infinity;
  const row = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 0; i < a.length; i++) {
    let diagonal = row[0], least = i + 1;
    row[0] = least;
    for (let j = 0; j < b.length; j++) {
      const swap = a[i] === b[j] ? 0 : ALIKE.some(s => s.includes(a[i]) && s.includes(b[j])) ? 0.5 : 1, v = Math.min(diagonal + swap, row[j] + 1, row[j + 1] + 1);
      diagonal = row[j + 1]; row[j + 1] = v; least = Math.min(least, v);
    }
    if (least > most) return Infinity;
  }
  return row[b.length];
}
const roomFor = n => (n < 3 ? 0 : n === 3 ? 0.5 : n < 7 ? 1 : 2), less = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

export class NameRepair {
  constructor(list) {
    this.known = new Set(list.flatMap(n => fold(n).split(' ')).filter(w => w.length > 2));
    this.names = list.map(n => [n, fold(n).replaceAll(' ', '')]).filter(n => n[1].length > 4);
  }
  /** The words of `query` that no food has are swapped for near ones; the cheapest swap that `hit` knows wins. Null when nothing needs or allows repair. */
  fix(query, hit, most = 2) {
    const q = fold(query).split(' ').filter(Boolean).map(w => (w.length > 4 && w.startsWith('ال') ? w.slice(2) : w));
    if (!q.length || q.length > 5) return null;
    let ways = [[0, []]];
    for (const w of q) {
      const room = Math.min(most, roomFor(w.length)), near = this.known.has(w) ? [[0, w]] : [...this.known].map(b => [distance(w, b, room), b]).filter(x => x[0] <= room);
      const best = near.sort((a, b) => a[0] - b[0] || less(a[1], b[1])).slice(0, 6);
      ways = ways.flatMap(x => best.map(b => [x[0] + b[0], [...x[1], b[1]]])).sort((a, b) => a[0] - b[0]).slice(0, 60);
    }
    for (const [cost, words] of ways) if (cost > 0 && cost <= most) { const f = hit(words.join(' ')); if (f) return f; }
    // Words heard as one, or one as two: "شاور ما دجاج".
    const whole = q.join(''), room = Math.min(most, 1);
    if (whole.length < 5) return null;
    let best = null;
    for (const [name, joined] of this.names) { const d = distance(whole, joined, room); if (d <= room && d < (best?.[0] ?? Infinity)) best = [d, name]; }
    return best && hit(best[1]);
  }
}
