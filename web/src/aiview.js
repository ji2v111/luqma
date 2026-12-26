import { html, useState, useEffect, Icon, Round, Btn, Form, Section, Line, Go, Act, Field, Page, Spin, Rise, ask, cx } from './ui.js';
import { L } from './core.js';
import { PROVIDERS } from './data.js';
import { app, refresh } from './state.js';
import { AI, AIKeys, AIError, provider, titleOf } from './ai.js';

const TINT = ['#D97757', '#10A37F', '#4B7BEC', '#6C5CE7', '#1F2430', '#4D6BFE', '#F7801F', '#E0492F', '#6A4DF0', '#16191F', '#2F6BFF', '#20808D', '#39594D', '#0F6FFF', '#7B2FF7', '#F15A29', '#6FA50A', '#C98A00', '#2B5CE6', '#0C5B45'];
export const Badge = ({ id, s = 44 }) => { const i = PROVIDERS.findIndex(p => p.id === id); return html`<span class="aibadge" style=${{ width: s + 'px', height: s + 'px', fontSize: s * 0.44 + 'px', background: TINT[i] ?? 'var(--brand)' }} aria-hidden="true">${provider(id)?.name[0] ?? html`<${Icon} n="link" s=${s * 0.44} />`}</span>`; };

/** The error, what to do about it, and a countdown when the service says how long to wait. */
export function AINotice({ e, retry, fix }) {
  const [, tick] = useState(0), [open, setOpen] = useState(false), left = e.until ? Math.max(0, Math.ceil((e.until - Date.now()) / 1000)) : 0;
  useEffect(() => { if (!left) return; const t = setTimeout(() => tick(n => n + 1), 1000); return () => clearTimeout(t); });
  const time = left >= 3600 ? L('%@ ساعة', Math.ceil(left / 3600)) : left >= 60 ? `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}` : L('%@ ثانية', left);
  const icon = { limit: 'timer', daily: 'timer', offline: 'cloud-slash', blocked: 'cloud-slash', time: 'clock', vision: 'image' }[e.kind] ?? 'info';
  return html`<div class="ainotice rise" role="alert"><${Round} n=${icon} s=${42} bg="color-mix(in srgb,var(--over) 14%,transparent)" fg="var(--over)" /><div class="grow"><b>${e.title}</b><p>${e.text}</p>
    ${e.detail && html`<button class="link" aria-expanded=${open} onClick=${() => setOpen(!open)}>${L('رسالة المزود')}</button>${open && html`<p class="raw" dir="auto">${e.detail}</p>`}`}
    <div class="row">${retry && e.canRetry && html`<button class="pill" disabled=${left > 0} onClick=${retry}>${left > 0 ? L('حاول بعد %@', time) : L('حاول مرة ثانية')}</button>`}${fix && !['offline', 'limit', 'busy', 'cut'].includes(e.kind) && html`<button class="pill" onClick=${fix}>${L('إعدادات المزود')}</button>`}</div></div></div>`;
}

export function AIView({ nav }) {
  const mine = AIKeys.list, on = AIKeys.active, rest = PROVIDERS.filter(p => !mine.some(a => a.id === p.id));
  return html`<${Page} t=${L('الذكاء الاصطناعي')} nav=${nav}><${Form}>
    ${mine.length > 0 && html`<${Section} t=${L('مزودوك')} foot=${L('المختار هو اللي يجاوبك في المدرب ويقرأ صورك.')}>${mine.map(a => html`<div class="line airow" key=${a.id}><button class="main" role="radio" aria-checked=${a.id === on.id} onClick=${() => { AIKeys.use(a.id); refresh(); }}><${Badge} id=${a.id} /><span class="grow"><b>${titleOf(a)}</b><small dir="ltr">${a.model}</small></span><i class=${cx('radio', a.id === on.id && 'on')}><${Icon} n="check" s=${14} /></i></button><button class="ic" aria-label=${L('إعدادات %@', titleOf(a))} onClick=${() => nav.page(AISetup, { id: a.id })}><${Icon} n="gear" s=${20} /></button></div>`)}<//>`}
    <section class="sec"><header><h3>${mine.length ? L('أضف مزودًا ثانيًا') : L('اختر المزود اللي عندك')}</h3></header><div class="aigrid">${rest.map((p, i) => html`<button class="aitile rise" key=${p.id} style=${{ animationDelay: Math.min(i, 12) * 25 + 'ms' }} onClick=${() => nav.page(AISetup, { id: p.id })}><${Badge} id=${p.id} s=${46} /><b class="one">${p.name || L('مزود آخر')}</b></button>`)}</div>
      <p class="foot">${L('المفتاح ينحفظ في جهازك فقط، والطلب يروح منه للمزود مباشرة لما تطلب أنت. الاستخدام على حسابك عند المزود.')}</p></section><//><//>`;
}

