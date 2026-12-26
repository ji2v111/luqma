import { html, Look, useState, useEffect, useRef, useShown, Icon, Plate, Round, Sky, Orb, Num, Bar, Waves, Card, Heading, Rows, Rise, Btn, Notice, Swipe, FoodRow, Form, Section, Line, Act, Go, Field, Ring, Page, Chips, NumberField, RulerField, When, menu, ask, tell, cx, when, dayTitle, clock, hm, localStamp, buzz, forward, fit, still, portionDetail } from './ui.js';
import { L, tr, Lang, Fmt, Day, NUTRIENTS, LIMITS, netCarbs, entryNutrients, entryTitle, amountText, fromRef, macros4, newID } from './core.js';
import { foodKind, stepsIn } from './logic.js';
import { app, Nav, Cloud, Prefs, refresh } from './state.js';
import { SearchView, FoodDetail, intoMeal } from './food.js';
import { FastingCard, GLP1Card, WaterView, ExerciseView } from './habits.js';
import { MeasureEntry, NutritionView } from './progress.js';
import { MoreView, AdvancedView } from './more.js';

export const short = k => (k === 'carbs' ? L('كارب') : k === 'protein' ? L('بروتين') : k === 'fat' ? L('دهون') : tr(NUTRIENTS[k][0]));
export const unitOf = k => tr(NUTRIENTS[k][1]);

/** Shows whether there is internet. Tapping opens the sync details. */
export const CloudButton = () => html`<button class=${cx('ic glass cloud', !Cloud.online && 'off', Cloud.syncing && 'busy')} onClick=${() => Nav.open(SyncSheet, {}, 'small')}
  aria-label=${(Cloud.online ? L('متصل بالإنترنت') : L('ما فيه إنترنت')) + (Cloud.pending ? L('، ') + L('%@ بانتظار المزامنة', Cloud.pending) : '')}><${Icon} n=${Cloud.online ? 'cloud-check' : 'cloud-slash'} s=${23} />${Cloud.pending > 0 && html`<span class="badge">${Math.min(Cloud.pending, 99)}</span>`}</button>`;

export function TabTitle({ t, sub }) { return html`<header class="tabtitle"><div><h1>${t}</h1><p>${sub}</p></div><div class="row"><${CloudButton} /><${Look} /></div></header>`; }

