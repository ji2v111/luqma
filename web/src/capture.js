// Barcode, voice and photos.
import { html, useState, useEffect, useRef, Icon, Round, Btn, Notice, Form, Section, Act, Page, Chips, Spin, Rise, cx, buzz, still } from './ui.js';
import { L, Lang, portion, weighed, total, amount, title, title as titleText } from './core.js';
import { parsePhrase, resolveItem, normalizeBarcode, offProduct } from './logic.js';
import { AI, AIKeys, titleOf } from './ai.js';
import { AIView, AISetup, AINotice } from './aiview.js';
import { app, Cloud, Prefs, Photos, shrink, base64, refresh } from './state.js';
import { FoodDetail, CreateFood, Portions, MacroLine, SearchView, intoMeal } from './food.js';
import { openClaude, QuickAdd } from './today.js';
import { AdvancedView } from './more.js';
import { MediaCheck, PickFile, PasteBtn, Verdict, GuideLink, useDrops, verdict } from './media.js';

const Codes = {
  /** The browser's own reader where there is one (Android), else ZXing (iPhone). Both work offline. */
  async read(image) {
    if (Codes.native === undefined) {
      try { Codes.native = window.BarcodeDetector && (await BarcodeDetector.getSupportedFormats()).includes('ean_13') ? new BarcodeDetector({ formats: ['ean_13', 'ean_8', 'upc_a', 'upc_e'] }) : null; } catch { Codes.native = null; }
    }
    if (Codes.native) return (await Codes.native.detect(image))[0]?.rawValue ?? null;
    Codes.zx ??= new Promise((ok, no) => { const s = document.createElement('script'); s.src = '/vendor/zxing.js'; s.onload = () => { ZXingWASM.prepareZXingModule({ overrides: { locateFile: () => '/vendor/zxing.wasm' } }); ok(ZXingWASM); }; s.onerror = () => { Codes.zx = null; no(new Error('zxing')); }; document.head.append(s); });
    const zx = await Codes.zx, w = image.videoWidth || image.width, h = image.videoHeight || image.height, k = Math.min(1, 1280 / Math.max(w, h));
    const c = (Codes.canvas ??= document.createElement('canvas')); c.width = w * k; c.height = h * k;
    const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(image, 0, 0, c.width, c.height);
    return (await zx.readBarcodes(g.getImageData(0, 0, c.width, c.height), { formats: ['EAN13', 'EAN8', 'UPCA', 'UPCE'], tryHarder: true, maxNumberOfSymbols: 1 }))[0]?.text ?? null;
  },
  /** Whether a QR code is there instead: people often point at it. */
  async qr(image) {
    try {
      if (Codes.native) return (await (Codes.square ??= new BarcodeDetector({ formats: ['qr_code'] })).detect(image)).length > 0;
      await Codes.read(image);
      const c = Codes.canvas, zx = await Codes.zx;
      return (await zx.readBarcodes(c.getContext('2d').getImageData(0, 0, c.width, c.height), { formats: ['QRCode'], maxNumberOfSymbols: 1 })).length > 0;
    } catch { return false; }
  },
};
/** The user's own foods, then the saved products, then Open Food Facts. */
async function look(raw) {
  const code = normalizeBarcode(raw), mine = code && app.store.all('food').find(f => f.food.barcode === code);
  if (mine) return { food: mine.food };
  const f = await app.foods.barcode(raw);
  if (f) return { food: f };
  if (!Cloud.online) return { offline: true };
  try { const o = await offProduct(raw); return o ? { food: o } : {}; } catch { return { offline: true }; }
}

