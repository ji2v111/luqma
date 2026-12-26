// The coach: a chat that answers from the app itself first, and asks the user's AI service only when it must.
import { html, useState, useEffect, useRef, Icon, Plate, Round, Card, Heading, Rise, Btn, Notice, cx, still, buzz, forward } from './ui.js';
import { L, tr, undotted, Fmt, Day, portion, amount, amountText, title, scale } from './core.js';
import { Coach, Planner, PlanRules } from './logic.js';
import { AI, AIKeys, titleOf } from './ai.js';
import { AIView, AISetup, AINotice } from './aiview.js';
import { app, Nav, Prefs, refresh } from './state.js';
import { TabTitle } from './today.js';
import { openRecipe, eatRecipe } from './recipes.js';
import { FoodDetail } from './food.js';
import { left } from './plan.js';
import { planOptions } from './planbuild.js';
import { Ask, askEnv, userRecipe, LIMITS_ASK } from './ask.js';
import { RecipeReview, LogReview } from './review.js';
import { AdvancedView } from './more.js';

export const CoachOrb = ({ s, busy }) => html`<span class=${cx('coachorb', busy && 'busy')} style=${{ width: s + 'px', height: s + 'px' }} aria-hidden="true"><i></i><u></u><${Icon} n="sparkle" s=${s * 0.34} /></span>`;
/** Only bold and lists; everything is text, never HTML. */
const rich = t => t.split('\n').map((l, i) => html`${i > 0 && html`<br />`}${l.replace(/^#+ /, '').replace(/^\s*[-*] /, '• ').split(/\*\*(.+?)\*\*/).map((x, k) => (k % 2 ? html`<b>${x}</b>` : x))}`);
const chat = { turns: null, busy: false, error: null, fill: null };
const turns = () => (chat.turns ??= Prefs.get('chat', []));
const keep = list => { chat.turns = list.slice(-40); Prefs.set('chat', chat.turns.length ? chat.turns : null); };

/** What the coach may look at: the app's foods and recipes, the user's day, and what they do not eat. */
export function coachEnv() {
  const o = planOptions(), names = [...new Set(app.catalog.flatMap(c => c.recipe.ingredients.map(p => p.food.name)))], no = PlanRules.banned(o.out, names);
  return askEnv({ foods: app.foods, journal: app.journal, left: left(), out: o.out, outNames: o.out.map(x => PlanRules.foods.find(f => f.id === x)?.name ?? x), kitchens: o.kitchens, mine: app.store.all('food').map(f => f.food),
    catalog: [...app.myRecipes, ...app.catalog, ...app.shared].filter(c => !no.size || !c.recipe.ingredients.some(p => no.has(p.food.name))) });
}
/** Opens the chat from anywhere, with a question to send or to finish typing. */
export function askCoach(q, { type = false } = {}) {
  if (app.layers.length) Nav.close(app.layers[0]);
  app.tab = 'coach'; Prefs.set('tab', 'coach');
  if (type) chat.fill = q; else send(q);
  refresh();
}
/** A saved recipe of the coach changes only by asking for it: the new one takes its place when it is added. */
export function tweakRecipe(c) {
  keep([...turns(), { user: false, text: L('وش تبغى أغير في %@؟', c.recipe.name), made: [{ id: c.id, recipe: c.recipe }] }]);
  askCoach(L('خلها '), { type: true });
}
const recent = () => { const out = []; let u = null; for (const t of turns()) { if (t.user) u = t; else if (u && !t.off && t.text) { out.push({ user: true, text: u.text }, { user: false, text: t.text }); u = null; } } return out.slice(-LIMITS_ASK.turns); };

