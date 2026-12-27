import { html, useState, useEffect, useRef, Icon, Round, Rise, Form, Section, Line, Go, Act, Toggle, Field, NumberField, Select, Segments, Stepper, When, Swipe, Page, Spin, Notice, ask, tell, cx, when, clock, dayTitle, forward, hm } from './ui.js';
import { L, tr, Lang, Fmt, Day, ACTIVITY, NUTRIENTS, Goal, Journal, toRef, fromRef, newID } from './core.js';
import { SERVER } from './data.js';
import { app, Nav, Cloud, Prefs, Photos, refresh } from './state.js';
import { ways, rateName } from './onboarding.js';
import { NutritionView, DigestView } from './progress.js';
import { FastingView, GLP1View, RoutineEditor } from './habits.js';
import { StepsView, unitOf } from './today.js';
import { AIKeys, titleOf } from './ai.js';
import { AIView } from './aiview.js';
import { Shared } from './shared.js';
import { RecipeDetail, Favourites } from './recipes.js';
import { CHAT, userRecipe } from './ask.js';
import { MealEditor, RecipeEditor, RecipeImport, CreateFood } from './food.js';

export function MoreView({ nav }) {
  const tile = (icon, t, i, view, props) => html`<${Rise} i=${i}><button class="card tile big" onClick=${() => nav.page(view, props)}><${Round} n=${icon} s=${46} /><b>${t}</b></button><//>`, row = (icon, a, on) => html`<${Go} icon=${icon} a=${a} on=${on} />`;
  return html`<${Page} t=${L('المزيد')} nav=${nav}><div class="stack pad"><${Rise}><button class="me" onClick=${() => nav.page(ProfileView)}><i>${[...app.profile.name][0]}</i><span class="grow"><b class="one">${app.profile.name}</b><small>${L('الهدف %@', app.weight(app.profile.goalWeightKg))}</small></span><${Icon} n=${forward()} s=${18} /></button><//>
    <div class="grid2">${tile('target', L('الأهداف'), 1, GoalsView)}${tile('chart-pie-slice', L('التغذية'), 2, NutritionView)}${tile('book-open', L('مكتبتي'), 3, LibraryView)}${tile('chart-line-up', L('التقرير الأسبوعي'), 4, DigestView, { days: Day.last(7) })}</div>
    <div class="box">${row('heart', L('المفضلة'), () => nav.page(Favourites))}${row('timer', L('الصيام المتقطع'), () => Nav.open(FastingView, {}, 'full'))}${row('syringe', L('متابعة GLP-1'), () => nav.sheet(GLP1View))}${row('sneaker-move', L('الخطوات'), () => nav.page(StepsView))}${row('bell', L('التذكيرات'), () => nav.page(RemindersView))}</div>
    <div class="box">${row('gear', L('الإعدادات'), () => nav.page(SettingsView))}${row('sparkle', L('الذكاء الاصطناعي'), () => nav.page(AIView))}${row('export', L('التصدير والنسخ الاحتياطي'), () => nav.page(DataView))}${row('info', L('عن التطبيق ومصادر البيانات'), () => nav.page(AboutView))}</div></div><//>`;
}

export function ProfileView({ nav }) {
  const [p, set] = useState(app.profile), put = c => { const n = { ...p, ...c }; set(n); if (n.name.trim() && n.heightCm >= 100 && n.heightCm <= 250) app.change(null, j => j.setProfile({ ...j.profile, name: n.name.trim(), sex: n.sex, birth: n.birth, heightCm: n.heightCm })); };
  const max = Day.date(Day.key()); max.setFullYear(max.getFullYear() - 18);
  return html`<${Page} t=${L('الملف الشخصي')} nav=${nav}><${Form}><${Section}><${Field} v=${p.name} on=${name => put({ name })} placeholder=${L('الاسم')} aria-label=${L('الاسم')} maxlength="40" />
    <${Select} a=${L('الجنس')} v=${p.sex} on=${sex => put({ sex })} items=${[['male', L('ذكر')], ['female', L('أنثى')]]} />
    <label class="line select"><span class="grow">${L('تاريخ الميلاد')}</span><span class="val pick">${when(fromRef(p.birth), { day: 'numeric', month: 'long', year: 'numeric' })}<${Icon} n="caret-down" s=${13} /></span><input type="date" aria-label=${L('تاريخ الميلاد')} value=${Day.key(fromRef(p.birth))} max=${Day.key(max)} onClick=${e => { try { e.target.showPicker(); } catch { /* opened by the tap */ } }} onChange=${e => e.target.value && Day.date(e.target.value) <= max && put({ birth: toRef(Day.date(e.target.value)) })} /></label>
    <${NumberField} a=${L('الطول')} v=${p.heightCm} on=${heightCm => put({ heightCm })} unit=${L('سم')} /><//><//><//>`;
}