export function BarcodeView({ nav, meal }) {
  const video = useRef(), S = useRef({ busy: false }).current, [cam, setCam] = useState('wait'), [miss, setMiss] = useState(null), [busy, setBusy] = useState(false), [typed, setT] = useState(''), [told, tell] = useState(null), [kept, keep] = useState(null);
  S.paused = !!miss || app.layers.at(-1)?.nav !== nav; S.quiet = !!told || !!typed;
  if (S.paused || S.quiet) S.since = 0;
  const find = async raw => {
    if (S.busy || !raw) return;
    S.busy = true; setBusy(true);
    const r = await look(raw);
    S.busy = false; setBusy(false);
    if (!S.alive) return;
    tell(null);
    if (r.food) nav.sheet(FoodDetail, { start: portion(r.food), meal, logged: nav.close }); else setMiss({ code: raw, offline: r.offline });
  };
  /** Typed or pasted: says what is wrong with the number before searching for it. */
  const enter = raw => { const { code, verdict: v } = MediaCheck.barcode(raw); keep(null); tell(v.id === 'code' ? null : v); if (code && v.state !== 'bad') find(code); };
  const open = async file => {
    if (S.busy) return;
    S.busy = true; setBusy(true); setMiss(null); keep(null); tell(null);
    const { verdict: v, image } = await MediaCheck.open(file), code = image && await Codes.read(image).catch(() => null), qr = image && !code && await Codes.qr(image);
    image?.close(); S.busy = false; setBusy(false);
    if (!S.alive) return;
    if (code) return enter(code);
    tell(image ? verdict(qr ? 'code-qr' : 'code-none') : v); if (image) keep(file);
  };
  const pasted = c => (c.file ? open(c.file) : c.text ? (setT(c.text.length < 40 ? c.text : ''), enter(c.text)) : tell(c.verdict));
  useDrops(nav, open, t => pasted({ text: t }));
  useEffect(() => {
    S.alive = true;
    let stream, timer;
    (async () => {
      try {
        stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment', width: { ideal: 1920 }, height: { ideal: 1080 } } });
        if (!S.alive) return stream.getTracks().forEach(t => t.stop());
        video.current.srcObject = stream; await video.current.play(); setCam('on');
        /** A camera that sees nothing it can use says so, instead of looking on in silence. */
        const hint = async () => {
          S.since ||= Date.now(); S.turn = (S.turn ?? 0) + 1;
          if (S.turn % 5 === 0 && await Codes.qr(video.current)) { if (S.alive && !S.quiet && !S.paused) { buzz(30); tell(verdict('code-qr')); } } else if (Date.now() - S.since > 8000 && !S.quiet) tell(verdict('code-wait'));
        };
        const tick = async () => {
          if (!S.alive) return;
          if (!S.paused && !S.busy && !document.hidden && video.current?.videoWidth) {
            try { const c = await Codes.read(video.current); if (c && !(S.last?.[0] === c && Date.now() - S.last[1] < 3000)) { S.last = [c, Date.now()]; buzz(30); await find(c); } else if (!c && !S.quiet) await hint(); } catch (e) { console.warn(e); }
          }
          timer = setTimeout(tick, 180);
        };
        tick();
      } catch { if (S.alive) setCam('off'); }
    })();
    return () => { S.alive = false; clearTimeout(timer); stream?.getTracks().forEach(t => t.stop()); };
  }, []);
  const photo = () => { const code = miss?.code ?? ''; setMiss(null); nav.page(PhotoView, { kind: 'product', meal, barcode: code }); }, right = MediaCheck.barcode(typed).code;
  return html`<${Page} t=${L('مسح الباركود')} nav=${nav} cls="scan">
    <div class="camera"><video ref=${video} playsinline muted></video>
      ${cam === 'on' ? html`<div class=${cx('frame', busy && 'busy')}><i></i><i></i><i></i><i></i><u></u>${busy && html`<${Spin} s=${64} color="dark" />`}</div>` : cam === 'off' && html`<div class="camoff"><${Icon} n="camera" s=${34} /><b>${L('الكاميرا مقفلة')}</b><p>${L('اسمح للموقع بالكاميرا من إعدادات المتصفح، أو اكتب رقم الباركود تحت')}</p></div>`}</div>
    ${miss ? html`<section class="card up"><h3>${miss.offline ? L('المنتج مو محفوظ في جوالك') : L('ما لقينا هالمنتج')}</h3><p class="mute s">${miss.offline ? L('نحتاج نت للبحث عنه. تقدر تصوّر الملصق الآن وتنرسل الصورة لحالها أول ما يرجع النت') : L('صوّر ملصق القيم الغذائية ويقراه Claude، أو اكتبه بنفسك')}</p>
        <${Btn} icon="camera" onClick=${photo}>${L('صوّر الملصق')}<//><div class="row"><${Btn} cls="soft" onClick=${() => nav.page(CreateFood, { barcode: miss.code, saved: p => intoMeal(meal, i => { app.log([p], i); nav.close(); }, { name: title(p.food), kcal: p.food.nutrients.calories }) })}>${L('أضفه يدويًا')}<//><${Btn} cls="soft" onClick=${() => { S.last = null; setMiss(null); }}>${L('امسح غيره')}<//></div></section>`
      : html`<${Verdict} v=${told} nav=${nav}>${kept && html`<button class="btn soft" onClick=${() => nav.page(PhotoView, { kind: 'product', meal, file: kept })}><${Icon} n="image" s=${20} /><span>${L('اقرأ الملصق في هذه الصورة')}</span></button>`}<//>
        <form class="row" onSubmit=${e => { e.preventDefault(); enter(typed); }}><label class=${cx('pillinput codein', right && 'right')}><input inputmode="numeric" dir="auto" placeholder=${L('أو اكتب رقم الباركود')} aria-label=${L('أو اكتب رقم الباركود')} value=${typed} onInput=${e => { setT(e.target.value); tell(null); }} />${right && html`<${Icon} n="seal-check" s=${22} />`}</label><button class="plus" disabled=${!typed.trim() || busy} aria-label=${L('بحث')}><${Round} n="magnifying-glass" s=${52} bg="var(--brand)" fg="var(--on)" /></button></form>
        <div class="row pair pick3"><${PickFile} icon="image" t=${L('صورة باركود')} on=${open} /><${PasteBtn} on=${pasted} /><button class="btn soft" onClick=${photo}><${Icon} n="camera" s=${22} /><span>${L('صوّر الملصق')}</span></button></div><${GuideLink} nav=${nav} />`}<//>`;
}