/** Key first; the app checks it, reads the models it may use and picks a good one. */
export function AISetup({ nav, id }) {
  const old = AIKeys.list.find(a => a.id === id), p = provider(id), other = id === 'custom';
  const [a, set] = useState(old ?? { id, key: '', model: '', ...(other && { name: '', base: '' }) }), [models, setModels] = useState(null), [busy, setB] = useState(false), [err, setE] = useState(null), [find, setFind] = useState('');
  const put = k => v => { set(x => ({ ...x, [k]: v })); if (k !== 'model') { setModels(null); setE(null); } };
  const clean = { ...a, key: a.key.trim().replace(/^bearer\s+/i, ''), model: a.model.trim(), ...(other && { name: a.name.trim(), base: a.base.trim() }) };
  const check = async () => {
    setB(true); setE(null);
    try { const r = await AI.models(clean); setModels(r.list); if (!a.model || !r.list.includes(a.model)) set(x => ({ ...x, model: r.best ?? x.model })); }
    catch (e) {
      // Some services have no list of models: the user types the name instead.
      if (e instanceof AIError && (e.kind === 'model' || (other && e.kind === 'other'))) setModels([]); else setE(e);
    }
    setB(false);
  };
  useEffect(() => { if (old) check(); }, []);
  const save = async () => {
    setB(true); setE(null);
    try { await AI.test(clean); AIKeys.save(clean); app.show(L('%@ جاهز', titleOf(clean) || L('المزود'))); nav.close(); } catch (e) { setE(e); }
    setB(false);
  };
  const remove = async () => { if (await ask({ title: L('نحذف مفتاح %@ من جهازك؟', titleOf(a)), ok: L('حذف المفتاح'), bad: true })) { AIKeys.remove(id); nav.close(); refresh(); } };
  const shown = (models ?? []).filter(m => m.toLowerCase().includes(find.trim().toLowerCase())), ready = clean.key || other;
  return html`<${Page} t=${p.name || L('مزود آخر')} nav=${nav} foot=${models && html`<${Btn} disabled=${busy || !clean.model} onClick=${save}>${busy ? html`<${Spin} />` : L('جرّبه واحفظ')}<//>`}><${Form}>
    <${Rise} cls="aihead"><${Badge} id=${id} s=${84} /><p class="mute">${other ? L('أي خدمة تتكلم بصيغة OpenAI: سيرفرك الخاص أو مزود ما هو بالقائمة.') : L('انسخ مفتاحك من حسابك في %@ والصقه هنا.', p.name)}</p><//>
    <${Section}>${other && html`<${Field} v=${a.name} on=${put('name')} placeholder=${L('اسم المزود')} aria-label=${L('اسم المزود')} /><${Field} ltr v=${a.base} on=${put('base')} type="url" autocomplete="off" placeholder="https://…/v1" aria-label=${L('عنوان API')} />`}
      <${Field} ltr v=${a.key} on=${put('key')} type="password" autocomplete="off" placeholder=${L('المفتاح')} aria-label=${L('المفتاح')} />
      ${p.keys && html`<${Act} icon="link" href=${p.keys}>${L('افتح صفحة المفاتيح')}<//>`}
      ${!models && html`<${Act} icon="check" disabled=${busy || !ready || (other && !clean.base)} on=${check}>${busy ? html`<${Spin} />` : L('تحقق من المفتاح')}<//>`}<//>
    ${err && html`<${AINotice} e=${err} retry=${models ? save : check} />`}
    ${models && html`<${Section} t=${L('النموذج')} end=${models.length ? L('%@ متاح', models.length) : null} foot=${L('لقراءة الصور اختر نموذجًا يدعمها.')}>
      ${models.length > 8 && html`<${Field} ltr v=${find} on=${setFind} placeholder=${L('ابحث باسم النموذج')} aria-label=${L('ابحث باسم النموذج')} />`}
      ${models.length === 0 ? html`<${Field} ltr v=${a.model} on=${put('model')} autocomplete="off" placeholder=${L('اسم النموذج')} aria-label=${L('اسم النموذج')} />`
        : [...new Set([a.model, ...shown])].filter(Boolean).slice(0, 30).map(m => html`<button class="line model" key=${m} role="radio" aria-checked=${m === a.model} onClick=${() => put('model')(m)}><span class="grow one" dir="ltr">${m}</span><i class=${cx('radio', m === a.model && 'on')}><${Icon} n="check" s=${14} /></i></button>`)}
      ${shown.length > 30 && html`<p class="line mute s">${L('اكتب جزء من الاسم لتشوف الباقي.')}</p>`}<//>`}
    ${old && html`<${Section}><${Act} bad icon="trash" on=${remove}>${L('حذف المفتاح')}<//><//>`}<//><//>`;
}