export function GoalsView({ nav }) {
  const p = app.profile, st = app.settings, j = app.journal, now = j.weight(), auto = j.suggestedCalories, [split, setSplit] = useState(st.split), kcal = st.customCalories ?? auto, sum = split.carbs + split.protein + split.fat, min = Goal.minimum(p.sex), way = Math.sign(p.weeklyKg), [wrong, setWrong] = useState(false);
  /** Changing the plan goes back to the calculated calories. */
  const edit = c => app.change(null, x => { x.setProfile({ ...x.profile, ...c }); x.recalculate(); });
  const goalWeight = v => {
    const g = app.kilograms(v);
    if (g < 30 || g > 350) return setWrong(false);
    setWrong(!Goal.fits(way, g, now));
    if (Goal.fits(way, g, now) && Math.abs(g - p.goalWeightKg) >= 0.01) app.change(null, x => x.setProfile({ ...x.profile, goalWeightKg: g }));
  };
  const step = (k, t, c) => html`<${Stepper} a=${t} b=${L('%@%، %@غ', split[k], Fmt.int(kcal * split[k] / 100 / c))} v=${split[k]} on=${v => { const n = { ...split, [k]: v }; setSplit(n); if (n.carbs + n.protein + n.fat === 100) app.set({ split: n }); }} />`;
  const tuned = st.useTuning ? st.tuning?.kcal ?? 0 : 0, grams = j.tunedProtein, days = Goal.daysToGoal(p, now, tuned);
  const weekly = [...new Set([...Goal.rates(way), p.weeklyKg])];
  return html`<${Page} t=${L('الأهداف')} nav=${nav}><${Form}>
    <${Section} t=${L('الوزن')}><${Select} a=${L('هدف الوزن')} v=${way} items=${ways()} on=${w => { setWrong(false); edit(Goal.aim(p, w, now)); }} /><${Line} a=${L('البداية')} b=${app.weight(p.startWeightKg)} /><${Line} a=${L('الحالي')} b=${app.weight(now)} />${way !== 0 && html`<${NumberField} key=${way} a=${L('المستهدف')} v=${Math.round(app.weightValue(p.goalWeightKg) * 10) / 10} on=${goalWeight} unit=${app.weightUnit} />
      ${wrong ? html`<p class="line bad" role="alert">${way < 0 ? L('هدفك تنزل وزنك، فلازم يكون المستهدف أقل من %@. ما انحفظ الرقم', app.weight(now)) : L('هدفك تزيد وزنك، فلازم يكون المستهدف أكثر من %@. ما انحفظ الرقم', app.weight(now))}</p>` : !Goal.fits(way, p.goalWeightKg, now) && html`<p class="line brand">${L('وصلت وزنك المستهدف. اكتب رقم جديد أو اختر أثبت وزني')}</p>`}
      <${Select} a=${L('الهدف الأسبوعي')} v=${p.weeklyKg} items=${weekly.map(r => [r, rateName(r)])} on=${weeklyKg => edit({ weeklyKg })} />`}<${Select} a=${L('مستوى النشاط')} v=${p.activity} items=${Object.entries(ACTIVITY).map(([k, a]) => [k, tr(a[0])])} on=${activity => edit({ activity })} />${days && html`<${Line} a=${L('الوصول المتوقع')} b=${when(Day.add(Day.key(), days), { month: 'long', year: 'numeric' })} />`}<//>
    <${Section} t=${L('السعرات')}><${NumberField} a=${L('السعرات اليومية')} v=${kcal} unit=${L('سعرة')} on=${v => v >= 800 && v <= 10000 && app.set({ customCalories: v === auto ? null : v })} />
      ${st.customCalories != null && html`<${Act} on=${() => app.change(null, x => x.recalculate())}>${L('ارجع للحساب التلقائي (%@)', Fmt.int(auto))}<//>`}${kcal < min && html`<p class="line bad">${L('أقل من %@ سعرة ما ننصح به بدون إشراف طبي', Fmt.int(min))}</p>`}<//>
    <${Section} foot=${L('كل أسبوع نقارن أكلك المسجل بتغيّر وزنك ونعدّل الهدف. يحتاج 14 يوم مسجل و4 قياسات وزن خلال 4 أسابيع')}><${Toggle} a=${L('صحّح السعرات من سجلي')} v=${st.useTuning} on=${v => app.set({ useTuning: v })} />${st.useTuning && html`<${Line} a=${L('التصحيح الحالي')} b=${tuned ? html`<bdi>${(tuned > 0 ? '+' : '−') + Fmt.int(Math.abs(tuned))}</bdi> ${L('سعرة')}` : L('ما فيه بعد')} />`}<//>
    <${Section} t=${L('الماكروز')} foot=${L('مع تمارين المقاومة نرفع البروتين إلى 1.6 غ لكل كيلو من وزنك، بحد أعلى 35% من السعرات')}>${step('carbs', L('كربوهيدرات'), 4)}${step('protein', L('بروتين'), 4)}${step('fat', L('دهون'), 9)}${sum !== 100 && html`<p class="line bad">${L('المجموع %@% ولازم يكون 100%', sum)}</p>`}<${Toggle} a=${L('بروتين حسب وزني إذا أتمرن مقاومة')} v=${st.proteinByWeight ?? (st.split.carbs === 50 && st.split.protein === 20)} on=${v => app.set({ proteinByWeight: v })} />${grams > 0 && html`<${Line} a=${L('هدف البروتين الآن')} b=${`${Fmt.int(j.goal(Day.key()).base.protein)} ${L('غ')}`} />`}<//>
    <${Section} foot=${L('الخطوات تنحسب بعد خصم اللي يغطيه مستوى نشاطك')}><${Go} a=${L('أهداف مختلفة لكل يوم')} on=${() => nav.page(WeekdayGoals)} /><${Go} a=${L('تقسيم السعرات على الوجبات')} on=${() => nav.page(MealGoals)} /><${Go} a=${L('أهداف العناصر الأخرى')} on=${() => nav.page(NutrientGoals)} />
      <${Toggle} a=${L('أضف سعرات التمرين للهدف')} v=${st.addExerciseCalories} on=${v => app.set({ addExerciseCalories: v })} /><${Toggle} a=${L('احسب سعرات الخطوات')} v=${st.countStepCalories} on=${v => app.set({ countStepCalories: v })} /><//><//><//>`;
}
const DAYS = () => [L('الأحد'), L('الاثنين'), L('الثلاثاء'), L('الأربعاء'), L('الخميس'), L('الجمعة'), L('السبت')];
function WeekdayGoals({ nav }) {
  const s = app.settings, put = (d, g) => { const w = { ...s.weekdayGoals }; if (g) w[d] = g; else delete w[d]; app.set({ weekdayGoals: w }); };
  return html`<${Page} t=${L('أهداف الأيام')} nav=${nav}><${Form}>${DAYS().map((n, i) => { const g = s.weekdayGoals[i + 1]; return html`<${Section}><${Toggle} a=${n} v=${!!g} on=${v => put(i + 1, v && { calories: s.customCalories ?? app.journal.suggestedCalories, split: s.split })} />${g && html`<${NumberField} a=${L('السعرات')} v=${g.calories} unit=${L('سعرة')} on=${v => v >= 800 && v <= 10000 && put(i + 1, { ...g, calories: v })} />`}<//>`; })}<//><//>`;
}
const even = n => ({ 4: [25, 35, 30, 10], 3: [30, 40, 30] })[n] ?? Array.from({ length: n }, (_, i) => (i ? Math.floor(100 / n) : 100 - Math.floor(100 / n) * (n - 1)));
function MealGoals({ nav }) {
  const s = app.settings, p = s.mealPercents, on = p.length === s.mealNames.length, t = p.reduce((a, b) => a + b, 0);
  return html`<${Page} t=${L('أهداف الوجبات')} nav=${nav}><${Form}><${Section}><${Toggle} a=${L('هدف لكل وجبة')} v=${on} on=${v => app.set({ mealPercents: v ? even(s.mealNames.length) : [] })} /><//>
    ${on && html`<${Section} foot=${t === 100 ? L('يطلع هدف كل وجبة في اليوميات') : L('المجموع %@% ولازم يكون 100% عشان يطلع في اليوميات', t)}>${p.map((v, i) => html`<${Stepper} a=${app.mealName(i)} b=${`${v}%`} v=${v} on=${x => app.set({ mealPercents: p.map((o, k) => (k === i ? x : o)) })} />`)}<//>`}<//><//>`;
}
function NutrientGoals({ nav }) {
  const g = app.journal.goal(Day.key()).base, own = app.settings.nutrientGoals;
  return html`<${Page} t=${L('أهداف العناصر')} nav=${nav}><${Form}><${Section}>${Object.keys(NUTRIENTS).filter(k => !['calories', 'carbs', 'protein', 'fat'].includes(k)).map(k => html`<${NumberField} key=${k} a=${tr(NUTRIENTS[k][0])} v=${Math.round((g[k] ?? 0) * 100) / 100} unit=${unitOf(k)} on=${v => Math.abs(v - (g[k] ?? 0)) > 0.01 && app.set({ nutrientGoals: { ...app.settings.nutrientGoals, [k]: v } })} />`)}<//>
    <${Section}><${Act} disabled=${!Object.keys(own).length} on=${() => app.set({ nutrientGoals: {} })}>${L('ارجع للقيم الأصلية')}<//><//><//><//>`;
}

