// Searches the packaged products off the main thread, so typing never stutters.
import { Table, unpack, row } from './fooddata.js';
let table;
const ready = () => (table ??= unpack('/data/products.bin').then(t => new Table(t)));
let codes;
onmessage = async ({ data: { id, op, arg, limit } }) => {
  let out = null, error;
  try {
    const t = await ready();
    if (op === 'search') out = t.search(arg, limit);
    if (op === 'barcode') {
      codes ??= new Map(t.lines.map((l, i) => [l.slice(0, l.indexOf('\t')).replace(/^0+/, ''), i]));
      const i = codes.get(arg);
      out = i == null ? null : row(t.lines[i]);
    }
    if (op === 'warm') out = t.lines.length;
  } catch (e) { table = null; error = String(e); }
  postMessage({ id, out, error });
};
