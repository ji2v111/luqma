import { html, useState, useEffect, useRef, Icon, Round, Sky, Num, Waves, Heading, Rows, Btn, Swipe, Empty, Form, Section, Line, Act, Field, NumberField, Select, Segments, Ruler, RulerField, When, Chips, Page, Top, menu, ask, cx, when, clock, dayTitle, forward, localStamp, useShown, still, buzz } from './ui.js';
import { L, tr, Fmt, Day, fold, newID, Goal, toRef, fromRef, fastHours } from './core.js';
import { CARDIO, STRENGTH } from './data.js';
import { app, Nav, Prefs, refresh } from './state.js';

export function WaterView({ nav }) {
  const [custom, setC] = useState(200), s = app.summary(), goal = Math.max(app.settings.waterGoalMl, 1), level = Math.min(s.log.waterMl / goal, 1) * 0.86 + 0.04, deep = level > 0.55;
  const add = v => { buzz(14); app.change(null, j => j.updateLog(app.day, { waterMl: Math.max(0, s.log.waterMl + v) })); };
  return html`<div class=${cx('waterpage', deep && 'deep')}><${Waves} level=${level} cls="big" /><${Top} t=${L('الماء')} nav=${nav} />
    <div class="scroll"><div class="sea"><strong><${Num} v=${s.log.waterMl} /></strong><span>${L('من %@ مل', Fmt.big(goal))}</span></div>
      <div class="cups">${[app.settings.cupMl, 330, 500, 1000].map(v => html`<button onClick=${() => add(v)}>+ ${Fmt.big(v)} ${L('مل')}</button>`)}</div>
      <div class="row"><div class="box grow round"><${NumberField} a=${L('كمية أخرى')} v=${custom} on=${setC} unit=${L('مل')} /></div><button class="plus" disabled=${!(custom > 0)} aria-label=${L('أضف الكمية')} onClick=${() => add(custom)}><${Round} n="plus" s=${56} bg="#fff" fg="#0A5C8C" /></button></div>
      <button class="reset" style=${{ visibility: s.log.waterMl > 0 ? 'visible' : 'hidden' }} onClick=${() => add(-s.log.waterMl)}>${L('تصفير ماء اليوم')}</button></div></div>`;
}

const met = n => CARDIO.find(c => c[0] === n)?.[1];
const ExLine = ({ t, sub, icon = 'person-simple-run', on }) => html`<button class="linkrow" onClick=${on}><${Round} n=${icon} s=${38} bg="color-mix(in srgb,var(--protein) 13%,transparent)" fg="var(--protein)" /><b class="grow">${tr(t)}</b>${sub && html`<span class="mute s">${sub}</span>`}<span class="mute"><${Icon} n=${forward()} s=${14} /></span></button>`;
/** How long it took and what it burned, or its sets. */
const doing = e => (e.isCardio ? L('%@ دقيقة', Fmt.int(e.minutes)) + (e.calories > 0 ? L('، ') + `${app.energy(e.calories)} ${app.energyUnit}` : '') : `${e.sets} × ${e.reps}` + (e.weightKg > 0 ? L('، ') + app.weight(e.weightKg) : ''));
/** An exercise that can be changed by tapping it and deleted by its own button. */
export const ExerciseRow = ({ e, open, drop, up, down }) => html`<div class="exrow"><button class="main" aria-label=${L('عدّل %@', tr(e.name))} onClick=${open}><${Round} n="person-simple-run" s=${42} bg="color-mix(in srgb,var(--protein) 13%,transparent)" fg="var(--protein)" /><span class="grow"><b class="two">${tr(e.name)}</b><span class="amt"><span class="one">${doing(e)}</span><${Icon} n="note-pencil" s=${15} /></span></span></button>
  ${(up || down) && html`<span class="order"><button disabled=${!up} aria-label=${L('ارفع %@', tr(e.name))} onClick=${() => { buzz(); up(); }}><${Icon} n="caret-up" s=${15} /></button><button disabled=${!down} aria-label=${L('نزّل %@', tr(e.name))} onClick=${() => { buzz(); down(); }}><${Icon} n="caret-down" s=${15} /></button></span>`}
  <button class="bin" aria-label=${L('احذف %@', tr(e.name))} onClick=${() => { buzz(14); drop(); }}><${Icon} n="trash" s=${19} /></button></div>`;
