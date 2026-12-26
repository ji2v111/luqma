// Building the weekly plan: which meals, how the day is divided, what is left out, which kitchens, and picking another recipe by hand.
import { html, useState, Icon, Plate, Round, Num, Btn, Chips, Toggle, Stepper, Empty, Rise, Page, Rows, cx, buzz, forward } from './ui.js';
import { L, tr, fold, Fmt, Day } from './core.js';
import { Planner, PlanRules, planDefaults, SOUP, SALAD, SWEET, DRINK } from './logic.js';
import { app, Prefs, refresh } from './state.js';

/** The choices, kept on this device. The first version had two switches; they carry over. */
export const planOptions = () => ({ ...planDefaults(), ...(Prefs.get('planVeg') && { out: [...PlanRules.meats] }), ...(Prefs.get('planQuick') && { minutes: 30 }), ...Prefs.get('planOptions', {}) });
const FACE = ['شكشوكة', 'كبسة لحم', 'سلمون مطبوخ'], TONE = ['var(--carbs)', 'var(--brand)', 'var(--water)', 'var(--protein)'];
const KINDS = [SOUP, SALAD, SWEET, DRINK];
const foodName = id => { const g = PlanRules.foods.find(x => x.id === id); return tr(g ? g.name : id); };
const times = x => Fmt.num(Math.round(x * 4) / 4, 2);

/** What dividing the day this way means for the person, in one line. */
export function splitNote(slots) {
  const big = slots.filter(s => s.meal < 3).sort((a, b) => b.times - a.times)[0], meals = new Set(slots.map(s => s.meal === 3 ? 's' : s.meal)).size;
  if (!big || big.times < 1.2) return null;
  const how = L('أكل يومك كامل صار على %@، فكل وجبة تقريبًا قد نصيب %@ شخص من الوجبة المعتادة', meals === 1 ? L('وجبة وحدة') : meals === 2 ? L('وجبتين') : L('%@ وجبات', meals), times(big.times));
  return [how, L('بدل ما نكبّر صحن واحد نضيف جنبه طبق أو طبقين، والبروتين يتوزع بنفس النسبة')];
}
/** The day as one bar, each meal as wide as its share. */
const Split = ({ slots, goal, o, set }) => html`<div class="split"><div class="splitbar" aria-hidden="true">${slots.map((s, i) => html`<i key=${s.meal + '-' + i} style=${{ flexGrow: s.share, background: TONE[s.meal] }}></i>`)}</div>
  ${[...new Set(slots.map(s => s.meal))].map(m => { const all = slots.filter(s => s.meal === m), share = all.reduce((t, s) => t + s.share, 0); return html`<div class="splitrow" key=${m}><i style=${{ background: TONE[m] }}></i><span class="grow"><b>${app.mealName(m)}${all.length > 1 ? ' × ' + all.length : ''}</b><small class="mute"><${Num} v=${goal.calories * share} f=${app.energy} /> ${app.energyUnit}</small><small class="mute">${L('بروتين %@ غ', Fmt.int(goal.protein * share))}</small></span>
    ${m < 3 ? html`<span class="mini" role="radiogroup" aria-label=${L('حجم %@', app.mealName(m))}>${[[0.7, L('خفيفة')], [1, L('عادية')], [1.35, L('كبيرة')]].map(([v, t]) => html`<button role="radio" aria-checked=${(o.sizes[m] ?? 1) === v} class=${(o.sizes[m] ?? 1) === v ? 'on' : ''} onClick=${() => { buzz(); set({ sizes: { ...o.sizes, [m]: v } }); }}>${t}</button>`)}</span>` : html`<b class="mute">${Math.round(share * 100)}%</b>`}</div>`; })}</div>`;