export function Today() {
  const s = app.summary(), over = s.remaining < 0, j = app.journal, h = new Date().getHours();
  const greet = app.day !== Day.key() ? dayTitle(app.day) : h >= 4 && h < 12 ? L('صباح الخير') : h >= 12 && h < 17 ? L('نهارك سعيد') : L('مساء الخير');
  const mins = s.exercises.reduce((t, e) => t + e.minutes, 0), ex = s.exercises.at(-1), w = j.weight(app.day);
  const fig = (t, v) => html`<div><b dir="ltr">${v}</b><span>${t}</span></div>`;
  return html`<div class="homebar"><button class="ic glass" aria-label=${L('المزيد')} onClick=${() => Nav.open(MoreView)}><${Icon} n="user" s=${22} /></button><${CloudButton} />
      <span class="streak glass" role="img" aria-label=${L('سلسلة التسجيل %@ يوم', j.streak())}><${Icon} n="flame" s=${19} /><b><${Num} v=${j.streak()} /></b></span><span class="grow"></span><${Look} /></div>
    <header class="hello"><h1 class="grow">${greet}</h1><p>${when(app.day, { weekday: 'long', day: 'numeric', month: 'long' })}</p></header>
    <${WeekStrip} />
    <button class="hero" onClick=${() => Nav.open(NutritionView, {}, 'page')}><${Orb} eaten=${s.food.calories} goal=${s.goal.target.calories} value=${Math.abs(s.remaining)} format=${app.energy} caption=${over ? L('%@ زيادة', app.energyUnit) : L('%@ باقية', app.energyUnit)} />
      <div class="figures">${fig(L('الهدف'), app.energy(s.goal.base.calories))}${fig(L('الأكل'), app.energy(s.food.calories))}${fig(L('التمرين'), (app.settings.addExerciseCalories ? '\u200e+' : '') + app.energy(s.exerciseCalories))}</div></button>
    <div class="stack">
      ${j.needsRecalculation() && html`<${Card} title=${L('تغيّر وزنك')}><p class="mute">${L('تغير وزنك 4.5 كغ أو أكثر من آخر حساب. تبي نحدّث هدف السعرات؟')}</p><button class="pill" onClick=${() => app.change(L('تحدّث هدفك'), x => x.recalculate())}>${L('حدّث الهدف')}</button><//>`}
      <${PhotoJobs} />
      <${Rise} i=${1}><${NutrientPager} s=${s} /><//>
      <${Heading} t=${L('وجباتك')} link=${[L('اليوميات'), () => Nav.open(Diary, {}, 'page')]} />
      <${Rise} i=${2}><div class="card meals">${app.settings.mealNames.map((_, i) => {
        const e = s.meal(i), name = app.mealName(i), top = e.filter(x => x.portion).sort((a, b) => entryNutrients(b).calories - entryNutrients(a).calories)[0];
        return html`<div class="meal" key=${i}><button class="main" onClick=${() => Nav.open(Diary, { focus: i }, 'page')}><${Plate} food=${top?.portion.food} s=${62} /><span class="grow"><span class="row"><b>${name}</b>${e.length > 0 && html`<span class="mute"><${Num} v=${s.mealTotal(i).calories} f=${app.energy} /></span>`}</span>
          <span class="one mute s">${e.length ? e.map(entryTitle).join(L('، ')) : app.day === Day.key() && i === app.mealNow && s.remaining > 0 ? L('باقي لك %@ %@', app.energy(s.remaining), app.energyUnit) : L('ما سجلت شي')}</span></span></button>
          <button class="plus" aria-label=${L('سجّل %@', name)} onClick=${() => Nav.open(SearchView, { meal: i })}><${Round} n="plus" /></button></div>`;
      })}</div><//>
      <${Heading} t=${L('عاداتك')} />
      <${Rise} i=${3}><div class="habits"><${WaterTile} ml=${s.log.waterMl} />
        <div class="tilebox"><button class="card tile" onClick=${() => Nav.open(StepsView)}><span class="row sp"><b>${L('الخطوات')}</b><span style="color:var(--carbs)"><${Icon} n="sneaker-move" s=${21} /></span></span><span><strong>${Fmt.big(s.log.steps)}</strong><${Bar} v=${s.log.steps} goal=${app.settings.stepGoal} color="var(--carbs)" /></span></button>${!Cloud.link && app.day === Day.key() && Prefs.get('pasteSteps', false) && html`<button class="tilepaste" onClick=${pasteSteps}>${L('تحديث')}</button>`}</div>
        <button class="card tile" onClick=${() => Nav.open(ExerciseView)}><span class="row sp"><b>${L('التمرين')}</b><span style="color:var(--protein)"><${Icon} n="person-simple-run" s=${21} /></span></span><span><strong>${Fmt.int(mins)} <small>${L('دقيقة')}</small></strong><span class="one mute s">${ex ? tr(ex.name) + (ex.isCardio ? L('، ') + app.energy(ex.calories) : '') : L('سجّل تمرين')}</span></span></button></div><//>
      ${(app.settings.showFasting || j.activeFast()) && html`<${FastingCard} />`}
      ${app.settings.showGLP1 && html`<${GLP1Card} />`}
      <button class="card row wide" aria-label=${L('سجّل الوزن')} onClick=${() => Nav.open(MeasureEntry, { kind: 'weight' })}><${Round} n="scales" s=${48} /><span class="grow"><b>${L('الوزن')}</b><span class="mute s">${L('الهدف %@', app.weight(app.profile.goalWeightKg))}</span></span><strong class="big">${app.weight(w)}</strong></button>
      ${s.log.isComplete ? html`<${Btn} cls="soft" onClick=${() => app.change(null, x => x.updateLog(app.day, { isComplete: false }))}>${L('اليوم مكتمل. إعادة فتحه')}<//>`
        : html`<${Btn} cls="soft" disabled=${!s.entries.length} onClick=${() => { let kg; if (app.change(null, x => { kg = x.complete(app.day); })) Nav.open(Finish, { kg }, 'small'); }}>${L('إكمال اليوم')}<//>`}
    </div>`;
}

function Finish({ nav, kg }) {
  return html`<div class="finish"><span class="pop"><${Round} n="check" s=${92} bg="var(--brand)" fg="var(--on)" /></span><h2>${L('اكتمل يومك')}</h2>
    <p class="mute">${kg != null ? L('لو كل يوم مثل هاليوم، بيصير وزنك تقريبًا %@ بعد 5 أسابيع.', app.weight(kg)) : L('انحفظ اليوم. سعراتك المسجلة أقل من 1000، فما نقدر نعطيك توقع. إذا هذا كل أكلك، حاول تاكل كفايتك.')}</p><${Btn} onClick=${nav.close}>${L('تمام')}<//></div>`;
}