export async function send(q, how = {}) {
  q = q.trim().slice(0, LIMITS_ASK.text); if (!q || chat.busy) return;
  const key = AIKeys.active, env = coachEnv(), before = turns().filter(t => !t.user).at(-1), past = recent();
  if (!how.again) keep([...turns(), { user: true, text: q }]);
  Object.assign(chat, { busy: true, error: null }); refresh();
  const say = t => { keep([...turns(), { user: false, q, ...t }]); chat.busy = false; refresh(); };
  const cards = (l, n = 4) => l.slice(0, n).map(c => c.id);
  try {
    const p = how.do ? how : await Ask.plan(q, env, before && !before.off ? { recipes: before.made ? before.made.map(m => userRecipe(m.recipe)) : (before.recipes ?? []).map(id => env.catalog.find(c => c.id === id)).filter(Boolean) } : null);
    const asks = p.do === 'ask' || p.do === 'write';
    if (!asks || !key) await new Promise(r => setTimeout(r, still() ? 0 : 420));
    if (p.do === 'say') return say({ text: p.text });
    if (p.do === 'off') return say({ off: true, sure: p.sure, text: p.sure ? L('هذا خارج شغلي، أنا مدرب أكل وصحة. ما أرسلت سؤالك لأحد، فما انحسب عليك شي') : L('ما فهمت علاقته بالأكل، فما أرسلته عشان ما ينحسب عليك') });
    if (p.do === 'left') return say({ text: env.left.calories > 0 ? L('باقي لك اليوم %@ %@ و%@ غ بروتين', app.energy(env.left.calories), app.energyUnit, Fmt.int(env.left.protein)) : L('وصلت هدفك اليوم. إذا جعت خذ شي خفيف'), recipes: cards(Planner.suggestions(env.catalog, env.left)) });
    if (p.do === 'food') return say({ text: p.foods.map(f => { const a = scale(f.nutrients, f.servings[0].multiplier); return L('%@: %@ %@ في %@', title(f), app.energy(a.calories), app.energyUnit, amountText(portion(f))); }).join('\n'), foods: p.foods, more: true });
    if (p.do === 'recipes') return say({ text: L('عندنا أصلًا وصفات بهذا الاسم. إذا مو اللي تبيها أكتب لك وحدة جديدة'), recipes: cards(p.recipes), write: true });
    if (p.do === 'log') return say({ text: L('راجع الكميات وأسجلها لك'), act: { kind: 'log', items: p.items } });
    if (p.do === 'water') return say({ text: L('أسجل %@ مل ماء؟', Fmt.int(p.ml)), act: { kind: 'water', ml: p.ml } });
    if (p.do === 'weight') return say({ text: L('أسجل وزنك اليوم %@؟', app.weight(p.kg)), act: { kind: 'weight', kg: p.kg } });
    if (p.do === 'plan') return say({ text: L('اختر وجباتك ومطابخك وأوزعها على أيامك حسب هدفك'), act: { kind: 'plan' } });
    if (p.do === 'write') {
      if (!key) return say({ text: L('هذي الوصفة ما هي عندنا. أضف مزودًا ويكتبها لك كاملة بالمقادير والأوقات، وتراجعها قبل ما تنضاف'), recipes: cards(Ask.recipes(q, env)), need: true });
      const r = await AI.recipe(key, q, env, p.from);
      return say({ text: r.text || L('هذي وصفتك، راجعها قبل ما تضيفها'), ai: titleOf(key), tokens: r.tokens, made: r.made.map(({ recipe }) => ({ id: recipe.id, recipe: { ...recipe, ...(p.from && r.made.length === 1 && app.store.get('recipe', p.from.id) && { was: p.from.id }) } })) });
    }
    const found = Ask.facts(q, env);
    if (!key) return say(found.notes.length || found.recipes.length || found.foods.length
      ? { text: found.notes[0] ? tr(found.notes[0].text) : found.recipes.length ? L('هذي أقرب شي عندنا لطلبك') : L('هذي قيمه من بيانات التطبيق'), notes: found.notes.slice(0, 1).map(n => n.id), recipes: cards(found.recipes, found.notes.length ? 2 : 4), foods: found.recipes.length ? [] : found.foods.slice(0, 2), need: true }
      : { text: L('ما عندي جواب جاهز لهذا السؤال. أضف مزودًا وأجاوبك من يومياتك'), need: true });
    const r = await AI.coach(key, found.text, [...past, { user: true, text: q }]), c = Ask.cite(r.text, found);
    say({ text: c.text, ai: titleOf(key), tokens: r.tokens, notes: c.notes.map(n => n.id), recipes: cards(c.recipes), foods: c.foods });
  } catch (e) {
    keep(turns().slice(0, -1)); chat.fill = q; chat.error = e.kind ? e : L('تعذر الاتصال. تأكد من الإنترنت وحاول مرة ثانية'); chat.retry = { q, how };
    if (!e.kind) console.warn(e);
    chat.busy = false; refresh();
  }
}