function LibraryView({ nav }) {
  const list = (kind, name, open) => app.store.all(kind).map(r => html`<${Swipe} key=${r.id} on=${() => app.change(null, j => j.store.delete(kind, r.id))}><${Go} a=${name(r)} on=${() => open(r)} /><//>`);
  return html`<${Page} t=${L('مكتبتي')} nav=${nav}><${Form}><${Section} t=${L('وجباتي')}>${list('meal', m => m.name, meal => nav.page(MealEditor, { meal }))}<${Act} icon="plus" on=${() => nav.page(MealEditor)}>${L('وجبة جديدة')}<//><//>
    <${Section} t=${L('وصفاتي')}>${list('recipe', r => r.name, recipe => (recipe.by === CHAT ? nav.page(RecipeDetail, { item: userRecipe(recipe) }) : nav.page(RecipeEditor, { recipe })))}<${Act} icon="plus" on=${() => nav.page(RecipeEditor)}>${L('وصفة جديدة')}<//><${Act} icon="link" on=${() => nav.page(RecipeImport)}>${L('استيراد من رابط')}<//><//>
    <${Section} t=${L('أغذيتي')}>${list('food', f => f.food.name, f => nav.page(CreateFood, { editing: f.food }))}<${Act} icon="plus" on=${() => nav.page(CreateFood)}>${L('صنف جديد')}<//><//>
    <${Section} t=${L('جداول التمارين')}>${list('routine', r => r.name, r => nav.page(RoutineEditor, { r }))}<${Act} icon="plus" on=${() => nav.page(RoutineEditor)}>${L('جدول جديد')}<//><//><//><//>`;
}