function Kitchens({ o, set }) {
  const [open, setOpen] = useState(null), on = new Set(o.kitchens), count = k => app.catalog.reduce((n, c) => n + c.kitchens.includes(k), 0);
  const put = (list, add) => { buzz(); const n = new Set(on); list.forEach(k => (add ? n.add(k) : n.delete(k))); set({ kitchens: [...n] }); };
  const state = list => { const n = list.filter(k => on.has(k)).length; return n === 0 ? '' : n === list.length ? 'on' : 'some'; };
  const box = (list, name, cls) => { const s = state(list); return html`<button class=${cx('check', s, cls)} role="checkbox" aria-checked=${s === 'some' ? 'mixed' : s === 'on'} aria-label=${name} onClick=${() => put(list, s !== 'on')}><${Icon} n=${s === 'some' ? 'minus' : 'check'} s=${15} /></button>`; };
  return html`<div class="card kgroups"><button class=${cx('kall', !on.size && 'on')} aria-pressed=${!on.size} onClick=${() => { buzz(); set({ kitchens: [] }); }}><${Round} n="globe-hemisphere" s=${42} bg=${on.size ? 'var(--soft)' : 'color-mix(in srgb,var(--on) 18%,transparent)'} fg=${on.size ? 'var(--brand)' : 'var(--on)'} /><b class="grow">${L('كل المطابخ')}</b><span>${!on.size && html`<${Icon} n="check" s=${19} />`}</span></button>
    ${PlanRules.kitchens.map(g => { const all = g.parts.flatMap(p => p.kitchens), n = all.filter(k => on.has(k)).length, up = open === g.name; return html`<div class=${cx('kgroup', up && 'open')} key=${g.name}><div class="row">${box(all, tr(g.name))}<button class="grow row" aria-expanded=${up} onClick=${() => { buzz(); setOpen(up ? null : g.name); }}><b class="grow">${tr(g.name)}</b><span class="mute s">${n ? L('%@ من %@', n, all.length) : L('%@ مطبخ', all.length)}</span><span class="turn"><${Icon} n="caret-down" s=${16} /></span></button></div>
      <div class="fold"><div>${g.parts.map(p => html`<div class="kpart" key=${p.name}>${g.parts.length > 1 && html`<div class="row">${box(p.kitchens, tr(p.name), 'small')}<b>${tr(p.name)}</b></div>`}<div class="wrapchips">${p.kitchens.map(k => html`<button key=${k} class=${cx('chip', on.has(k) && 'on')} aria-pressed=${on.has(k)} tabindex=${up ? 0 : -1} onClick=${() => put([k], !on.has(k))}>${tr(k)} <small>${count(k)}</small></button>`)}</div></div>`)}</div></div></div>`; })}</div>`;
}

function Without({ o, set }) {
  const [text, setText] = useState(''), q = fold(text), names = [...new Set(app.catalog.flatMap(c => c.recipe.ingredients.map(p => p.food.name)))];
  const all = PlanRules.meats.every(m => o.out.includes(m)), flip = ids => { buzz(); const have = ids.every(x => o.out.includes(x)); set({ out: have ? o.out.filter(x => !ids.includes(x)) : [...new Set([...o.out, ...ids])] }); };
  const own = o.out.filter(x => !PlanRules.foods.some(g => g.id === x));
  const found = q ? names.filter(n => !o.out.includes(n) && (fold(n).includes(q) || fold(tr(n)).includes(q))).sort((a, b) => a.length - b.length).slice(0, 8) : [];
  return html`<div class="card"><b>${L('أكثر الأشياء اللي يشيلونها الناس')}</b><div class="wrapchips"><button class=${cx('chip no', all && 'on')} aria-pressed=${all} onClick=${() => flip(PlanRules.meats)}><${Icon} n=${all ? 'x' : 'minus'} s=${14} />${L('كل اللحوم')}</button>
      ${PlanRules.foods.map(g => html`<button key=${g.id} class=${cx('chip no', o.out.includes(g.id) && 'on')} aria-pressed=${o.out.includes(g.id)} onClick=${() => flip([g.id])}><${Icon} n=${o.out.includes(g.id) ? 'x' : 'minus'} s=${14} />${tr(g.name)}</button>`)}</div>
    <label class="search inset"><${Icon} n="magnifying-glass" s=${19} /><input dir="auto" autocomplete="off" placeholder=${L('شيل صنف ثاني، مثل: زبيب')} value=${text} onInput=${e => setText(e.target.value)} />${text && html`<button aria-label=${L('مسح')} onClick=${() => setText('')}><${Icon} n="x" s=${17} /></button>`}</label>
    ${q && (found.length ? html`<div class="wrapchips">${found.map(n => html`<button key=${n} class="chip no" onClick=${() => { flip([n]); setText(''); }}><${Icon} n="minus" s=${14} />${tr(n)}</button>`)}</div>` : html`<p class="mute s">${L('ما فيه وصفة عندنا تستخدم «%@»', text.trim())}</p>`)}
    ${own.length > 0 && html`<div class="wrapchips">${own.map(n => html`<button key=${n} class="chip no on" aria-label=${L('رجّع %@', tr(n))} onClick=${() => flip([n])}><${Icon} n="x" s=${14} />${tr(n)}</button>`)}</div>`}
    ${o.out.length > 0 && html`<p class="mute xs">${L('نستبعد حسب مكونات الوصفة المكتوبة. إذا عندك حساسية راجع المكونات بنفسك')}</p>`}</div>`;
}