/** Weeks you can swipe between; each day shows how full its goal is. */
function WeekStrip() {
  const box = useRef(), today = Day.key(), here = Math.round(Day.between(Day.week(today)[0], Day.week(app.day)[0]) / 7), first = Math.min(-26, here - 4), weeks = Array.from({ length: 2 - first }, (_, i) => first + i);
  useEffect(() => {
    const b = box.current, x = (here - first) * b.clientWidth * (Lang.en ? 1 : -1);
    if (Math.abs(b.scrollLeft - x) > 2) b.scrollTo({ left: x, behavior: b.dataset.ready && !still() ? 'smooth' : 'instant' });
    b.dataset.ready = 1;
  }, [app.day, Lang.en, first]);
  const menuFor = e => { e.preventDefault(); menu({ stopPropagation() {}, currentTarget: e.currentTarget }, [[L('اختر يوم'), pickDay], [L('ارجع لليوم'), () => { app.day = today; refresh(); }]]); };
  return html`<div class="weeks" ref=${box}>${weeks.map(w => html`<div class="week" key=${w}>${Math.abs(w - here) > 2 && w < here - 2 && !box.current?.dataset.all && w < here - 8 ? null : Day.week(Day.add(today, w * 7)).map(d => {
    const on = d === app.day, f = d > today ? 0 : app.store.on('entry', d).reduce((t, e) => t + (entryNutrients(e).calories ?? 0), 0) / Math.max(app.journal.goal(d).base.calories, 1);
    return html`<button key=${d} class=${cx('day', on && 'on', d === today && 'today')} aria-pressed=${on} aria-label=${dayTitle(d) + (f > 0 ? L('، ') + L('مسجل %@% من الهدف', Math.round(f * 100)) : '')} onClick=${() => { if (on) pickDay(); else { buzz(); app.day = d; refresh(); } }} onContextMenu=${menuFor}>
      <span>${when(d, { weekday: 'narrow' })}</span><${Ring} f=${f} s=${37} w=${3} warns track="var(--daytrack)"><b>${Day.date(d).getDate()}</b><//></button>`;
  })}</div>`)}</div>`;
}
async function pickDay() { const d = await ask({ title: L('اختر يوم'), input: app.day, type: 'date', ok: L('تم') }); if (d) { app.day = d; refresh(); } }