// ── Reminders ── a web page cannot wake itself while closed, so the device's calendar does it
const ics = r => {
  const p = n => String(n).padStart(2, '0'), d = new Date(); if (r.weekday) d.setDate(d.getDate() + (r.weekday - 1 - d.getDay() + 7) % 7);
  const day = `${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}`, esc = s => s.replace(/[\\;,]/g, '\\$&').replace(/\n/g, '\\n'), at = m => `${day}T${p(Math.floor(m / 60) % 24)}${p(m % 60)}00`, m = r.hour * 60 + r.minute;
  return ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Luqma//AR', 'BEGIN:VEVENT', `UID:${r.id}@luqma`, `DTSTAMP:${new Date().toISOString().replace(/[-:]|\.\d+/g, '')}`, `DTSTART:${at(m)}`, 'DURATION:PT5M', `RRULE:FREQ=${r.weekday ? 'WEEKLY' : 'DAILY'}`, `SUMMARY:${esc(L('لقمة') + ': ' + tr(r.title))}`, 'BEGIN:VALARM', 'ACTION:DISPLAY', `DESCRIPTION:${esc(tr(r.title))}`, 'TRIGGER:PT0M', 'END:VALARM', 'END:VEVENT', 'END:VCALENDAR', ''].join('\r\n');
};
async function save(name, text, type) {
  const f = new File([text], name, { type });
  // The share sheet is the reliable way to keep a file from an installed web app on iPhone.
  if (/iP(hone|ad|od)/.test(navigator.userAgent) && navigator.canShare?.({ files: [f] })) { try { await navigator.share({ files: [f] }); } catch { /* closed */ } return; }
  const u = URL.createObjectURL(f), a = Object.assign(document.createElement('a'), { href: u, download: name }); document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(u), 30000);
}
function RemindersView({ nav }) {
  const [title, setT] = useState(L('سجّل وجبتك')), [time, setTime] = useState(hm()), [day, setDay] = useState(0), list = app.settings.reminders, put = f => app.set({ reminders: f(app.settings.reminders) });
  const calendar = r => save('luqma-reminder.ics', ics(r), 'text/calendar');
  const add = () => { const [hour, minute] = time.split(':').map(Number), r = { id: newID(), title: title.trim(), hour, minute, enabled: true, ...(day && { weekday: day }) }; put(x => [...x, r]); calendar(r); };
  return html`<${Page} t=${L('التذكيرات')} nav=${nav}><${Form}><${Section} t=${L('تذكير جديد')} foot=${L('الموقع ما يقدر ينبهك وهو مقفل، فنضيف التذكير لتقويم جوالك وهو ينبهك حتى بدون نت. للحذف احذفه من التقويم بعد')}><${Field} v=${title} on=${setT} placeholder=${L('النص')} aria-label=${L('النص')} /><${When} a=${L('الوقت')} type="time" v=${time} on=${setTime} />
      <${Select} a=${L('التكرار')} v=${day} on=${setDay} items=${[[0, L('كل يوم')], ...DAYS().map((d, i) => [i + 1, L('كل %@', d)])]} /><${Act} icon="calendar-blank" disabled=${!title.trim()} on=${add}>${L('أضفه للتقويم')}<//><//>
    ${list.length > 0 && html`<${Section}>${list.map(r => html`<${Swipe} key=${r.id} on=${() => put(x => x.filter(o => o.id !== r.id))}><${Go} a=${tr(r.title)} sub=${`${clock(new Date(2020, 0, 1, r.hour, r.minute))}${L('، ')}${r.weekday ? L('كل %@', DAYS()[r.weekday - 1]) : L('كل يوم')}`} b=${html`<${Icon} n="calendar-blank" s=${19} />`} on=${() => calendar(r)} /><//>`)}<//>`}<//><//>`;
}