function Review({ nav, items, on, meal, t }) {
  const n = total(items.map(amount)), add = () => intoMeal(meal, i => app.log(items, i) && nav.close(), { name: items.map(p => title(p.food)).slice(0, 3).join(L('، ')), kcal: n.calories });
  return html`<${Page} t=${t} nav=${nav} foot=${html`<${Btn} disabled=${!items.length} onClick=${add}>${L('تسجيل %@ أصناف', items.length)}<//>`}><${Form}>
    <${Section}><${MacroLine} n=${n} /><//><${Portions} t=${L('راجع الأصناف والكميات')} items=${items} on=${on} nav=${nav} /><//><//>`;
}

export function VoiceView({ nav, meal }) {
  const [lang, setLang] = useState(Prefs.get('voice', Lang.en ? 'en-US' : 'ar-SA')), [text, setText] = useState(''), [on, setOn] = useState(false), [err, setE] = useState(null), [items, set] = useState(null), rec = useRef();
  const Speech = window.SpeechRecognition ?? window.webkitSpeechRecognition;
  const stop = () => { rec.current?.stop(); rec.current = null; setOn(false); };
  useEffect(() => stop, []);
  const start = () => {
    setE(null);
    if (!Speech) return setE(L('متصفحك ما يدعم التعرف على الكلام. اكتب أكلك، أو استخدم زر الميكروفون في الكيبورد'));
    const r = new Speech(); rec.current = r;
    r.lang = lang; r.interimResults = true; r.continuous = true;
    r.onresult = e => setText([...e.results].map(x => x[0].transcript).join(' '));
    r.onerror = e => { if (e.error !== 'aborted' && e.error !== 'no-speech') setE(e.error === 'network' ? L('التعرف على الكلام في متصفحك يحتاج نت. اكتب أكلك') : e.error === 'not-allowed' ? L('اسمح للموقع بالميكروفون من إعدادات المتصفح، أو اكتب أكلك') : L('التعرف على الكلام غير متاح الآن. اكتب أكلك')); };
    r.onend = () => setOn(false);
    try { r.start(); setOn(true); buzz(14); } catch { setE(L('تعذر تشغيل الميكروفون')); }
  };
  const analyze = async () => {
    stop();
    const parsed = parsePhrase(text, w => app.foods.quick(w, 1).length > 0), mine = app.store.all('food').map(f => f.food);
    const hits = (await Promise.all(parsed.map(p => resolveItem(p, app.foods, mine)))).filter(Boolean);
    if (!hits.length) return setE(L('ما تعرفنا على أي صنف. جرّب تكتب اسم الأكل والكمية'));
    if (hits.length < parsed.length) app.show(L('فيه %@ ما تعرفنا عليه', parsed.length - hits.length));
    set(hits);
  };
  if (items) return html`<${Review} nav=${nav} t=${L('تسجيل صوتي')} items=${items} on=${set} meal=${meal} />`;
  return html`<${Page} t=${L('تسجيل صوتي')} nav=${nav} foot=${html`<${Btn} disabled=${!text.trim()} onClick=${analyze}>${L('عرض الأصناف')}<//>`}><div class="stack pad center">
    <${Chips} items=${[['ar-SA', 'العربية'], ['en-US', 'English']]} pick=${lang} disabled=${on} on=${v => { setLang(v); Prefs.set('voice', v); }} />
    <textarea class="card speech" dir="auto" rows="4" placeholder=${L('مثال: بيضتين وكوب حليب و100 جرام رز')} aria-label=${L('تسجيل صوتي')} value=${text} onInput=${e => setText(e.target.value)}></textarea>
    ${err && html`<${Notice} text=${err} />`}
    <button class=${cx('mic', on && 'on')} aria-label=${on ? L('إيقاف') : L('تكلم')} onClick=${on ? stop : start}><i></i><i></i><i></i><${Round} n=${on ? 'stop' : 'microphone'} s=${104} bg="var(--brand)" fg="var(--on)" /></button>
    <p class="mute">${on ? L('نسمعك، قل وش أكلت وكم') : L('اضغط وتكلم، أو اكتب فوق')}</p></div><//>`;
}