export const dropExercise = e => app.remove('exercise', [e], L('انحذف %@', tr(e.name)));
export const DayExercises = ({ nav, list }) => list.map(e => html`<div class="r" key=${e.id}><${ExerciseRow} e=${e} open=${() => (nav.kind === 'page' ? nav.sheet : nav.page)(ExerciseForm, { e, old: true })} drop=${() => dropExercise(e)} /></div>`);

/** Finds an exercise and logs it. With `pick` it is handed over instead, for a routine. */
export function ExerciseView({ nav, pick }) {
  const [tab, setTab] = useState(0), [text, setText] = useState(''), ok = s => !text || fold(s).includes(fold(text)) || fold(tr(s)).includes(fold(text)), cardio = tab === 0, today = app.summary().exercises;
  const open = e => nav.page(ExerciseForm, { e, done: nav.close, give: pick });
  const fresh = name => open({ name, isCardio: cardio, minutes: cardio ? 30 : 0, calories: 0, sets: cardio ? 0 : 3, reps: cardio ? 0 : 10, weightKg: 0 });
  const hidden = Prefs.get('exHidden', []), hide = e => { Prefs.set('exHidden', [...hidden, e.name]); app.show(L('ما عاد يطلع في آخر تمارينك'), () => { Prefs.set('exHidden', hidden); app.toast = null; refresh(); }); };
  const lists = () => {
    const seen = new Set(hidden), recent = app.store.all('exercise').reverse().filter(e => e.isCardio === cardio && !seen.has(e.name) && seen.add(e.name)).slice(0, 6);
    return html`${!text && recent.length > 0 && html`<${Heading} t=${L('آخر تمارينك')} /><${Rows} items=${recent} row=${e => html`<div class="exrow"><${ExLine} t=${e.name} sub=${cardio ? L('%@ دقيقة', Fmt.int(e.minutes)) : `${e.sets} × ${e.reps}`} on=${() => open(e)} /><button class="bin quiet" aria-label=${L('شيل %@ من آخر تمارينك', tr(e.name))} onClick=${() => { buzz(); hide(e); }}><${Icon} n="x" s=${15} /></button></div>`} />`}
      <${Heading} t=${L('كل التمارين')} /><div class="rows"><${ExLine} t=${L('تمرين مخصص')} icon="plus" on=${() => fresh(text)} /></div>
      <${Rows} items=${(cardio ? CARDIO.map(c => c[0]) : STRENGTH).filter(ok)} id=${n => n} row=${n => html`<${ExLine} t=${n} on=${() => fresh(n)} />`} />`;
  };
  const log = r => { if (app.change(L('انضاف ليومك: %@', r.name), j => r.exercises.forEach(e => j.store.save('exercise', { ...e, id: newID(), date: app.day })))) nav.close(); };
  const routines = () => {
    const list = app.store.all('routine').filter(r => ok(r.name)), edit = r => nav.page(RoutineEditor, { r });
    return html`${!list.length ? html`<${Empty} card icon="list" t=${L('ما عندك جداول')} text=${L('الجدول مجموعة تمارين تسجلها كلها بضغطة. سوّ واحد جديد، أو احفظ تمارين يومك')} />`
      : list.map((r, i) => html`<section class="card routine rise" key=${r.id} style=${{ animationDelay: i * 45 + 'ms' }}><div class="row"><button class="grow" onClick=${() => edit(r)}><b class="two">${r.name}</b><span class="mute s">${sizeOf(r.exercises)}</span></button><button class="bin edit" aria-label=${L('عدّل %@', r.name)} onClick=${() => edit(r)}><${Icon} n="note-pencil" s=${20} /></button><button class="bin" aria-label=${L('احذف %@', r.name)} onClick=${() => { buzz(14); app.remove('routine', [r], L('انحذف %@', r.name)); }}><${Icon} n="trash" s=${19} /></button></div>
          <div class="tags">${r.exercises.map((e, k) => html`<span key=${k}>${tr(e.name)}</span>`)}</div><${Btn} cls="soft" icon="plus" onClick=${() => log(r)}>${L('سجّله كله')}<//></section>`)}
      <${Btn} cls=${list.length ? 'soft' : 'primary'} icon="plus" onClick=${() => edit()}>${L('جدول جديد')}<//>
      ${today.length > 0 && html`<${Btn} cls="soft" onClick=${() => edit({ name: L('جدول %@', when(Day.date(app.day), { weekday: 'long' })), exercises: today })}>${L('احفظ تمارين اليوم كجدول')}<//>`}`;
  };
  return html`<${Page} t=${pick ? L('اختر تمرينًا') : L('تسجيل تمرين')} nav=${nav}><div class="stack pad"><label class="search"><${Icon} n="magnifying-glass" s=${20} /><input dir="auto" autocomplete="off" placeholder=${L('ابحث عن تمرين')} value=${text} onInput=${e => setText(e.target.value)} /></label>
    ${!pick && !text && today.length > 0 && html`<${Heading} t=${L('تمارين %@', dayTitle(app.day))} /><div class="rows"><${DayExercises} nav=${nav} list=${today} /></div>`}
    <${Chips} items=${[[0, L('كارديو')], [1, L('مقاومة')], !pick && [2, L('جداولي')]].filter(Boolean)} pick=${tab} on=${setTab} />${tab < 2 ? lists() : routines()}</div><//>`;
}
const sizeOf = l => { const min = l.reduce((t, e) => t + e.minutes, 0); return L('التمارين: %@', l.length) + (min > 0 ? L('، ') + L('%@ دقيقة', Fmt.int(min)) : ''); };

/** A set of exercises that is logged together: its name, what is in it, and their order. */
export function RoutineEditor({ nav, r }) {
  const [name, setName] = useState(r?.name ?? ''), [list, set] = useState(() => (r?.exercises ?? []).map(e => ({ ...e, id: newID() }))), put = (i, e) => set(l => l.map((x, k) => (k === i ? e : x))), swap = (i, k) => set(l => { const n = [...l]; [n[i], n[k]] = [n[k], n[i]]; return n; });
  const save = () => { if (app.change(L('انحفظ الجدول'), j => j.store.save('routine', { id: r?.id ?? newID(), name: name.trim(), exercises: list }))) nav.close(); };
  return html`<${Page} t=${r?.id ? L('تعديل الجدول') : L('جدول جديد')} nav=${nav} foot=${html`<${Btn} disabled=${!name.trim() || !list.length} onClick=${save}>${L('احفظ الجدول')}<//>`}><div class="stack pad">
    <input class="pillinput name" dir="auto" maxlength="60" placeholder=${L('اسم الجدول، مثل: يوم الصدر')} aria-label=${L('اسم الجدول')} value=${name} onInput=${x => setName(x.target.value)} />
    <${Heading} t=${list.length ? sizeOf(list) : L('تمارين الجدول')} />
    ${!list.length ? html`<${Empty} card icon="person-simple-run" t=${L('الجدول فاضي')} text=${L('أضف تمارينك بالترتيب اللي تلعبها فيه')} />` : html`<div class="rows">${list.map((e, i) => html`<div class="r" key=${e.id}><${ExerciseRow} e=${e} open=${() => nav.page(ExerciseForm, { e, old: true, give: x => put(i, { ...x, id: e.id }), drop: () => set(l => l.filter(x => x.id !== e.id)) })} drop=${() => set(l => l.filter(x => x.id !== e.id))} up=${i > 0 && (() => swap(i, i - 1))} down=${i < list.length - 1 && (() => swap(i, i + 1))} /></div>`)}</div>`}
    <${Btn} cls="soft" icon="plus" onClick=${() => nav.page(ExerciseView, { pick: e => set(l => [...l, { ...e, id: newID() }]) })}>${L('أضف تمرين')}<//>
    ${r?.id && html`<button class="btn danger" onClick=${() => { app.remove('routine', [r], L('انحذف %@', r.name)); nav.close(); }}><${Icon} n="trash" s=${19} /><span>${L('احذف الجدول')}</span></button>`}</div><//>`;
}
/** `old` is an exercise that is there already: saving changes it, and it can be deleted. `give` hands the result over instead of logging it. */
export function ExerciseForm({ nav, e, done, old, give, drop }) {
  const m = met(e.name), burn = min => Math.round(Goal.exercise(m, app.journal.weight(app.day), min)), pounds = app.settings.usePounds;
  const [name, setName] = useState(tr(e.name)), [min, setMin] = useState(e.minutes || 30), [cal, setCal] = useState(e.calories || (m ? burn(e.minutes || 30) : 0)), [sets, setS] = useState(Math.max(e.sets, 1)), [reps, setR] = useState(Math.max(e.reps, 1)), [load, setL] = useState(app.weightValue(e.weightKg));
  const mini = (t, v, on, min, max, step, u = '') => html`<section class="card"><header class="row sp"><b>${t}</b><strong class="brand big">${Fmt.num(v)} ${u}</strong></header><${Ruler} v=${v} on=${on} min=${min} max=${max} step=${step} major=${5} gap=${14} h=${66} label=${t} unit=${u} /></section>`;
  const save = () => {
    const c = e.isCardio, x = { id: old ? e.id : newID(), date: old ? e.date : app.day, name: name === tr(e.name) ? e.name : name.trim(), isCardio: c, minutes: c ? min : 0, calories: c ? cal : 0, sets: c ? 0 : sets, reps: c ? 0 : reps, weightKg: c ? 0 : app.kilograms(load) };
    if (give) give(x); else { Prefs.set('exHidden', Prefs.get('exHidden', []).filter(n => n !== x.name)); if (!app.change(old ? L('انحفظ التعديل') : L('انحفظ التمرين'), j => j.store.save('exercise', x))) return; }
    nav.close(); done?.();
  };
  return html`<${Page} t=${old ? L('تعديل التمرين') : e.isCardio ? L('كارديو') : L('مقاومة')} nav=${nav} foot=${html`<${Btn} disabled=${!name.trim()} onClick=${save}>${old ? L('احفظ التعديل') : give ? L('أضفه للجدول') : L('احفظ التمرين')}<//>`}><div class="stack pad">
    <input class="pillinput name" dir="auto" placeholder=${L('اسم التمرين')} aria-label=${L('اسم التمرين')} value=${name} onInput=${x => setName(x.target.value)} />
    ${e.isCardio ? html`<${RulerField} v=${min} on=${v => { setMin(v); if (m) setCal(burn(v)); }} min=${1} max=${600} step=${1} places=${0} unit=${L('دقيقة')} label=${L('المدة')} /><div class="box"><${NumberField} a=${L('السعرات المحروقة')} v=${cal} on=${setCal} unit=${L('سعرة')} /></div>${m && html`<p class="mute s">${L('السعرات محسوبة من وزنك والمدة، وتقدر تعدلها حسب جهازك')}</p>`}`
      : html`${mini(L('المجموعات'), sets, setS, 1, 30, 1)}${mini(L('التكرارات'), reps, setR, 1, 200, 1)}${mini(L('الوزن'), load, setL, 0, 500, pounds ? 5 : 2.5, app.weightUnit)}<p class="mute s">${L('تمارين المقاومة ما تزيد هدف السعرات')}</p>`}
    ${old && html`<button class="btn danger" onClick=${() => { buzz(14); nav.close(); drop ? drop() : dropExercise(e); }}><${Icon} n="trash" s=${19} /><span>${L('احذف التمرين')}</span></button>`}</div><//>`;
}

// ── Fasting ──
/** Redraws every `ms` while on screen. */
function useTick(ms) { const [, set] = useState(0); useEffect(() => { const t = setInterval(() => { if (!document.hidden) set(n => n + 1); }, ms); return () => clearInterval(t); }, [ms]); }
function FastRing({ f, s, w }) {
  const on = useShown(), v = Math.min(Math.max(on ? f : 0, 0.001), 1), r = (s - w * 1.5) / 2;
  return html`<div class="fastring" style=${{ width: s + 'px', height: s + 'px', '--v': v * 360 + 'deg', '--r': -r + 'px', '--w': w + 'px' }} aria-hidden="true"><i></i><b></b><em></em><u></u></div>`;
}
export function FastingCard() {
  useTick(60000);
  const f = app.journal.activeFast(), h = f ? fastHours(f) : 0;
  return html`<button class="fastcard" onClick=${() => Nav.open(FastingView, {}, 'full')}><${FastRing} f=${f ? h / Math.max(f.goalHours, 1) : 0} s=${64} w=${8} /><span class="grow"><b>${L('الصيام المتقطع')}</b><span>${f ? L('صايم من %@ ساعة، الهدف %@', Fmt.num(h), Fmt.num(f.goalHours)) : L('ما فيه صيام شغال')}</span></span><${Icon} n=${forward()} s=${16} /></button>`;
}
export function FastingView({ nav }) {
  useTick(1000);
  const f = app.journal.activeFast(), past = app.store.all('fast').filter(x => x.end != null).sort((a, b) => b.start - a.start), goal = f?.goalHours ?? app.settings.fastingHours, secs = f ? Math.floor(fastHours(f) * 3600) : 0, left = Math.max(0, goal * 3600 - secs), two = n => String(n).padStart(2, '0');
  const save = x => app.change(null, j => j.store.save('fast', x)), end = f && fromRef(f.start + f.goalHours * 3600);
  const edit = async () => { const v = await ask({ title: L('بداية الصيام'), input: localStamp(fromRef(f.start)), type: 'datetime-local', ok: L('تم') }), d = v && new Date(v); if (d && d <= new Date()) save({ ...f, start: toRef(d) }); };
  const box = (t, d) => html`<span class="mute s">${t}</span><strong>${clock(d)}</strong><span class="mute xs">${dayTitle(Day.key(d))}</span>`, reached = x => fastHours(x) >= x.goalHours;
  const last = past.slice(0, 7).reverse(), top = Math.max(1, ...last.map(x => fastHours(x)));
  return html`<div class="fasting dark"><${Sky} hour=${23} /><${Top} t=${L('الصيام المتقطع')} nav=${nav} /><div class="scroll body"><div class="stack pad">
    <div class="fastclock"><${FastRing} f=${secs / 3600 / Math.max(goal, 1)} s=${300} w=${22} /><div><span>${f ? L('صايم من') : L('جاهز تبدأ؟')}</span><strong dir="ltr">${f ? `${Math.floor(secs / 3600)}:${two(Math.floor(secs / 60) % 60)}:${two(secs % 60)}` : `${Fmt.int(goal)}:${Fmt.int(24 - goal)}`}</strong><b>${!f ? L('%@ ساعة صيام', Fmt.int(goal)) : left === 0 ? L('وصلت هدفك') : L('باقي %@ س و%@ د', Math.floor(left / 3600), Math.floor(left / 60) % 60)}</b></div></div>
    ${f ? html`<div class="row pair"><button class="card col" onClick=${edit}>${box(L('البداية، اضغط للتعديل'), fromRef(f.start))}</button><div class="card col">${box(L('النهاية'), end)}</div></div><${Btn} onClick=${() => save({ ...f, end: toRef() })}>${L('إنهاء الصيام')}<//>`
      : html`<${Chips} items=${[12, 14, 16, 18, 20].map(h => [h, `${h}:${24 - h}`])} pick=${goal} on=${v => app.set({ fastingHours: v })} /><${Btn} onClick=${() => app.change(null, j => { j.store.save('fast', { id: newID(), start: toRef(), goalHours: goal }); j.setSettings({ showFasting: true }); })}>${L('ابدأ الصيام الآن')}<//><p class="mute s">${L('الصيام ما يناسب الحوامل والمرضعات ومرضى السكري ومن عنده اضطراب أكل إلا بعد استشارة الطبيب')}</p>`}
    ${past.length > 0 && html`<section class="card"><header class="row sp"><b>${L('آخر %@ مرات', last.length)}</b><span class="mute s">${L('%@ وصلت الهدف', last.filter(reached).length)}</span></header><div class="fastbars">${last.map(x => html`<i class=${reached(x) ? 'on' : ''} style=${{ height: Math.max(8, 62 * fastHours(x) / top) + 'px' }}></i>`)}</div></section>
      <${Rows} items=${past.slice(0, 30)} row=${x => html`<${Swipe} on=${() => app.change(null, j => j.store.delete('fast', x.id))}><div class="row sp pady"><span>${when(fromRef(x.start), { weekday: 'long', day: 'numeric', month: 'long' })}</span><b class=${reached(x) ? 'brand' : 'mute'}>${L('%@ ساعة', Fmt.num(fastHours(x)))}</b></div><//>`} />`}</div></div></div>`;
}

// ── GLP-1 ── stays on the device, never synced
const doseTime = d => when(fromRef(d.at), { day: 'numeric', month: 'long', hour: 'numeric', minute: '2-digit' });
export function GLP1Card() {
  const d = app.store.all('dose').sort((a, b) => b.at - a.at)[0];
  return html`<button class="card row wide" onClick=${() => Nav.open(GLP1View)}><${Round} n="syringe" s=${48} /><span class="grow"><b>${L('إبر GLP-1')}</b><span class="mute s">${d ? `${d.medication} ${d.amount}${L('، ')}${when(fromRef(d.at), { weekday: 'long', day: 'numeric', month: 'long' })}` : L('ما سجلت جرعات')}</span></span><span class="mute"><${Icon} n=${forward()} s=${16} /></span></button>`;
}
export function GLP1View({ nav }) {
  const doses = app.store.all('dose').sort((a, b) => b.at - a.at), l = doses[0], sym = app.store.between('symptom', Day.add(Day.key(), -30), Day.key()).reverse(), level = i => ['', L('خفيف'), L('متوسط'), L('شديد')][i];
  const [med, setMed] = useState(l?.medication ?? ''), [amt, setAmt] = useState(l?.amount ?? ''), [site, setSite] = useState(l?.site ?? 'البطن'), [at, setAt] = useState(localStamp(new Date())), [name, setName] = useState('غثيان'), [sev, setSev] = useState(1), names = a => a.map(x => [x, tr(x)]);
  return html`<${Page} t=${L('متابعة GLP-1')} nav=${nav}><${Form}>
    <${Section} foot=${L('للتسجيل فقط. التطبيق ما يتحقق من الدواء ولا الجرعة ولا ينبه على التداخلات. هالصفحة تبقى في جوالك وما تتزامن مع أي سيرفر')}><${Field} v=${med} on=${setMed} placeholder=${L('اسم الدواء')} aria-label=${L('اسم الدواء')} /><${Field} v=${amt} on=${setAmt} placeholder=${L('الجرعة كما وصفها الطبيب')} aria-label=${L('الجرعة كما وصفها الطبيب')} />
      <${Select} a=${L('مكان الحقن')} v=${site} on=${setSite} items=${names(['البطن', 'الفخذ', 'أعلى الذراع'])} /><${When} a=${L('الوقت')} type="datetime-local" v=${at} on=${setAt} /><${Act} disabled=${!med.trim()} on=${() => app.change(L('انحفظت الجرعة'), j => j.store.save('dose', { id: newID(), at: toRef(new Date(at)), medication: med.trim(), amount: amt.trim(), site }))}>${L('تسجيل الجرعة')}<//><//>
    <${Section} t=${L('كيف تحس اليوم؟')}><${Select} a=${L('العرض')} v=${name} on=${setName} items=${names(['غثيان', 'إمساك', 'إسهال', 'حموضة', 'تعب', 'صداع', 'فقدان شهية'])} /><div class="line"><${Segments} label=${L('الشدة')} items=${[1, 2, 3].map(i => [i, level(i)])} pick=${sev} on=${setSev} /></div><${Act} on=${() => app.change(L('انحفظ العرض'), j => j.store.save('symptom', { id: newID(), date: Day.key(), name, severity: sev }))}>${L('تسجيل العرض')}<//><//>
    ${doses.length > 0 && html`<${Section} t=${L('الجرعات')}>${doses.map(d => html`<${Swipe} key=${d.id} on=${() => app.change(null, j => j.store.delete('dose', d.id))}><${Line} a=${`${d.medication} ${d.amount}`} b=${doseTime(d)} /><//>`)}<//>`}
    ${sym.length > 0 && html`<${Section} t=${L('أعراض آخر 30 يوم')}>${sym.map(s => html`<${Swipe} key=${s.id} on=${() => app.change(null, j => j.store.delete('symptom', s.id))}><${Line} a=${tr(s.name)} b=${level(s.severity) + L('، ') + dayTitle(s.date)} /><//>`)}<//>`}<//><//>`;
}