function SettingsView({ nav }) {
  const st = app.settings, [names, setN] = useState(st.mealNames.map(tr)), ref = useRef(names); ref.current = names;
  const keep = (n = ref.current) => {   // names left as shown keep their stored form, so the default ones still follow the language
    const old = app.settings.mealNames, next = n.map((t, i) => (old[i] != null && t === tr(old[i]) ? old[i] : t.trim() || L('وجبة %@', i + 1)));
    if (JSON.stringify(next) !== JSON.stringify(old)) app.set({ mealNames: next, ...(app.settings.mealPercents.length !== next.length && { mealPercents: [] }) });
  };
  const resize = n => { setN(n); keep(n); };
  useEffect(() => () => keep(), []);
  useEffect(() => setN(app.settings.mealNames.map(tr)), [Lang.en]);
  const toggle = (k, t) => html`<${Toggle} a=${t} v=${st[k]} on=${v => app.set({ [k]: v })} />`, ml = (k, t, a, b) => html`<${NumberField} a=${t} v=${st[k]} unit=${L('مل')} on=${v => v >= a && v <= b && app.set({ [k]: v })} />`;
  return html`<${Page} t=${L('الإعدادات')} nav=${nav}><${Form}>
    <${Section} t=${L('المظهر واللغة')}><div class="line"><${Segments} label=${L('اللغة')} items=${[['ar', 'العربية'], ['en', 'English']]} pick=${Lang.en ? 'en' : 'ar'} on=${l => { keep(); app.setLang(l); }} /></div><div class="line"><${Segments} label=${L('المظهر')} items=${[[0, L('تلقائي')], [1, L('فاتح')], [2, L('داكن')]]} pick=${app.theme} on=${t => app.setTheme(t)} /></div><//>
    <${Section} t=${L('أسماء الوجبات')} foot=${L('من 4 إلى 6 وجبات')}>${names.map((n, i) => html`<${Field} key=${i} v=${n} on=${v => setN(names.map((o, k) => (k === i ? v : o)))} onBlur=${() => keep()} placeholder=${L('وجبة %@', i + 1)} aria-label=${L('وجبة %@', i + 1)} maxlength="30" />`)}
      ${names.length < 6 && html`<${Act} icon="plus" on=${() => resize([...names, L('وجبة %@', names.length + 1)])}>${L('إضافة وجبة')}<//>`}${names.length > 4 && html`<${Act} bad on=${() => resize(names.slice(0, -1))}>${L('حذف آخر وجبة')}<//>`}<//>
    <${Section} t=${L('اليوميات')}>${toggle('showTimestamps', L('إظهار وقت التسجيل'))}${toggle('netCarbs', L('صافي الكارب بدل الكارب'))}${toggle('showFasting', L('إظهار الصيام في اليوم'))}${toggle('showGLP1', L('إظهار GLP-1 في اليوم'))}<//>
    <${Section} t=${L('الماء')}>${ml('waterGoalMl', L('الهدف اليومي'), 250, 10000)}${ml('cupMl', L('حجم الكوب'), 50, 2000)}<//>
    <${Section} t=${L('الوحدات')}>${toggle('usePounds', L('الوزن بالرطل'))}${toggle('useKilojoules', L('الطاقة بالكيلوجول'))}<//>
    <${Section} t=${L('وصفات الناس')} foot=${L('الوصفة تنرسل لحالها: اسمها ومقاديرها وخطواتها. ما ينرسل اسمك ولا حسابك ولا أي شي من يومياتك، والوصفات اللي تكتبها بنفسك ما تنرسل')}><${Toggle} a=${L('شارك وصفات المدرب اللي أضيفها')} v=${Shared.gives} on=${v => Shared.give(v)} /><${Toggle} a=${L('جيب وصفات جديدة كل يوم')} v=${Shared.takes} on=${v => Shared.take(v)} /><//>
    <${Section}><${Go} icon="link" a=${L('إعدادات متقدمة')} sub=${L('ربط Claude والسيرفر ومفتاح API')} on=${() => nav.page(AdvancedView)} /><//><//><//>`;
}