const SETS = [['carbs', 'protein', 'fat'], ['sodium', 'cholesterol', 'saturatedFat'], ['carbs', 'sugar', 'fiber']];
function NutrientPager({ s }) {
  const [page, set] = useState(0), mode = Prefs.get('macroMode', 0);
  return html`<button class="card pager" aria-description=${L('اضغط للتبديل بين المأكول والباقي والنسبة')} onClick=${() => { buzz(); Prefs.set('macroMode', (mode + 1) % 3); refresh(); }}>
    <span class="track" onScroll=${e => set(Math.round(Math.abs(e.target.scrollLeft) / e.target.clientWidth))}>${SETS.map(set3 => html`<span class="trio">${set3.map(k => html`<${NutrientCell} k=${k} food=${s.food} goal=${s.goal.target} mode=${mode} />`)}</span>`)}</span>
    <span class="dots" aria-hidden="true">${SETS.map((_, i) => html`<i class=${i === page ? 'on' : ''}></i>`)}</span></button>`;
}
export function NutrientCell({ k, food, goal, mode = 0 }) {
  const net = k === 'carbs' && app.settings.netCarbs, v = net ? netCarbs(food) : food[k] ?? 0, g = goal[k] ?? 0;
  return html`<span class="cell"><span class="mute s one">${net ? L('صافي الكارب') : short(k)}</span><span class="v"><b><${Num} v=${mode === 2 ? (g > 0 ? v / g * 100 : 0) : mode === 1 ? g - v : v} />${mode === 2 && '%'}</b>${mode < 2 && html`<small>${mode === 1 ? unitOf(k) : `/ ${Fmt.big(g)}${unitOf(k)}`}</small>`}</span>
    <${Bar} v=${v} goal=${g} color=${LIMITS.has(k) && v > g ? 'var(--over)' : { carbs: 'var(--carbs)', protein: 'var(--protein)', fat: 'var(--fat)' }[k] ?? 'var(--brand)'} /></span>`;
}

function WaterTile({ ml }) {
  const goal = Math.max(app.settings.waterGoalMl, 1);
  return html`<div class=${cx('water', ml / goal > 0.4 && 'high')} onClick=${() => Nav.open(WaterView)}><${Waves} level=${0.1 + Math.min(ml / goal, 1) * 0.72} />
    <div class="in"><span class="row sp"><b>${L('الماء')}</b><${Icon} n="drop" s=${22} /></span><span class="low"><strong><${Num} v=${ml} /></strong><span>${L('من %@ مل', Fmt.big(goal))}</span>
      <button onClick=${e => { e.stopPropagation(); buzz(14); app.change(null, j => j.updateLog(app.day, { waterMl: ml + app.settings.cupMl })); }}>${L('+ كوب')}</button></span></div></div>`;
}

