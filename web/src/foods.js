// The food database: basic foods and dishes in the page, 126,000 packaged products in a worker.
import { Table, unpack, row, words } from './fooddata.js';
import { STAPLES, bulk } from './staples.js';
import { normalizeBarcode } from './logic.js';
import { NameRepair } from './names.js';

export class Foods {
  async open() {
    this.base = new Table(await unpack('/data/basics.bin'));
    this.names = new Map();
    for (const l of this.base.lines) { const c = l.split('\t', 5); if (+c[4] < 2 && !this.names.has(c[1])) this.names.set(c[1], l); }
    return this;
  }
  #ask(op, arg, limit) {
    if (!this.worker) {
      this.worker = new Worker('/src/worker.js', { type: 'module' }); this.calls = new Map(); this.n = 0;
      this.worker.onmessage = ({ data }) => { const c = this.calls.get(data.id); this.calls.delete(data.id); if (data.error) c?.reject(new Error(data.error)); else c?.resolve(data.out); };
      this.worker.onerror = e => { for (const c of this.calls.values()) c.reject(e); this.calls.clear(); this.worker = null; };
    }
    return new Promise((resolve, reject) => { const id = ++this.n; this.calls.set(id, { resolve, reject }); this.worker.postMessage({ id, op, arg, limit }); });
  }
  warm() { return this.#ask('warm').then(n => (this.products = n)).catch(() => {}); }
  /** The basic foods at once; `search` adds the products. */
  quick(text, limit = 40) {
    const w = words(text);
    let r = this.base.search(text, limit);
    if (!r.length) r = this.base.search(w.map(bulk).join(' '), limit);
    const f = w.length === 1 && this.named(STAPLES.get(w[0]) ?? STAPLES.get(w[0].replace(/^ال/, '')));
    return f ? [{ score: 1e9, food: f }, ...r.filter(h => h.food.id !== f.id)].slice(0, limit) : r;
  }
  async search(text, limit = 40) {
    const more = await this.#ask('search', text, limit).catch(() => []);
    return [...this.quick(text, limit), ...more].sort((a, b) => b.score - a.score).slice(0, limit).map(h => h.food);
  }
  /** The food a spoken or typed name most likely means. A name that only a packaged product matches is corrected only when the mistake is tiny. */
  async first(text) {
    const basic = this.quick(text, 1)[0]?.food;
    if (basic) return basic;
    const product = (await this.search(text, 1))[0] ?? null;
    this.repair ??= new NameRepair(this.base.lines.flatMap(l => { const c = l.split('\t', 5); return +c[4] < 2 ? [c[1], c[2]].filter(Boolean) : []; }));
    return this.repair.fix(text, q => this.quick(q, 8).find(h => this.names.has(h.food.name))?.food ?? null, product ? 0.5 : 2) ?? product;
  }
  /** Exact Arabic name of a curated food. */
  named(name) { const l = this.names.get(name); return l ? row(l) : null; }
  /** Every kitchen with its dishes, the fullest first. */
  get kitchens() {
    if (!this.places) { const m = new Map(); for (const l of this.base.lines) { const c = l.split('\t', 5); if (c[4] === '1' && c[3]) m.set(c[3], [...(m.get(c[3]) ?? []), l]); } this.places = [...m].map(([name, l]) => ({ name, count: l.length, dishes: () => l.map(row) })).sort((a, b) => b.count - a.count); }
    return this.places;
  }
  async barcode(code) { const c = normalizeBarcode(code); return c ? this.#ask('barcode', c).catch(() => null) : null; }
  get count() { return this.base.lines.length + (this.products ?? 125851); }
}