/** The connector and the API key: everything that leaves the device starts here. */
export function AdvancedView({ nav }) {
  const c = Cloud, [address, setA] = useState(SERVER ? location.host : ''), [secret, setS] = useState(''), [busy, setB] = useState(false);
  const link = async (text, code) => {
    setB(true); const ok = await c.connect(text, code); setB(false);
    if (ok) { app.show(L('انربط السيرفر')); setS(''); }
  };
  const unlock = async text => { const code = await ask({ title: L('اكتب رمزك السري'), body: L('نفس الرمز السري اللي حطيته في Cloudflare باسم OWNER_CODE. تكتبه مرة وحدة لكل جهاز'), input: '', type: 'password', ok: L('اربط') }); if (code?.trim()) await link(text, code.trim()); };
  const guide = `https://github.com/ji2v111/luqma/blob/main/docs/DEPLOY-CLOUDFLARE${Lang.en ? '.en' : ''}.md`, go = e => { e?.preventDefault(); if (!busy && address.trim()) link(address, secret.trim()); };
  const copy = async () => { try { await navigator.clipboard.writeText(c.connector); app.show(L('انتسخ رابط الموصل')); } catch { ask({ title: L('رابط الموصل'), input: c.connector, cancel: null }); } };
  const leave = async () => { if (await ask({ title: L('نفصل السيرفر ونمسح بياناتك منه؟ يومياتك تبقى في جوالك'), ok: L('افصل وامسح'), bad: true }) && !await c.disconnect()) tell(L('انفصل الجوال، بس ما وصلنا للسيرفر عشان نمسح. ينمسح لحاله بعد أسبوع')); };
  const facts = html`<${Section} t=${L('وش يطلع من الجوال')}>${[['clock', L('آخر 7 أيام فقط من الأكل والتمارين والماء والصيام والوزن')], ['image', L('الصور تنحذف أول ما يقراها Claude أو بعد 24 ساعة')], ['trash', L('السيرفر يمسح كل شي إذا ما استخدمته أسبوع')], ['user', L('صور التقدم وإبر GLP-1 ما تطلع من جوالك أبدًا')]].map(([i, t]) => html`<${Line} icon=${i} a=${t} />`)}<//>`;
  return html`<${Page} t=${L('إعدادات متقدمة')} nav=${nav}><${Form}>
    ${c.link && !c.trying ? html`<${Section} t=${L('الربط مع Claude')} foot=${L('باقي خطوة: انسخ الرابط، وفي Claude اضغط Add ثم Add custom connector والصقه. الرابط سري: أي شخص معه يقدر يقرأ يومياتك')}><div class="line"><${Round} n="check" s=${46} bg="var(--brand)" fg="var(--on)" /><span class="grow"><b>${L('السيرفر مربوط')}</b><small dir="ltr">${new URL(c.link.base).host}</small></span></div>
        <${Act} icon="copy" on=${copy}>${L('انسخ رابط الموصل')}<//><${Act} icon="sparkle" href="https://claude.ai/customize/connectors">${L('افتح موصلات Claude')}<//><${Act} icon="arrows-clockwise" disabled=${c.syncing || !c.online} on=${() => c.sync()}>${c.syncing ? L('نزامن الآن') : L('زامن الآن')}<//>${c.error && html`<p class="line bad">${c.error}</p>`}${c.locked && html`<${Act} icon="link" on=${() => unlock(c.connector)}>${L('اكتب رمزك السري')}<//>`}<${Act} bad on=${leave}>${L('فصل السيرفر')}<//><//>${facts}`
      : html`<form class="sec" onSubmit=${go}><header class="row sp"><h3>${L('اربط سيرفرك مع Claude')}</h3></header>
        <div class="box"><label class="line srv"><span class="stepno">1</span><span class="grow"><small>${L('عنوان سيرفرك')}</small><input class="ltr" type="text" inputmode="url" name="server" autocapitalize="off" autocorrect="off" spellcheck="false" autocomplete="off" value=${address} onInput=${e => setA(e.target.value)} placeholder="luqma.your-name.workers.dev" /></span></label>
        <label class="line srv"><span class="stepno">2</span><span class="grow"><small>${L('رمزك السري')}</small><input class="ltr" type="password" name="code" autocomplete="current-password" value=${secret} onInput=${e => setS(e.target.value)} placeholder="OWNER_CODE" /></span></label></div>
        ${c.error && html`<${Notice} text=${c.error} />`}
        <button class="btn primary" type="submit" disabled=${busy || !address.trim() || !c.online}>${busy ? html`<${Spin} /><span>${L('نتأكد من السيرفر')}</span>` : html`<${Icon} n="link" s=${20} /><span>${L('اربط السيرفر')}</span>`}</button>
        <p class="foot">${c.online ? L('الرمز السري هو اللي حطيته في Cloudflare باسم OWNER_CODE. بعد الربط يطلع لك رابط الموصل، تنسخه وتلصقه في Claude') : L('الربط يحتاج نت')}</p></form>
        <${Section} foot=${L('السيرفر مجاني على حسابك في Cloudflare. بدون الربط كل شي يشتغل ويبقى في جهازك')}><${Act} icon="cloud-check" href=${guide}>${L('ما عندك سيرفر؟ سوّه بالخطوات')}<//><//>
        <${Section} t=${L('عندك جهاز ثاني مربوط؟')}><p class="line mute">${L('الصق رابط الموصل حقه في خانة العنوان، وتطلع نفس اليوميات على الجهازين. ينتقل آخر 7 أيام')}</p><//>${facts}`}
    <${Section} t=${L('الذكاء الاصطناعي داخل التطبيق')} foot=${L('يشغّل سؤال المدرب وقراءة صور الوجبات والملصقات فورًا، بمفتاحك من أي مزود')}><${Go} icon="sparkle" a=${L('مزودو الذكاء الاصطناعي')} b=${AIKeys.active ? titleOf(AIKeys.active) : L('لا يوجد')} on=${() => nav.page(AIView)} /><//><//><//>`;
}