/** Safari lets a page read what was copied only at a tap, so this always sits behind a button. */
async function pasteSteps() {
  let n = null;
  try { n = stepsIn(await navigator.clipboard.readText()); } catch { return app.show(L('المتصفح ما سمح باللصق. اكتب الرقم.')); }
  if (n == null) return app.show(L('ما لقينا عدد خطوات في المنسوخ. شغّل الاختصار أول.'));
  Prefs.set('pasteSteps', true);   // from now on the button is on Today as well
  app.change(L('%@ خطوة انضافت', Fmt.big(n)), j => j.updateLog(Day.key(), { steps: n }));
}
/** The iPhone's Shortcuts app is the one way a web page gets anything from Health: copied, or sent to the user's own server. */
function HealthGuide({ nav }) {
  const linked = !!Cloud.link, sheet = (n, a, b) => html`<div class="line"><span class="stepno">${n}</span><span class="grow">${a}${b && html`<small><bdi>${b}</bdi></small>`}</span></div>`;
  const copy = async () => { try { await navigator.clipboard.writeText(Cloud.steps); app.show(L('انتسخ الرابط')); } catch { ask({ title: L('رابط الخطوات'), input: Cloud.steps, cancel: null }); } };
  return html`<${Page} t=${L('الخطوات من صحتي')} nav=${nav}><${Form}>
    <${Section} t=${L('اختصار تسويه مرة وحدة')} foot=${L('إذا تلبس ساعة، خلّ المصدر الساعة فقط عشان ما تنحسب الخطوات مرتين.')}>
      ${sheet(1, L('افتح تطبيق الاختصارات وأنشئ اختصارًا جديدًا'), 'Shortcuts')}
      ${sheet(2, L('أضف إجراء البحث عن عينات صحية، واختر الخطوات وتاريخ البدء اليوم'), 'Find Health Samples: Steps, Start Date is today')}
      ${sheet(3, L('أضف إجراء حساب الإحصائيات واختر المجموع'), 'Calculate Statistics: Sum')}
      ${linked ? sheet(4, L('أضف إجراء جلب محتويات الرابط: الصق رابطك، وبعده مباشرة نتيجة المجموع'), 'Get Contents of URL') : sheet(4, L('أضف إجراء النسخ إلى الحافظة'), 'Copy to Clipboard')}
      ${linked ? sheet(5, L('من تبويب الأتمتة: تطبيق، ثم عند فتحه، واختر تطبيقًا تفتحه كثير مثل واتساب، وشغّله فورًا بدون سؤال'), 'Automation: App, Is Opened, Run Immediately') : sheet(5, L('من قائمة الاختصار: أضفه إلى الشاشة الرئيسية، وحطه جنب لقمة'), 'Add to Home Screen')}
      ${linked && html`<${Act} icon="copy" on=${copy}>${L('انسخ رابطك')}<//>`}<//>
    <p class="mute s padx">${linked ? L('كل ما فتحت هالتطبيق وعندك إنترنت توصل خطواتك لسيرفرك، وتلقاها في لقمة. الرابط سري مثل رابط الكونيكتور.') : L('اضغط الاختصار، ثم افتح لقمة واضغط تحديث في بطاقة الخطوات. إذا طلعت لك فقاعة لصق صغيرة اضغطها. وإذا ربطت سيرفرك من الإعدادات المتقدمة تتحدث الخطوات لحالها.')}</p><//><//>`;
}
/** A browser cannot read the phone's step counter: the steps come from a Shortcut, or are typed. */
export function StepsView({ nav }) {
  const s = app.summary();
  return html`<${Page} t=${L('الخطوات')} nav=${nav}><${Form}>
    <${Section} t=${L('من تطبيق صحتي')} foot=${L('المتصفح ما يقدر يقرأ صحتي بنفسه، فيوصّلها اختصار بسيط على الآيفون.')}><${Act} icon="arrows-clockwise" on=${pasteSteps}>${L('تحديث خطوات اليوم')}<//><${Go} a=${L('طريقة تجهيز الاختصار')} icon="heart" on=${() => nav.page(HealthGuide)} /><//>
    <${Section} t=${dayTitle(app.day)} ><${NumberField} a=${L('الخطوات')} v=${s.log.steps} on=${v => v <= 200000 && app.change(null, j => j.updateLog(app.day, { steps: Math.round(v) }))} /><//>
    <${Section}><${NumberField} a=${L('هدف الخطوات')} v=${app.settings.stepGoal} on=${v => v >= 100 && v <= 100000 && app.set({ stepGoal: Math.round(v) })} /><//>
    <${Section} t=${L('آخر 7 أيام')}>${Day.last(7).reverse().map(d => html`<${Line} a=${dayTitle(d)} b=${Fmt.big(app.journal.log(d).steps)} />`)}<//><//><//>`;
}