const Part = ({ i, t, sub, children }) => html`<${Rise} i=${i} cls="stack8 part"><div><h2>${t}</h2>${sub && html`<p class="mute s">${sub}</p>`}</div>${children}<//>`;
export function PlanBuilder({ nav, make }) {
  const [o, put] = useState(planOptions), set = x => { const n = { ...o, ...x }; put(n); Prefs.set('planOptions', n); refresh(); };
  const slots = Planner.slots(o), goal = app.journal.goal(Day.key()).base, ok = Planner.allowed(app.catalog, o), note = splitNote(slots);
  const need = [...new Set(slots.map(s => s.meal))], pool = m => ok.filter(c => c.tags.includes(Planner.kindOf(m))).length, none = need.filter(m => !pool(m)), few = need.filter(m => pool(m) > 0 && pool(m) < 4);
  const names = l => l.map(m => app.mealName(m)).join(L(' و'));
  const flipMeal = m => { buzz(); const n = o.meals.includes(m) ? o.meals.filter(x => x !== m) : [...o.meals, m]; if (n.length) set({ meals: n.sort() }); };
  return html`<${Page} t=${L('ابنِ خطتك')} nav=${nav} cls="builder" foot=${html`<p class=${cx('center s', none.length ? 'bad' : 'mute')} role="status">${none.length ? L('ما فيه وصفات لـ%@ بهالاختيارات. زد المطابخ أو قلل المحظورات', names(none)) : few.length ? L('خيارات %@ قليلة، فبتتكرر الوصفات', names(few)) : html`<${Num} v=${ok.length} f=${n => L('%@ وصفة تناسب اختياراتك', Fmt.int(n))} />`}</p><${Btn} icon="sparkle" disabled=${none.length > 0} onClick=${() => make(o, nav.close)}>${L('أنشئ خطة %@ أيام', o.days)}<//>`}>
    <${Part} i=${0} t=${L('وش وجبات يومك؟')} sub=${L('اختر اللي تاكلها فعلًا، ونوزع سعراتك وبروتينك عليها')}><div class="ways">${[0, 1, 2].map(m => html`<button key=${m} class=${cx('way mealway', o.meals.includes(m) && 'on')} aria-pressed=${o.meals.includes(m)} onClick=${() => flipMeal(m)}><${Plate} food=${app.foods.named(FACE[m])} s=${68} /><b>${app.mealName(m)}</b></button>`)}</div>
      <div class="card"><${Stepper} a=${L('سناك')} b=${o.snacks ? null : L('بدون سناك')} v=${o.snacks} min=${0} max=${3} step=${1} on=${v => set({ snacks: v })} /><${Split} slots=${slots} goal=${goal} o=${o} set=${set} />
        ${note && html`<div class="splitnote"><${Icon} n="info" s=${19} /><span><b>${note[0]}</b><small>${note[1]}</small></span></div>`}</div><//>
    <${Part} i=${1} t=${L('وش ما تاكل؟')} sub=${L('أي وصفة فيها شي تشيله ما تدخل خطتك')}><${Without} o=${o} set=${set} /><//>
    <${Part} i=${2} t=${L('من أي مطابخ؟')} sub=${L('اختر مجموعة كاملة أو افتحها واختر منها')}><${Kitchens} o=${o} set=${set} /><//>
    <${Part} i=${3} t=${L('أنواع الأكل')} sub=${L('اضغط على النوع اللي ما تبيه')}><div class="wrapchips">${KINDS.map(k => html`<button key=${k} class=${cx('chip', !o.skip.includes(k) && 'on')} aria-pressed=${!o.skip.includes(k)} onClick=${() => { buzz(); set({ skip: o.skip.includes(k) ? o.skip.filter(x => x !== k) : [...o.skip, k] }); }}>${tr(k)}</button>`)}</div><//>
    <${Part} i=${4} t=${L('وقت الطبخ')}><${Chips} items=${[[0, L('أي وقت')], [15, L('لين 15 دقيقة')], [30, L('لين 30 دقيقة')], [60, L('لين ساعة')]]} pick=${o.minutes} on=${v => set({ minutes: v })} /><//>
    <${Part} i=${5} t=${L('كم يوم؟')}><${Chips} items=${[1, 3, 5, 7, 14].map(n => [n, n === 1 ? L('يوم واحد') : n > 10 ? L('%@ يوم', n) : L('%@ أيام', n)])} pick=${o.days} on=${v => set({ days: v })} />
      <div class="card"><${Toggle} a=${L('اطبخ مرة وكل يومين')} sub=${L('غداك وعشاك يتكررون في اليوم اللي بعده')} v=${o.cookTwice} on=${v => set({ cookTwice: v })} /><${Toggle} a=${L('ركّز على البروتين')} sub=${L('نقدّم الوصفات اللي توصلك لهدف البروتين')} v=${o.moreProtein} on=${v => set({ moreProtein: v })} /></div><//><//>`;
}