/** Reads a saved copy. Used here and on the first screen of a new install. */
export async function restoreFrom(e, replacing) {
  const f = e.target.files[0]; e.target.value = '';
  if (!f || (replacing && !await ask({ title: L('الاستعادة تستبدل كل بياناتك الحالية'), ok: L('استبدال'), bad: true }))) return;
  try { await app.importAll(await f.text()); app.show(L('رجعت بياناتك')); } catch (x) { tell(x.message); }
}
const saveCopy = async () => save(`luqma-${Day.key()}.json`, await app.exportAll(), 'application/json');

/** Where the public site lives now, and where it lived before. */
export const HOME = 'https://luqma-app.pages.dev', OLD_HOME = 'luqma-71e.pages.dev';
/** Shown at the old address to someone who has a diary there: save the file, open the new address, pick the file. */
export function MovedView({ nav }) {
  const [saved, setSaved] = useState(false);
  return html`<${Page} t=${L('عنوان لقمة الجديد')} nav=${nav}><${Form}>
    <${Section} foot=${L('يومياتك محفوظة في العنوان القديم، وما تنتقل لحالها. انقلها بملف واحد، والقديم يبقى شغال لين تخلص')}><p class="line" dir="ltr"><b>luqma-app.pages.dev</b></p><//>
    <${Section} t=${L('1. احفظ نسخة')} foot=${L('ملف واحد فيه كل شي ما عدا مفاتيح الذكاء الاصطناعي')}><${Act} icon=${saved ? 'check' : 'export'} on=${async () => { if (await saveCopy() !== false) setSaved(true); }}>${saved ? L('انحفظت النسخة') : L('حفظ النسخة')}<//><//>
    <${Section} t=${L('2. افتح العنوان الجديد')} foot=${L('في أول شاشة اضغط «عندي نسخة محفوظة» واختر الملف. وإذا كان لقمة على شاشتك الرئيسية، أضفه من العنوان الجديد قبل ما ترجّع النسخة')}><${Act} icon="globe" href=${HOME}>${L('افتح العنوان الجديد')}<//><//><//><//>`;
}