// ── Connection ──
export function SyncSheet({ nav }) {
  const c = Cloud, linked = !!c.link, n = c.pending;
  const line = (a, b) => html`<div class="line"><span class="grow mute">${a}</span><b>${b}</b></div>`;
  return html`<div class="sync"><${Look} /><div class="row"><${Round} n=${c.online ? 'cloud-check' : 'cloud-slash'} s=${64} bg=${c.online ? 'var(--soft)' : 'color-mix(in srgb,var(--carbs) 20%,transparent)'} fg=${c.online ? 'var(--brand)' : 'var(--carbs)'} />
      <div><h2>${!c.online ? L('ما فيه إنترنت') : !linked ? L('كل شي محفوظ') : n === 0 ? L('كل شي متزامن') : L('باقي %@ ما تزامنت', n)}</h2><p class="mute">${!c.online ? L('كمّل تسجيلك، ينحفظ في جوالك') : linked ? L('المزامنة مع سيرفرك') : L('التطبيق ما يحتاج حساب ولا سيرفر')}</p></div></div>
    <div class="box">${line(L('الإنترنت'), c.online ? L('متصل') : L('غير متصل'))}${linked ? [line(L('بانتظار المزامنة'), n === 0 ? L('لا شيء') : L('%@ تسجيلات', n)), line(L('آخر مزامنة'), c.last ? when(new Date(c.last), { weekday: 'long', hour: 'numeric', minute: '2-digit' }) : L('ولا مرة'))] : line(L('بياناتك'), L('في جوالك فقط'))}
      ${line(L('العمل بدون إنترنت'), app.saved == null ? L('جاهز بعد أول تحميل') : app.saved >= 1 ? L('جاهز') : `${Math.round(app.saved * 100)}%`)}</div>
    ${c.error && html`<${Notice} text=${c.error} />`}
    ${linked ? html`<button class="btn primary" disabled=${c.syncing || !c.online} onClick=${() => c.sync()}><span class=${c.syncing ? 'turning' : ''}><${Icon} n="arrows-clockwise" s=${21} /></span><span>${c.syncing ? L('نزامن الآن') : c.online ? L('زامن الآن') : L('بانتظار الإنترنت')}</span></button><p class="mute s center">${c.online ? L('المزامنة تلقائية، والتسجيل يشتغل بدون نت دائمًا') : L('تتزامن لحالها أول ما يرجع النت')}</p>`
      : html`<p class="mute">${L('اربط سيرفرك إذا تبي Claude يقرأ يومياتك ويسجل لك، أو تبي نفس اليوميات على جهاز ثاني.')}</p><${Btn} cls="soft" onClick=${() => nav.sheet(AdvancedView)}>${L('إعدادات متقدمة')}<//>`}</div>`;
}
export const openClaude = async () => { try { await navigator.clipboard.writeText(L('اقرأ صور لقمة المنتظرة وسجّلها')); app.show(L('انتسخ الطلب، الصقه في Claude')); } catch { /* the page still opens */ } window.open('https://claude.ai/new', '_blank', 'noopener'); };
function PhotoJobs() {
  const jobs = Cloud.jobs;
  if (!jobs.length) return null;
  return html`<${Card} title=${L('صور بانتظار Claude')}>${jobs.map(j => { const bad = j.state === 'failed'; return html`<div class="row" key=${j.id}><${Round} n=${j.kind === 'product' ? 'barcode' : 'camera'} bg=${bad ? 'color-mix(in srgb,var(--over) 14%,transparent)' : 'var(--soft)'} fg=${bad ? 'var(--over)' : 'var(--brand)'} />
      <span class="grow"><b class="one">${j.note || (j.kind === 'product' ? L('منتج') : L('وجبة')) + L('، ') + app.mealName(j.meal)}</b><span class="mute s">${j.state === 'waiting' ? L('تنرسل أول ما يتوفر نت') : j.state === 'sent' ? L('وصلت للسيرفر، افتح Claude يقراها') : j.message ?? L('ما قدر يقراها')}</span></span><button class="ic" aria-label=${L('حذف')} onClick=${() => Cloud.remove(j)}><${Icon} n="x" s=${16} /></button></div>`; })}
    ${jobs.some(j => j.state === 'sent') && html`<${Btn} cls="soft" icon="sparkle" onClick=${openClaude}>${L('افتح Claude')}<//>`}<//>`;
}