const RecipeLine = ({ c }) => html`<div class="food"><button class="main" onClick=${() => openRecipe(c)}><${Plate} food=${c.food} s=${58} /><span class="grow"><b class="two">${tr(c.recipe.name)}</b><span class="mute s">${[`${app.energy(c.per.calories)} ${app.energyUnit}`, L('بروتين %@ غ', Fmt.int(c.per.protein)), c.minutes > 0 && L('%@ د', c.minutes)].filter(Boolean).join(L('، '))}</span></span></button><button class="plus" aria-label=${L('سجّل %@', tr(c.recipe.name))} onClick=${() => eatRecipe(c)}><${Round} n="plus" /></button></div>`;
const FoodLine = ({ f }) => { const p = portion(f), n = amount(p); return html`<div class="food"><button class="main" onClick=${() => Nav.open(FoodDetail, { start: p })}><${Plate} food=${f} s=${58} /><span class="grow"><b class="two">${title(f)}</b><span class="mute s">${[amountText(p), `${app.energy(n.calories)} ${app.energyUnit}`, L('بروتين %@ غ', Fmt.num(n.protein ?? 0, 1))].join(L('، '))}</span></span></button><button class="plus" aria-label=${L('سجّل %@', title(f))} onClick=${() => Nav.open(FoodDetail, { start: p })}><${Round} n="plus" /></button></div>`; };

/** A recipe the AI wrote. It is only a proposal until the user has read it to the end. */
function Made({ m, env }) {
  const c = userRecipe(m.recipe), mine = app.store.get('recipe', c.id), open = () => { buzz(); if (mine) openRecipe(userRecipe(mine)); else Nav.open(RecipeReview, { item: c, env, tweak: () => { chat.fill = L('خلها '); refresh(); } }, 'page'); };
  return html`<button class=${cx('made', mine && 'in')} onClick=${open}><span class="madetop"><${Plate} food=${c.food} s=${104} /><span class="grow"><small>${mine ? L('في وصفاتك') : L('وصفة جديدة')}</small><b class="two">${c.recipe.name}</b><span class="two">${c.about}</span></span></span>
    <span class="madefacts">${[['flame', `${app.energy(c.per.calories)} ${app.energyUnit}`], ['clock', L('%@ دقيقة', c.minutes)], ['shopping-cart', L('%@ مكونات', c.recipe.ingredients.length)], ['list-numbers', L('%@ خطوات', c.recipe.steps.length)]].map(([i, t]) => html`<em><${Icon} n=${i} s=${15} />${t}</em>`)}</span>
    <span class="madego"><${Icon} n=${mine ? 'seal-check' : 'book-open'} s=${19} />${mine ? L('افتح الوصفة') : L('راجع الوصفة')}<${Icon} n=${forward()} s=${16} /></span></button>`;
}
function Action({ t }) {
  const a = t.act, done = text => { a.done = text; keep(turns()); refresh(); };
  if (a.done) return html`<div class="actdone"><${Icon} n="check" s=${17} />${a.done}</div>`;
  if (a.kind === 'log') return html`<section class="card actcard">${a.items.map(p => html`<div class="row" key=${p.id}><${Plate} food=${p.food} s=${44} /><span class="grow"><b>${title(p.food)}</b><small class="mute">${amountText(p)}</small></span><b>${app.energy(amount(p).calories)}</b></div>`)}
    <${Btn} icon="note-pencil" onClick=${() => Nav.open(LogReview, { items: a.items, done: name => done(L('انضاف إلى %@', name)) })}>${L('راجع وسجّل')}<//></section>`;
  const go = a.kind === 'water' ? () => app.change(null, j => j.updateLog(Day.key(), { waterMl: app.summary(Day.key()).log.waterMl + a.ml })) && done(L('انضاف %@ مل ماء', Fmt.int(a.ml))) : a.kind === 'weight' ? () => app.change(null, j => j.logMeasure('weight', a.kg, Day.key())) && done(L('انحفظ وزنك %@', app.weight(a.kg))) : () => { app.tab = 'plan'; app.planTab = 1; Prefs.set('tab', 'plan'); refresh(); };
  return html`<${Btn} cls="soft" icon=${a.kind === 'water' ? 'drop' : a.kind === 'weight' ? 'scales' : 'calendar-blank'} onClick=${go}>${a.kind === 'plan' ? L('افتح الخطة') : L('سجّل')}<//>`;
}
/** Where an answer came from, and what it cost. */
function From({ t }) {
  const notes = (t.notes ?? []).map(id => Ask.notes.find(n => n.id === id)).filter(Boolean), src = [...new Set(notes.map(n => tr(n.source)))];
  if (t.off) return null;
  return html`<p class="from">${t.ai ? html`<${Icon} n="sparkle" s=${13} />${[t.ai, t.tokens && L('%@ توكن', Fmt.big(t.tokens))].filter(Boolean).join(L('، '))}` : html`<${Icon} n="lightning" s=${13} />${L('من جوالك، بدون توكن')}`}${src.length > 0 && html`<span>${L('المرجع: %@', src.join(L('، ')))}</span>`}</p>`;
}
function Answer({ t, last, env }) {
  const key = AIKeys.active, all = [...app.myRecipes, ...app.catalog, ...app.shared], recipes = (t.recipes ?? []).map(id => all.find(c => c.id === id)).filter(Boolean);
  return html`<div class="answer"><p class=${cx('bubble', t.off && 'offtopic')} dir="auto">${t.off && html`<${Icon} n="info" s=${18} />`}<span>${rich(undotted(t.text))}</span></p>
    ${t.made?.map(m => html`<${Made} key=${m.id} m=${m} env=${env} />`)}${t.act && html`<${Action} t=${t} />`}
    ${recipes.length > 0 && html`<section class="card foundlist">${recipes.map(c => html`<${RecipeLine} key=${c.id} c=${c} />`)}</section>`}
    ${t.foods?.length > 0 && html`<section class="card foundlist">${t.foods.map(f => html`<${FoodLine} key=${f.id} f=${f} />`)}</section>`}
    <${From} t=${t} />
    ${last && !chat.busy && html`<div class="wrapchips after">${t.off && !t.sure && key && html`<button class="chip" onClick=${() => { keep(turns().slice(0, -1)); send(t.q, { do: 'ask', again: true }); }}>${L('سؤالي عن الأكل، أرسله')}</button>`}
      ${t.write && html`<button class="chip" onClick=${() => { keep(turns().slice(0, -1)); send(t.q, { do: 'write', again: true }); }}><${Icon} n="sparkle" s=${15} />${L('اكتب لي وحدة جديدة')}</button>`}
      ${t.more && key && html`<button class="chip" onClick=${() => { keep(turns().slice(0, -1)); send(t.q, { do: 'ask', again: true }); }}>${L('اسأل %@ بتفصيل أكثر', titleOf(key))}</button>`}
      ${t.made?.length > 0 && !t.made.some(m => app.store.get('recipe', m.id)) && [L('خلها أخف'), L('خلها أسرع'), L('غير البروتين')].map(q => html`<button class="chip" onClick=${() => send(q)}>${q}</button>`)}
      ${t.need && !key && html`<button class="chip" onClick=${() => Nav.open(AIView)}><${Icon} n="sparkle" s=${15} />${L('أضف مزودًا')}</button>`}</div>`}</div>`;
}
/** The questions people start with, each with the kind of answer it brings. */
const starters = () => [['fork-knife', L('وش آكل الحين؟'), L('من الباقي في يومك')], ['chef-hat', L('اكتب لي وصفة عشاء بـ500 سعرة'), L('بالمقادير والأوقات')], ['flame', L('كم سعرة في الكبسة؟'), L('جواب فوري بدون نت')], ['microphone', L('اكلت بيضتين وخبز'), L('تراجعها وتنضاف')]];