/** Save a copy, then delete everything from this device. */
function EraseView({ nav }) {
  const [saved, setSaved] = useState(false), [busy, setB] = useState(false), all = k => app.store.all(k), days = new Set(all('entry').map(e => e.date)).size, shots = all('measure').filter(m => m.photo).length;
  const rows = [['fork-knife', L('الأكل المسجل'), L('%@ تسجيل في %@ يوم', Fmt.int(all('entry').length), Fmt.int(days))], ['scales', L('القياسات وصور التقدم'), L('%@ قياس و%@ صورة', Fmt.int(all('measure').length), Fmt.int(shots))], ['book-open', L('وصفاتك ووجباتك وأصنافك'), Fmt.int(all('recipe').length + all('meal').length + all('food').length)], ['link', L('المفاتيح والربط والإعدادات'), null]];
  const erase = async () => {
    if (!await ask({ title: L('ينحذف كل شي من هالجهاز نهائيًا'), body: saved ? L('ترجعه بأي وقت من ملف النسخة اللي حفظته') : L('ما حفظت نسخة. بعد الحذف ما نقدر نرجع شي'), ok: L('حذف نهائي'), bad: true })) return;
    setB(true); const told = await app.eraseAll(); nav.home();
    if (!told) tell(L('انفصل الجوال، بس ما وصلنا للسيرفر عشان نمسح. ينمسح لحاله بعد أسبوع'));
  };
  return html`<${Page} t=${L('حذف بياناتك')} nav=${nav}><${Form}>
    <${Section} t=${L('وش ينحذف')}>${rows.map(([i, a, b]) => html`<${Line} icon=${i} a=${a} sub=${b} />`)}<//>
    <${Section} t=${L('1. احفظ نسخة')} foot=${L('ملف واحد فيه كل شي ما عدا مفاتيح الذكاء الاصطناعي. لقمة تقرأه وترجّع لك بياناتك على أي جهاز')}><${Act} icon=${saved ? 'check' : 'export'} on=${async () => { if (await saveCopy() !== false) setSaved(true); }}>${saved ? L('انحفظت النسخة') : L('حفظ النسخة')}<//><//>
    <${Section} t=${L('2. احذف من الجهاز')} foot=${L('التطبيق نفسه يبقى، ويرجع كأنه جديد')}><${Act} bad icon="trash" disabled=${busy} on=${erase}>${L('حذف نهائي')}<//><//><//><//>`;
}

function DataView({ nav }) {
  const [a, setA] = useState(Day.add(Day.key(), -30)), [b, setB] = useState(Day.key());
  return html`<${Page} t=${L('بياناتك')} nav=${nav}><${Form}>
    <${Section} t=${L('نسخة احتياطية')} foot=${L('ملف واحد فيه كل بياناتك وصور تقدمك، يفتح في لقمة على الويب وعلى الآيفون. المتصفح قد يمسح بيانات المواقع اللي ما تفتحها فترة طويلة، فثبّت التطبيق على الشاشة الرئيسية واحفظ نسخة كل فترة')}><${Act} icon="export" on=${saveCopy}>${L('حفظ النسخة')}<//><label class="line act"><${Icon} n="arrows-clockwise" s=${19} />${L('استعادة من نسخة')}<input type="file" accept=".json,application/json" onChange=${e => restoreFrom(e, true)} /></label><//>
    <${Section} t=${L('تصدير CSV')} foot=${L('جداول تفتح في Excel. للعرض فقط، ما ترجع للتطبيق')}><${When} a=${L('من')} v=${a} on=${setA} max=${b} /><${When} a=${L('إلى')} v=${b} on=${setB} min=${a} />${[L('ملف الأكل'), L('ملف التمارين'), L('ملف القياسات')].map((t, i) => html`<${Act} icon="export" on=${() => save(...app.journal.csv(a, b)[i], 'text/csv')}>${t}<//>`)}<//>
    <${Section}><button class="line act bad" onClick=${() => nav.page(EraseView)}><${Icon} n="trash" s=${19} />${L('حذف بياناتك من الجهاز')}</button><//><//><//>`;
}

function AboutView({ nav }) {
  return html`<${Page} t=${L('عن التطبيق')} nav=${nav}><${Form}><div class="brandhead"><img src="/logo.svg" alt="" width="128" height="128"/><b>${L('يوميات أكلك، لقمة لقمة')}</b></div><${Section} t=${L('مصادر الأغذية')}><${Line} a=${L('%@ صنف محفوظ في الجوال', Fmt.big(app.foods.count))} /><${Act} href="https://fdc.nal.usda.gov">${L('USDA FoodData Central (ملكية عامة)')}<//><${Act} href="https://openfoodfacts.org">${L('Open Food Facts (رخصة ODbL)')}<//><${Line} a=${L('الأطباق المعلّمة «تقديري» محسوبة من وصفات منزلية شائعة، والرقم الفعلي يختلف حسب الطبخ')} /><//>
    <${Section}><${Line} a=${L('لقمة تطبيق شخصي مستقل. الأرقام للمتابعة العامة وليست نصيحة طبية')} /><${Act} href="/licenses.txt">${L('رخص المكتبات المفتوحة')}<//><${Act} href="https://github.com/ji2v111/luqma">GitHub<//><//><//><//>`;
}