// ── The day's diary ──
export function Diary({ nav, focus }) {
  const s = app.summary(), [selecting, setSel] = useState(false), [picked, pick] = useState(new Set()), st = app.settings, pct = st.mealPercents, y = Day.add(app.day, -1);
  useEffect(() => { if (focus > 0) setTimeout(() => document.getElementById('meal' + focus)?.scrollIntoView({ behavior: still() ? 'auto' : 'smooth', block: 'start' }), 380); }, []);
  const stop = () => { setSel(false); pick(new Set()); }, chosen = s.entries.filter(e => picked.has(e.id));
  const copyTo = async list => { const d = await ask({ title: L('نسخ إلى يوم'), input: Day.key(), type: 'date', ok: L('تم') }); if (d) { app.change(L('انتسخ إلى %@', dayTitle(d)), j => j.copy(list, d)); stop(); } };
  const keep = async (list, name = '') => {
    const items = list.map(e => e.portion).filter(Boolean), n = await ask({ title: L('اسم الوجبة'), input: name, placeholder: L('مثال: فطور الدوام'), ok: L('حفظ') });
    if (n == null) return;
    if (!items.length || !n.trim()) return tell(L('اختر أصنافًا واكتب اسمًا للوجبة.'));
    app.change(L('انحفظت الوجبة'), j => j.store.save('meal', { id: newID(), name: n.trim(), items })); stop();
  };
  const part = (v, t, c) => html`<span class=${cx('part', c, v < 0 && 'neg')}><b>${app.energy(v)}</b><small>${t}</small></span>`;
  return html`<${Page} t=${L('يوميات %@', dayTitle(app.day))} nav=${nav} action=${[selecting ? L('تم') : L('تحديد'), () => { pick(new Set()); setSel(!selecting); }]}
    foot=${selecting && html`<div class="row"><button class="btn primary" disabled=${!chosen.length} onClick=${() => copyTo(chosen)}><span>${L('نسخ')}</span></button><button class="btn soft" disabled=${!chosen.length} onClick=${() => keep(chosen)}><span>${L('حفظ كوجبة')}</span></button><button class="plus" disabled=${!chosen.length} aria-label=${L('حذف')} onClick=${() => { app.change(null, j => chosen.forEach(e => j.store.delete('entry', e.id))); stop(); }}><${Round} n="trash" s=${52} bg="color-mix(in srgb,var(--over) 14%,transparent)" fg="var(--over)" /></button></div>`}>
    <${Form}><${Section}><div class="equation">${part(s.goal.base.calories, L('الهدف'))}<i>−</i>${part(s.food.calories, L('الأكل'))}<i>+</i>${part(s.exerciseCalories, L('التمرين'))}<i>=</i>${part(st.addExerciseCalories ? s.remaining : s.goal.base.calories - s.food.calories, L('الباقي'), 'left')}</div><//>
    ${st.mealNames.map((_, i) => {
      const e = s.meal(i), name = app.mealName(i), sum = s.mealTotal(i).calories, split = pct[i] != null && pct.reduce((a, b) => a + b, 0) === 100, before = app.store.on('entry', y).filter(x => x.meal === i);
      return html`<${Section} id=${'meal' + i} t=${name} end=${app.energy(sum) + (split ? ` / ${app.energy(s.goal.target.calories * pct[i] / 100)}` : '')}>
        ${e.map(x => { const row = html`<div class="row">${selecting && html`<${Round} n=${picked.has(x.id) ? 'check' : 'plus'} s=${30} bg=${picked.has(x.id) ? 'var(--brand)' : 'var(--line)'} fg=${picked.has(x.id) ? 'var(--on)' : 'transparent'} />`}<${FoodRow} name=${entryTitle(x)} food=${x.portion?.food ?? null} n=${{ calories: 0, ...entryNutrients(x) }} detail=${(x.portion ? amountText(x.portion) : L('بدون تفاصيل')) + (st.showTimestamps ? L('، ') + clock(fromRef(x.loggedAt)) : '')}
            open=${() => { if (selecting) { const n = new Set(picked); if (!n.delete(x.id)) n.add(x.id); pick(n); buzz(); } else if (x.portion) nav.sheet(FoodDetail, { start: x.portion, meal: x.meal, entry: x }); }} /></div>`;
          return html`<div key=${x.id}>${selecting ? row : html`<${Swipe} on=${() => app.change(null, j => j.store.delete('entry', x.id))}>${row}<//>`}</div>`; })}
        <div class="row sp addline"><button class="line act" onClick=${() => nav.sheet(SearchView, { meal: i })}><${Icon} n="plus" s=${18} />${L('إضافة أكل')}</button>
          <button class="ic" aria-label=${L('خيارات %@', name)} onClick=${ev => menu(ev, [[L('إضافة سريعة'), () => nav.sheet(QuickAdd, { meal: i })], before.length && [L('نسخ من أمس'), () => app.change(L('انتسخت وجبة أمس'), j => j.copy(before, app.day))], e.length && [L('نسخ إلى يوم'), () => copyTo(e)], e.length && [L('حفظ كوجبة'), () => keep(e, name)]])}><${Icon} n="dots-three" s=${24} /></button></div><//>`;
    })}
    <${Section} t=${L('التمارين')}>${s.exercises.map(e => html`<${Swipe} key=${e.id} on=${() => app.change(null, j => j.store.delete('exercise', e.id))}><${Line} a=${tr(e.name)} sub=${e.isCardio ? L('%@ دقيقة', Fmt.int(e.minutes)) : `${e.sets} × ${e.reps}${L('، ')}${app.weight(e.weightKg)}`} b=${e.isCardio ? '\u200e+' + app.energy(e.calories) : null} /><//>`)}
      ${s.stepCalories > 0 && html`<${Line} a=${L('تعديل الخطوات')} b=${'\u200e+' + app.energy(s.stepCalories)} />`}<${Act} icon="plus" on=${() => nav.sheet(ExerciseView)}>${L('إضافة تمرين')}<//><//>
    <${Section} t=${L('ملاحظات')}>${[['foodNote', L('ملاحظات الأكل')], ['exerciseNote', L('ملاحظات التمرين')]].map(([k, t]) => html`<${Note} key=${k + app.day} k=${k} t=${t} day=${app.day} />`)}<//><//><//>`;
}
function Note({ k, t, day }) {
  const [v, set] = useState(app.journal.log(day)[k]), ref = useRef(), now = useRef(v); now.current = v;
  const save = () => { if (app.journal.log(day)[k] !== now.current) app.change(null, j => j.updateLog(day, { [k]: now.current })); };
  useEffect(() => { fit(ref.current); return save; }, []);
  return html`<${Field} area inputRef=${ref} v=${v} on=${set} onBlur=${save} placeholder=${t} aria-label=${t} maxlength="2000" />`;
}