/** Another recipe for a place in the plan: the closest first, or any other by search. */
export function PlanPick({ nav, t, meal, calories, protein, side = false, not, on }) {
  const [text, setText] = useState(''), [beside, setBeside] = useState(side), [shown, setShown] = useState(20), q = fold(text), o = planOptions();
  const list = q ? app.catalog.filter(c => fold(c.recipe.name).includes(q) || fold(tr(c.recipe.name)).includes(q) || c.recipe.ingredients.some(p => fold(tr(p.food.name)).includes(q))) : Planner.options(meal, beside ? Math.min(calories, 250) : calories, protein, app.catalog, o, beside).filter(c => c.id !== not);
  return html`<${Page} t=${t} nav=${nav} cls="stack pickpage"><label class="search"><${Icon} n="magnifying-glass" s=${20} /><input dir="auto" autocomplete="off" placeholder=${L('ابحث في كل الوصفات')} value=${text} onInput=${e => { setText(e.target.value); setShown(20); }} /></label>
    ${!q && html`<${Chips} items=${[[false, L('طبق أساسي')], [true, L('شي جنبه')]]} pick=${beside} on=${setBeside} />`}
    ${list.length ? html`<${Rows} items=${list.slice(0, shown)} row=${c => { const n = Planner.servings(c, beside ? Math.min(calories, 250) : calories); return html`<button class="food pickrow" onClick=${() => { buzz(14); on(c, beside || meal > 3 ? 1 : n); nav.close(); }}><${Plate} food=${c.food} s=${54} /><span class="grow"><b class="two">${tr(c.recipe.name)}</b><span class="mute s">${[tr(c.kitchen), L('%@ دقيقة', c.minutes), L('بروتين %@ غ', Fmt.int(c.per.protein * n))].join(L('، '))}</span></span><strong>${app.energy(c.per.calories * n)}</strong></button>`; }} />
      ${list.length > shown && html`<${Btn} cls="soft" onClick=${() => setShown(shown + 20)}>${L('عرض المزيد (%@)', list.length - shown)}<//>`}` : html`<${Empty} card icon="fork-knife" t=${L('ما لقينا وصفة')} text=${L('جرّب اسمًا ثانيًا أو نوعًا ثانيًا')} />`}<//>`;
}
