import { html, useState, useEffect, useRef, Icon, Plate, Round, Card, Heading, Rise, Btn, Notice, cx, still } from './ui.js';
import { L, tr, undotted, Fmt, Day } from './core.js';
import { Coach, Planner } from './logic.js';
import { AI, AIKeys, titleOf } from './ai.js';
import { AIView, AISetup, AINotice } from './aiview.js';
import { app, Nav, refresh } from './state.js';
import { TabTitle } from './today.js';
import { openRecipe, eatRecipe } from './recipes.js';
import { left } from './plan.js';
import { AdvancedView } from './more.js';

const CoachOrb = ({ s, busy }) => html`<span class=${cx('coachorb', busy && 'busy')} style=${{ width: s + 'px', height: s + 'px' }} aria-hidden="true"><i></i><u></u><${Icon} n="sparkle" s=${s * 0.34} /></span>`;
/** Only bold and lists; everything is text, never HTML. */
const rich = t => t.split('\n').map((l, i) => html`${i > 0 && html`<br />`}${l.replace(/^#+ /, '').replace(/^\s*[-*] /, '• ').split(/\*\*(.+?)\*\*/).map((x, k) => (k % 2 ? html`<b>${x}</b>` : x))}`);
const chat = { turns: [], busy: false, error: null };

export function CoachTab() {
  const key = AIKeys.active, [text, setText] = useState(''), end = useRef(), { turns, busy, error } = chat, s = app.summary(Day.key()), name = app.profile.name, l = left(), list = Planner.suggestions(app.catalog, l);
  useEffect(() => { if (turns.length) end.current?.scrollIntoView({ block: 'end', behavior: still() ? 'auto' : 'smooth' }); }, [turns.length, busy]);
  const headline = !s.entries.length ? L('يا %@، يومك لسه ما بدأ', name) : s.remaining < 0 ? L('يا %@، وصلت هدفك اليوم', name) : L('يا %@، باقي لك %@ %@', name, app.energy(s.remaining), app.energyUnit);
  const send = async q => {
    q = q.trim(); if (!q || chat.busy) return;
    Object.assign(chat, { turns: [...chat.turns, { user: true, text: q }], busy: true, error: null }); setText(''); refresh();
    try { const a = await AI.coach(key, Coach.context(app.journal), chat.turns); chat.turns = [...chat.turns, { user: false, text: a }]; } catch (e) { chat.turns = chat.turns.slice(0, -1); setText(q); chat.error = e.kind ? e : L('تعذر الاتصال. تأكد من الإنترنت وحاول مرة ثانية'); }
    chat.busy = false; refresh();
  };
  const tone = { good: ['var(--brand)', 'check'], warn: ['var(--carbs)', 'target'], info: ['var(--water)', 'info'] };
  return html`<${TabTitle} t=${L('المدرب')} sub=${L('يحلل يومياتك في جوالك')} /><div class=${cx('stack', key && 'talk')}>
    ${!turns.length && html`<${Rise} cls="coachhead"><${CoachOrb} s=${104} busy=${busy} /><h2>${headline}</h2><//>
      <${Rise} i=${1}><${Card} title=${L('وش آكل الحين؟')}><p class="mute s">${list.length ? L('باقي لك %@ %@ و%@ غ بروتين', app.energy(l.calories), app.energyUnit, Fmt.int(l.protein)) : L('وصلت هدفك اليوم. إذا جعت خذ شي خفيف')}</p>${list.map(c => html`<div class="food" key=${c.id}><button class="main" onClick=${() => openRecipe(c)}><${Plate} food=${c.food} s=${58} /><span class="grow"><b class="two">${tr(c.recipe.name)}</b><span class="mute s">${app.energy(c.per.calories)} ${app.energyUnit}${L('، ')}${L('بروتين %@ غ', Fmt.int(c.per.protein))}</span></span></button><button class="plus" aria-label=${L('سجّل %@', tr(c.recipe.name))} onClick=${() => eatRecipe(c)}><${Round} n="plus" /></button></div>`)}<//><//>
      <${Heading} t=${L('تحليل أسبوعك')} />${Coach.week(app.journal).map((x, i) => html`<${Rise} key=${x.title} i=${2 + i}><section class="card insight"><${Round} n=${tone[x.tone][1]} s=${42} bg=${`color-mix(in srgb,${tone[x.tone][0]} 15%,transparent)`} fg=${tone[x.tone][0]} /><div><b>${x.title}</b><p class="mute">${x.body}</p></div></section><//>`)}`}
    <div class="turns" aria-live="polite">${turns.map((t, i) => html`<p key=${i} class=${cx('bubble', t.user && 'me')} dir="auto">${rich(t.user ? t.text : undotted(t.text))}</p>`)}</div>
    ${busy && html`<${CoachOrb} s=${46} busy />`}${error && (error.kind ? html`<${AINotice} e=${error} retry=${() => send(text)} fix=${() => Nav.open(AISetup, { id: key.id })} />` : html`<${Notice} text=${error} />`)}
    ${key && !turns.length && html`<div class="chips ideas">${[L('كيف أزيد البروتين؟'), L('وش أتعشى الليلة؟'), L('ليش وزني ثابت؟'), L('سناك أقل من 150 سعرة')].map(q => html`<button class="chip" onClick=${() => send(q)}>${q}</button>`)}</div>`}
    ${turns.length > 0 && html`<button class="pill" onClick=${() => { chat.turns = []; chat.error = null; refresh(); }}>${L('محادثة جديدة')}</button>`}
    ${!key && html`<${Card} title=${L('تبي تسأله أي شي؟')}><p class="mute s">${L('التحليل والاقتراحات فوق تشتغل بدون إنترنت. للسؤال الحر أضف مفتاحك من ChatGPT أو Gemini أو Claude أو غيرهم، أو اربط Claude بيومياتك')}</p><div class="row pair"><${Btn} onClick=${() => Nav.open(AIView)}>${L('أضف مزودًا')}<//><${Btn} cls="soft" onClick=${() => Nav.open(AdvancedView)}>${L('ربط Claude')}<//></div><//>`}<span ref=${end}></span></div>
    ${key && html`<form class="askbar" onSubmit=${e => { e.preventDefault(); send(text); }}><textarea rows="1" dir="auto" placeholder=${L('اسأل %@', titleOf(key))} aria-label=${L('اسأل المدرب')} value=${text} onInput=${e => { setText(e.target.value); e.target.style.height = 'auto'; e.target.style.height = Math.min(e.target.scrollHeight, 120) + 'px'; }} onKeyDown=${e => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); send(text); } }}></textarea><button class="plus" disabled=${busy || !text.trim()} aria-label=${L('إرسال')}><${Round} n="arrow-up" bg=${busy || !text.trim() ? 'var(--line)' : 'var(--brand)'} fg=${busy || !text.trim() ? 'var(--mute)' : 'var(--on)'} /></button></form>`}`;
}