export function QuickAdd({ nav, meal }) {
  const [kcal, setK] = useState(200), [c, setC] = useState(0), [p, setP] = useState(0), [f, setF] = useState(0), calc = c * 4 + p * 4 + f * 9;
  return html`<${Page} t=${L('إضافة سريعة')} nav=${nav} foot=${html`<${Btn} disabled=${kcal <= 0} onClick=${() => intoMeal(meal, i => { if (app.change(L('انضافت السعرات'), j => j.quickAdd(macros4(kcal, c, f, p), app.day, i))) nav.close(); }, { name: L('إضافة سريعة'), kcal })}>${meal == null ? L('إضافة') : L('أضف إلى %@', app.mealName(meal))}<//>`}>
    <div class="stack pad"><${RulerField} v=${kcal} on=${setK} min=${0} max=${5000} step=${10} unit=${L('سعرة')} label=${L('السعرات')} places=${0} />
    <div class="box"><${NumberField} a=${L('الكربوهيدرات')} v=${c} on=${setC} unit=${L('غ')} /><${NumberField} a=${L('البروتين')} v=${p} on=${setP} unit=${L('غ')} /><${NumberField} a=${L('الدهون')} v=${f} on=${setF} unit=${L('غ')} /></div>
    ${calc > 0 && Math.abs(calc - kcal) > 20 && html`<${Btn} cls="soft" onClick=${() => setK(Math.round(calc))}>${L('استخدم مجموع الماكروز: %@ سعرة', Fmt.int(calc))}<//>`}</div><//>`;
}
