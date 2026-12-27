// Pictures and barcodes that were chosen, pasted, dropped or typed: whether they can be used, why not, and what to do. A port of MediaCheck.swift with its screens.
import { html, useState, useEffect, useRef, Icon, Round, Page, Rise, cx, buzz } from './ui.js';
import { L, tr } from './core.js';
import { MEDIA } from './data.js';
import { app } from './state.js';

const TABLE = Object.fromEntries(MEDIA.map(([id, state, title, why, fix]) => [id, { id, state, title, why, fix, args: [] }]));
export const verdict = (id, ...args) => ({ ...TABLE[id], args });

export const MediaCheck = (() => {
  /** The last digit is worked out from the others: from the right, every second digit counts three times. */
  const checks = c => [...c].reverse().reduce((t, d, i) => t + d * (i % 2 ? 3 : 1), 0) % 10 === 0;
  /** The short American form leaves out zeros; this puts them back. */
  const upcE = c => {
    if (!/^[01]\d{7}$/.test(c)) return null;
    const m = c.slice(1, 7), l = m[5], mid = l < 3 ? m.slice(0, 2) + l + '0000' + m.slice(2, 5) : l === '3' ? m.slice(0, 3) + '00000' + m.slice(3, 5) : l === '4' ? m.slice(0, 4) + '00000' + m[4] : m.slice(0, 5) + '0000' + l;
    const full = c[0] + mid + c[7];
    return checks(full) ? full : null;
  };
  const right = n => [8, 12, 13, 14].includes(n), valid = c => /[1-9]/.test(c) && (checks(c) || !!upcE(c)), full = c => (c.length === 8 && !checks(c) ? upcE(c) ?? c : c);
  const kind = c => verdict(/^97[89]\d{10}$/.test(c) ? 'code-book' : /^(0?2)\d+$/.test(c) && (c.length === 13 || (c.length === 12 && c[0] === '2')) ? 'code-shop' : 'code');
  /** The number inside what was typed, pasted or scanned, and whether it is a product's barcode. */
  function barcode(raw) {
    const text = String(raw).replace(/[٠-٩]/g, x => x.charCodeAt(0) - 0x660).replace(/[۰-۹]/g, x => x.charCodeAt(0) - 0x6f0);
    const hit = text.includes('://') ? null : text.split(/[^\d -]+/).map(r => r.replace(/\D/g, '')).find(r => right(r.length) && valid(r));   // "Barcode: 6 281007 023450"
    if (hit) return { code: full(hit), verdict: kind(full(hit)) };
    const n = text.replace(/\D/g, '').length;
    return { code: '', verdict: /\p{L}/u.test(text) ? verdict('code-link') : !n ? verdict('code-empty') : n > 14 ? verdict('code-long', n) : !right(n) ? verdict('code-short', n) : verdict('code-digit') };
  }
  /** How sharp the sharpest edges are: a clear picture has some edges that change fully within a point or two. */
  function sharpest(g, w) {
    const h = Math.floor(g.length / w), count = new Uint32Array(1021);
    for (let y = 1; y < h - 1; y++) for (let x = 1; x < w - 1; x++) { const i = y * w + x; count[Math.abs(4 * g[i] - g[i - 1] - g[i + 1] - g[i - w] - g[i + w])]++; }
    let left = Math.max(1, Math.floor(((w - 2) * (h - 2)) / 500));   // the top 0.2%
    for (let v = 1020; v >= 0; v--) if ((left -= count[v]) <= 0) return v;
    return 0;
  }
  /** `gray` is the picture in shades of gray, its long side at most 512. */
  function photo(width, height, gray, columns) {
    const size = `${width}×${height}`;
    if (Math.min(width, height) < 200) return verdict('photo-small', size);
    if (columns < 3 || gray.length < columns * 3) return verdict('photo-open');
    let sum = 0, sq = 0; for (const v of gray) sum += v; const mean = sum / gray.length; for (const v of gray) sq += (v - mean) ** 2;
    const spread = Math.sqrt(sq / gray.length);
    return spread < 3 ? verdict('photo-blank') : mean < 38 ? verdict('photo-dark') : mean > 243 && spread < 22 ? verdict('photo-bright') : sharpest(gray, columns) < 26 ? verdict('photo-blur') : verdict('photo', size);
  }
  /** Opens a file the user gave. `image` is there unless it was turned down. */
  async function open(file) {
    if (!/^image\//.test(file.type) && !/\.(jpe?g|png|webp|heic|heif|gif|avif|bmp)$/i.test(file.name ?? '')) return { verdict: verdict('photo-type') };
    if (file.size > 40e6) return { verdict: verdict('photo-heavy', Math.round(file.size / 1e6)) };
    let image; try { image = await createImageBitmap(file, { imageOrientation: 'from-image' }); } catch { return { verdict: verdict('photo-open') }; }
    const k = Math.min(1, 512 / Math.max(image.width, image.height)), w = Math.max(1, Math.round(image.width * k)), h = Math.max(1, Math.round(image.height * k));
    const c = document.createElement('canvas'); c.width = w; c.height = h;
    const g = c.getContext('2d', { willReadFrequently: true }); g.fillStyle = '#fff'; g.fillRect(0, 0, w, h); g.drawImage(image, 0, 0, w, h);
    const px = g.getImageData(0, 0, w, h).data, gray = new Uint8Array(w * h);
    for (let i = 0; i < gray.length; i++) gray[i] = (px[i * 4] * 299 + px[i * 4 + 1] * 587 + px[i * 4 + 2] * 114) / 1000;
    const v = photo(image.width, image.height, gray, w);
    if (v.state === 'bad') { image.close(); image = null; }
    return { verdict: v, image };
  }
  return { barcode, photo, open };
})();

/** What the clipboard holds: { file } or { text }, or { verdict } when there is nothing to use. */
export async function clipboard() {
  if (!navigator.clipboard?.read) return { verdict: verdict('paste-key') };
  try {
    let text = '';
    for (const item of await navigator.clipboard.read()) {
      const type = item.types.find(t => t.startsWith('image/'));
      if (type) return { file: new File([await item.getType(type)], 'pasted', { type }) };
      if (item.types.includes('text/plain')) text ||= (await (await item.getType('text/plain')).text()).trim();
    }
    return text ? { text } : { verdict: verdict('paste-empty') };
  } catch (e) { return { verdict: verdict(e.name === 'NotAllowedError' ? 'paste-denied' : 'paste-empty') }; }
}
/** Ctrl+V and dropping a file, while this page is the one on top. */
export function useDrops(nav, file, text) {
  const S = useRef({}).current; S.file = file; S.text = text;
  useEffect(() => {
    const top = () => app.layers.at(-1)?.nav === nav, first = d => [...(d?.files ?? [])][0];
    const paste = e => {
      if (!top()) return;
      const f = first(e.clipboardData), t = e.clipboardData?.getData('text/plain');
      if (f) { e.preventDefault(); S.file(f); } else if (t && S.text && !e.target.closest?.('input,textarea')) { e.preventDefault(); S.text(t); }
    };
    const over = e => { if (top()) e.preventDefault(); }, drop = e => { if (!top()) return; e.preventDefault(); const f = first(e.dataTransfer); if (f) S.file(f); };
    document.addEventListener('paste', paste); document.addEventListener('dragover', over); document.addEventListener('drop', drop);
    return () => { document.removeEventListener('paste', paste); document.removeEventListener('dragover', over); document.removeEventListener('drop', drop); };
  }, []);
}
export const PickFile = ({ icon, t, cls = 'soft', camera, on }) => html`<label class=${'btn ' + cls}><${Icon} n=${icon} s=${22} /><span>${t}</span><input type="file" accept="image/*" capture=${camera ? 'environment' : undefined} onChange=${e => { const f = e.target.files[0]; e.target.value = ''; if (f) on(f); }} /></label>`;
export const PasteBtn = ({ on }) => html`<button class="btn soft" onClick=${async () => { buzz(); on(await clipboard()); }}><${Icon} n="clipboard-text" s=${22} /><span>${L('لصق')}</span></button>`;

const FACE = { ok: 'check', warn: 'warning', bad: 'x' };
export const Verdict = ({ v, nav, children }) => v && html`<section class=${cx('verdict', v.state)} role="status" key=${v.id + v.args}><span class="vmark"><${Icon} n=${FACE[v.state]} s=${20} /></span><div class="grow"><b>${tr(v.title)}</b>${v.why && html`<p>${L(v.why, ...v.args)}</p>`}
  ${v.fix && html`<p class="vfix"><${Icon} n="lightbulb" s=${17} /><span>${tr(v.fix)}</span></p>`}${children}${v.state !== 'ok' && nav && html`<button class="link" onClick=${() => nav.page(MediaGuide)}>${L('دليل الصور والباركود')}</button>`}</div></section>`;

/** Draws a real EAN-13, so the picture in the guide can be scanned. */
const bars = c => {
  const A = ['0001101', '0011001', '0010011', '0111101', '0100011', '0110001', '0101111', '0111011', '0110111', '0001011'], R = d => A[d].replace(/./g, b => 1 - b), G = d => [...R(d)].reverse().join('');
  const mix = ['AAAAAA', 'AAGAGG', 'AAGGAG', 'AAGGGA', 'AGAAGG', 'AGGAAG', 'AGGGAA', 'AGAGAG', 'AGAGGA', 'AGGAGA'][c[0]];
  return '101' + [...c.slice(1, 7)].map((d, i) => (mix[i] === 'A' ? A[d] : G(d))).join('') + '01010' + [...c.slice(7)].map(R).join('') + '101';
};
const Bars = ({ cut }) => html`<svg viewBox="0 0 107 62" aria-hidden="true">${[...bars('6281007023450')].map((b, i) => b === '1' && (!cut || i < 58) && html`<rect x=${i + 6} y="6" width="1.02" height=${i < 3 || i > 91 || (i > 44 && i < 50) ? 48 : 42} />`)}<text x="53" y="60" text-anchor="middle">${cut ? '6 281007' : '6 281007 023450'}</text></svg>`;
export const GuideLink = ({ nav }) => html`<button class="link guidelink" onClick=${() => nav.page(MediaGuide)}><${Icon} n="question" s=${18} />${L('وش الصور والباركود المقبول؟')}</button>`;

/** The user's guide: what is accepted, how to paste, and every message with its cure. */
export function MediaGuide({ nav }) {
  const [open, setOpen] = useState(null), trouble = MEDIA.filter(([id, s]) => s !== 'ok' && id !== 'photo-food');   // only the iPhone looks at pictures by itself
  const Good = ({ ok, children, t }) => html`<div class=${cx('sample', ok ? 'ok' : 'bad')}><div>${children}</div><span><${Icon} n=${ok ? 'check' : 'x'} s=${14} />${t}</span></div>`;
  const part = (i, icon, t, body) => html`<${Rise} i=${i}><section class="card gpart"><div class="row"><${Round} n=${icon} s=${42} /><h3>${t}</h3></div>${body}</section><//>`;
  return html`<${Page} t=${L('دليل الصور والباركود')} nav=${nav} cls="stack pickpage">
    ${part(0, 'barcode', L('الباركود المقبول'), html`<div class="samples"><${Good} ok t=${L('كامل ومستقيم')}><${Bars} /><//><${Good} t=${L('مقصوص')}><${Bars} cut /><//></div>
      <ul><li>${L('خطوط طولية وتحتها 8 أو 12 أو 13 رقم، ونتأكد من الرقم أول ما تكتبه أو تلصقه')}</li><li>${L('الأنواع: EAN-13 وEAN-8 وUPC-A وUPC-E، وهي اللي على المنتجات الغذائية')}</li><li>${L('ما نقبل رمز QR ولا باركود الكتب، والباركود اللي يطبعه ميزان المحل ما يدل على منتج')}</li></ul>`)}
    ${part(1, 'image', L('الصورة المقبولة'), html`<div class="samples"><${Good} ok t=${L('كامل وواضح')}><img src="/dishes/kabsa.webp" alt="" /><//><${Good} t=${L('مهزوز ومظلم')}><img class="blurred" src="/dishes/kabsa.webp" alt="" /><//></div>
      <ul><li>${L('JPG أو PNG أو WebP أو HEIC، من 200×200 وفوق، ولين 40 ميجا')}</li><li>${L('الأكل: من فوق، والصحن كامل، وجنبه ملعقة لو تقدر عشان يبين حجمه')}</li><li>${L('الملصق: جدول القيم الغذائية كامل ومستقيم، والأرقام مقروءة')}</li></ul>`)}
    ${part(2, 'clipboard-text', L('كيف تلصق؟'), html`<ul><li>${L('الجوال: اضغط على الصورة أو رقم الباركود مطولًا ثم «نسخ»، وارجع هنا واضغط «لصق»')}</li><li>${L('الكمبيوتر: Ctrl وV، أو اسحب الصورة وارمها في الصفحة')}</li><li>${L('الصورة تبقى على جهازك، وما تنرسل إلا لما تضغط زر القراءة')}</li></ul>`)}
    ${part(3, 'lightbulb', L('طلعت لك رسالة؟ هذا حلها'), html`<div class="faq">${trouble.map(([id, state, title, why, fix]) => html`<div key=${id} class=${cx('kgroup', open === id && 'open')}><button class="row" aria-expanded=${open === id} onClick=${() => { buzz(); setOpen(open === id ? null : id); }}><i class=${'dot ' + state}></i><b class="grow">${tr(title)}</b><span class="turn"><${Icon} n="caret-down" s=${15} /></span></button><div class="fold"><div><p class="mute">${why.includes('%@') ? '' : tr(why)}</p><p class="vfix"><${Icon} n="lightbulb" s=${17} /><span>${tr(fix)}</span></p></div></div></div>`)}</div>`)}<//>`;
}