/** On Today: what the coach can do, one tap away. */
export function CoachCard() {
  const s = app.summary(Day.key()), q = !s.entries.length ? [L('وش أفطر اليوم؟'), L('اكتب لي وصفة فطور صحي')] : s.remaining > 0 ? [L('وش آكل الحين؟'), L('كيف أزيد البروتين؟')] : [L('وش يشبعني بسعرات قليلة؟'), L('ليش وزني ثابت؟')];
  return html`<section class="coachcard"><button class="cchead" onClick=${() => { app.tab = 'coach'; Prefs.set('tab', 'coach'); buzz(); refresh(); }}><${CoachOrb} s=${58} /><span class="grow"><b>${L('اسأل المدرب')}</b><small>${L('يعرف يومك، ويجاوبك أو يكتب لك وصفة')}</small></span><${Icon} n=${forward()} s=${18} /></button>
    <div class="ccq">${[...q, L('كم سعرة في الكبسة؟')].map(x => html`<button key=${x} onClick=${() => { buzz(); askCoach(x); }}>${x}</button>`)}</div></section>`;
}

export function CoachTab() {
  const key = AIKeys.active, [text, setText] = useState(''), end = useRef(), box = useRef(), list = turns(), { busy, error } = chat, s = app.summary(Day.key()), name = app.profile.name, l = left(), env = useRef(), eat = Planner.suggestions(app.suited, l);
  env.current = list.length ? coachEnv() : null;
  useEffect(() => { if (list.length && app.tab === 'coach') end.current?.scrollIntoView({ block: 'end', behavior: still() ? 'auto' : 'smooth' }); }, [list.length, busy, app.tab]);
  useEffect(() => { if (chat.fill != null) { setText(chat.fill); chat.fill = null; setTimeout(() => { const b = box.current; if (b && app.tab === 'coach') { b.focus(); b.setSelectionRange(b.value.length, b.value.length); } }, 60); } });
  const headline = !s.entries.length ? L('يا %@، يومك لسه ما بدأ', name) : s.remaining < 0 ? L('يا %@، وصلت هدفك اليوم', name) : L('يا %@، باقي لك %@ %@', name, app.energy(s.remaining), app.energyUnit);
  const go = q => { setText(''); if (box.current) box.current.style.height = 'auto'; send(q); }, tone = { good: ['var(--brand)', 'check'], warn: ['var(--carbs)', 'target'], info: ['var(--water)', 'info'] };
  return html`<${TabTitle} t=${L('المدرب')} sub=${key ? L('يجاوبك من يومياتك ووصفات لقمة') : L('يجاوبك من جوالك، ومع AI إذا أضفته')} /><div class="stack talk">
    ${!list.length && html`<${Rise} cls="coachhead"><${CoachOrb} s=${104} busy=${busy} /><h2>${headline}</h2><//>
      <${Rise} i=${1}><div class="starters">${starters().map(([i, q, sub]) => html`<button key=${q} onClick=${() => go(q)}><${Round} n=${i} s=${40} /><b>${q}</b><small>${sub}</small></button>`)}</div><//>
      ${!key && html`<${Rise} i=${2}><${Card} title=${L('خله يكتب لك وصفات ويجاوب على أي سؤال')}><p class="mute s">${L('الأسئلة السريعة تشتغل من جوالك بدون نت. ومع مفتاحك من Gemini أو ChatGPT أو Claude أو غيرهم يكتب وصفات كاملة، وما نرسل له إلا اللي يخص سؤالك')}</p><div class="row pair"><${Btn} onClick=${() => Nav.open(AIView)}>${L('أضف مزودًا')}<//><${Btn} cls="soft" onClick=${() => Nav.open(AdvancedView)}>${L('ربط Claude')}<//></div><//><//>`}
      <${Rise} i=${2}><${Card} title=${L('وش آكل الحين؟')}><p class="mute s">${eat.length ? L('باقي لك %@ %@ و%@ غ بروتين', app.energy(l.calories), app.energyUnit, Fmt.int(l.protein)) : L('وصلت هدفك اليوم. إذا جعت خذ شي خفيف')}</p>${eat.map(c => html`<${RecipeLine} key=${c.id} c=${c} />`)}<//><//>
      <${Heading} t=${L('تحليل أسبوعك')} />${Coach.week(app.journal).map((x, i) => html`<${Rise} key=${x.title} i=${2 + i}><section class="card insight"><${Round} n=${tone[x.tone][1]} s=${42} bg=${`color-mix(in srgb,${tone[x.tone][0]} 15%,transparent)`} fg=${tone[x.tone][0]} /><div><b>${x.title}</b><p class="mute">${x.body}</p></div></section><//>`)}`}
    <div class="turns" aria-live="polite">${list.map((t, i) => (t.user ? html`<p key=${i} class="bubble me" dir="auto">${t.text}</p>` : html`<${Answer} key=${i} t=${t} last=${i === list.length - 1} env=${env.current} />`))}</div>
    ${busy && html`<div class="thinking"><${CoachOrb} s=${46} busy /><span class="mute s">${key ? L('أبحث في وصفاتك ويومياتك') : L('لحظة')}</span></div>`}${error && (error.kind ? html`<${AINotice} e=${error} retry=${() => { const r = chat.retry; setText(''); send(r.q, r.how.do ? { ...r.how, again: false } : {}); }} fix=${() => Nav.open(AISetup, { id: key?.id })} />` : html`<${Notice} text=${error} />`)}
    ${list.length > 0 && !busy && html`<button class="pill" onClick=${() => { keep([]); chat.error = null; refresh(); }}>${L('محادثة جديدة')}</button>`}<span class="talkend" ref=${end}></span></div>
    <form class="askbar" onSubmit=${e => { e.preventDefault(); go(text); }}><textarea ref=${box} rows="1" dir="auto" maxlength=${LIMITS_ASK.text} placeholder=${L('اسأل، أو اطلب وصفة')} aria-label=${L('اسأل المدرب')} value=${text} onInput=${e => { setText(e.target.value); e.target.style.height = 'auto'; e.target.style.height = Math.min(e.target.scrollHeight, 120) + 'px'; }} onKeyDown=${e => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); go(text); } }}></textarea><button class="plus" disabled=${busy || !text.trim()} aria-label=${L('إرسال')}><${Round} n="arrow-up" bg=${busy || !text.trim() ? 'var(--line)' : 'var(--brand)'} fg=${busy || !text.trim() ? 'var(--mute)' : 'var(--on)'} /></button></form>`;
}