/** A photo of a meal or a product's label. A barcode in the picture is looked up first; the rest needs an AI service or the linked Claude. */
export function PhotoView({ nav, kind, meal, barcode = '', file: given }) {
  const [shot, setShot] = useState(null), [note, setNote] = useState(''), [items, set] = useState(null), [busy, setB] = useState(false), [sent, setSent] = useState(false), [err, setE] = useState(null), [told, tell] = useState(null), code = useRef(barcode), page = useRef();
  const product = kind === 'product', ai = AIKeys.active, linked = !!Cloud.link, title = product ? L('تصوير منتج') : L('تصوير الوجبة');
  useEffect(() => () => shot && URL.revokeObjectURL(shot.url), [shot]);
  /** Every answer stands right under the picture, so the page goes back up to it. */
  const up = () => page.current?.closest('.scroll')?.scrollTo({ top: 0, behavior: still() ? 'auto' : 'smooth' });
  const say = v => { tell(v); up(); if (v.state !== 'ok') buzz(30); };
  const take = async file => {
    setE(null); tell(null); setB(true); code.current = barcode;
    const { verdict: v, image } = await MediaCheck.open(file);
    tell(v);
    up();
    if (!image) { setShot(null); setB(false); return; }
    try {
      const blob = await shrink(file, 1400, 0.72); setShot({ blob, url: URL.createObjectURL(blob) });
      const c = MediaCheck.barcode(await Codes.read(image).catch(() => null) ?? '').code;
      if (c) { code.current = c; const r = await look(c); if (r.food) { tell(verdict('code')); nav.sheet(FoodDetail, { start: portion(r.food), meal, logged: nav.close }); } else tell(verdict(r.offline ? 'code-offline' : 'code-miss', c)); }
      else if (product && await Codes.qr(image)) tell(verdict('code-qr'));
      else if (!ai && !linked) tell(verdict(product ? 'label-next' : 'photo-next'));
    } catch { setShot(null); tell(verdict('photo-open')); }
    image.close(); setB(false);
  };
  const pasted = c => (c.file ? take(c.file) : tell(c.verdict ?? verdict('paste-text')));
  useDrops(nav, take, () => tell(verdict('paste-text')));
  useEffect(() => { if (given) take(given); }, []);
  const send = () => intoMeal(meal, sendTo, { name: note.trim() || (product ? L('منتج') : L('وجبة')) });
  const sendTo = async meal => { try { await Cloud.send(shot.blob, { kind, day: app.day, meal, note: note.trim(), barcode: code.current }); setSent(true); } catch { setE(L('ما قدرنا نحفظ الصورة')); } };
  const scan = async () => {
    setB(true); setE(null);
    try { const f = await AI.photo(ai, await base64(shot.blob), { label: product, hint: note.trim() }); if (f.foods.length) set(f.foods.map(weighed)); else say(verdict((product ? 'label-' : 'photo-') + (f.seen ? 'other' : 'none'), f.seen)); } catch (e) { setE(e.kind ? e : L('تعذر التحليل. تأكد من الإنترنت وحاول مرة ثانية')); up(); }
    setB(false);
  };
  /** The picture could be opened, but nothing in it can be logged: offer the other ways. */
  const nothing = !!shot && /^(photo-(none|other|food|next)|label-|code-(qr|miss|offline))/.test(told?.id ?? '');
  const byHand = () => nav.page(CreateFood, { barcode: code.current, saved: p => intoMeal(meal, i => { app.log([p], i); nav.close(); }, { name: titleText(p.food), kcal: p.food.nutrients.calories }) });
  if (items) return html`<${Review} nav=${nav} t=${title} items=${items} on=${set} meal=${meal} />`;
  if (sent) return html`<${Page} t=${title} nav=${nav} foot=${html`<${Btn} onClick=${() => { openClaude(); nav.close(); }}>${L('انسخ الطلب وافتح Claude')}<//><${Btn} cls="soft" onClick=${nav.close}>${L('تمام')}<//>`}><div class="sentpage"><${Rise}><${Round} n="sparkle" s=${96} bg="var(--brand)" fg="var(--on)" /><//><${Rise} i=${1}><h2>${Cloud.online ? L('في الطريق إلى Claude') : L('محفوظة لين يرجع النت')}</h2><//><${Rise} i=${2}><p class="mute">${L('افتح Claude وقل له: اقرأ صور لقمة. بعدها ترجع القيم والكميات ليومك لحالها')}</p><//></div><//>`;
  return html`<${Page} t=${title} nav=${nav} foot=${shot && (linked || ai) && html`${linked && html`<${Btn} icon="sparkle" cls=${nothing ? 'soft' : 'primary'} disabled=${busy} onClick=${send}>${L('أرسلها إلى Claude')}<//>`}${ai && html`<${Btn} cls=${linked || nothing ? 'soft' : 'primary'} disabled=${busy} onClick=${scan}>${L('اقرأها الآن مع %@', titleOf(ai))}<//>`}`}><div class="stack pad" ref=${page}>
    <div class=${cx('shot', product && 'product', shot && told && told.state !== 'ok' && 'small')}>${shot ? html`<img src=${shot.url} alt="" />` : html`<${Icon} n=${product ? 'barcode' : 'fork-knife'} s=${54} /><p>${product ? L('صوّر الباركود أو جدول القيم الغذائية') : L('صوّر الصحن من فوق وخله كامل في الصورة')}</p>`}${busy && html`<div class="wait"><${Spin} s=${72} color="dark" /></div>`}</div>
    <${Verdict} v=${told} nav=${nav}>${told?.state === 'ok' && shot && (linked || ai) ? html`<p class="vfix"><${Icon} n="lightbulb" s=${17} /><span>${L('باقي خطوة: اضغط زر القراءة تحت')}</span></p>` : nothing && html`<div class="vacts"><button class="btn soft" onClick=${() => nav.page(SearchView, { meal })}><${Icon} n="magnifying-glass" s=${19} /><span>${L('سجّله بالبحث')}</span></button>
      ${product ? html`<button class="btn soft" onClick=${byHand}><${Icon} n="note-pencil" s=${19} /><span>${L('اكتب القيم')}</span></button>` : html`<button class="btn soft" onClick=${() => nav.page(QuickAdd, { meal })}><${Icon} n="lightning" s=${19} /><span>${L('سعرات فقط')}</span></button>`}</div>`}<//>
    ${err && (err.kind ? html`<${AINotice} e=${err} retry=${scan} fix=${() => nav.page(AISetup, { id: ai.id })} />` : html`<${Notice} text=${err} />`)}
    <div class="row pair pick3"><${PickFile} camera icon="camera" cls=${shot ? 'soft' : 'primary'} t=${shot ? L('صورة ثانية') : L('التقط صورة')} on=${take} /><${PickFile} icon="image" t=${L('من الصور')} on=${take} /><${PasteBtn} on=${pasted} /></div>
    ${(linked || ai) && html`<input class="pillinput" dir="auto" maxlength="300" placeholder=${product ? L('كم أكلت؟ مثل: نص علبة (اختياري)') : L('ملاحظة تساعد التقدير (اختياري)')} aria-label=${L('ملاحظة تساعد التقدير (اختياري)')} value=${note} onInput=${e => setNote(e.target.value)} />`}
    <p class="mute s">${ai ? L('تُرسل الصورة من جهازك إلى %@ لما تضغط. النتيجة تقديرية وتقدر تعدلها', titleOf(ai)) : linked ? L('تمر الصورة على سيرفرك إلى Claude، وترجع القيم والكميات ليومياتك. تنحذف من السيرفر أول ما يخلص أو بعد 24 ساعة كحد أقصى') : product ? L('إذا الباركود واضح في الصورة نبحث عنه فورًا. قراءة الملصق نفسه تحتاج مزود ذكاء اصطناعي') : L('تقدير الوجبة من الصورة يحتاج مزود ذكاء اصطناعي. بدونه سجّلها بالبحث أو بالصوت')}</p>
    ${!linked && !ai && html`<${Btn} cls="soft" icon="sparkle" onClick=${() => nav.sheet(AIView)}>${L('أضف مزود ذكاء اصطناعي')}<//>`}${(!told || told.state === 'ok') && html`<${GuideLink} nav=${nav} />`}</div><//>`;
}
