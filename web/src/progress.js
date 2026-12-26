import { html, Look, useState, useEffect, useRef, Icon, Round, Num, Bar, Card, Heading, Rows, Rise, Btn, Swipe, Form, Section, Line, Go, Segments, Select, RulerField, When, Chips, Page, cx, when, dayTitle, back, forward, colorOf, useShown, uid } from './ui.js';
import { L, tr, Lang, Fmt, Day, MEASURES, NUTRIENTS, LIMITS, scale, total, newID } from './core.js';
import { app, Nav, Photos, shrink } from './state.js';
import { MediaCheck, PickFile, PasteBtn, Verdict, useDrops, verdict } from './media.js';
import { TabTitle, unitOf, short } from './today.js';
import { MacroLine } from './food.js';

const kinds = () => Object.entries(MEASURES).map(([k, v]) => [k, tr(v[0])]);
const conv = (k, v) => (k === 'weight' ? app.weightValue(v) : v), unitFor = k => (k === 'weight' ? app.weightUnit : tr(MEASURES[k][1]));
function usePhoto(id) {
  const [url, set] = useState(null);
  useEffect(() => { let u, on = true; if (id) Photos.get(id).then(b => { if (b && on) set(u = URL.createObjectURL(b)); }).catch(() => {}); return () => { on = false; if (u) URL.revokeObjectURL(u); set(null); }; }, [id]);
  return url;
}

export function ProgressTab() {
  const [kind, setKind] = useState('weight'), [range, setRange] = useState(90), [offset, setOffset] = useState(0), pics = app.journal.measures('weight').filter(m => m.photo);
  return html`<${TabTitle} t=${L('التقدم')} sub=${L('وزنك وسعراتك مع الوقت')} /><div class="stack"><${Chips} items=${kinds()} pick=${kind} on=${setKind} />
    <${Rise} i=${1}><${Measure} kind=${kind} range=${range} /><//>
    <${Chips} items=${[[7, L('أسبوع')], [30, L('شهر')], [90, L('3 أشهر')], [180, L('6 أشهر')], [365, L('سنة')], [0, L('الكل')]]} pick=${range} on=${setRange} />
    <${Rise} i=${2} cls="stack"><${WeekCards} offset=${offset} move=${setOffset} /><//>
    ${pics.length > 0 && html`<${Heading} t=${L('صور التقدم')} /><div class="shelf">${pics.map(m => html`<${Shot} key=${m.id} m=${m} />`)}</div>`}</div>`;
}

/** Fritsch–Carlson: a smooth line that never overshoots the readings. */
function smooth(p) {
  if (p.length < 2) return '';
  const n = p.length, d = [], m = [];
  for (let i = 0; i < n - 1; i++) d.push((p[i + 1][1] - p[i][1]) / (p[i + 1][0] - p[i][0] || 1));
  m[0] = d[0]; m[n - 1] = d[n - 2];
  for (let i = 1; i < n - 1; i++) m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
  for (let i = 0; i < n - 1; i++) { if (!d[i]) { m[i] = m[i + 1] = 0; continue; } const a = m[i] / d[i], b = m[i + 1] / d[i], h = Math.hypot(a, b); if (h > 3) { m[i] = 3 * a / h * d[i]; m[i + 1] = 3 * b / h * d[i]; } }
  let s = `M${p[0][0].toFixed(1)} ${p[0][1].toFixed(1)}`;
  for (let i = 0; i < n - 1; i++) { const h = (p[i + 1][0] - p[i][0]) / 3; s += `C${(p[i][0] + h).toFixed(1)} ${(p[i][1] + m[i] * h).toFixed(1)} ${(p[i + 1][0] - h).toFixed(1)} ${(p[i + 1][1] - m[i + 1] * h).toFixed(1)} ${p[i + 1][0].toFixed(1)} ${p[i + 1][1].toFixed(1)}`; }
  return s;
}
function Measure({ kind, range }) {
  const all = app.journal.measures(kind), from = Day.add(Day.key(), -range), shown = range ? all.filter(m => m.date >= from) : all, unit = unitFor(kind), f = v => conv(kind, v);
  const [touch, setT] = useState(null), box = useRef(), [w, setW] = useState(340), on = useShown(), grad = useRef(uid()).current;
  useEffect(() => { const el = box.current; if (!el) return; const o = new ResizeObserver(() => setW(el.clientWidth)); o.observe(el); return () => o.disconnect(); }, [shown.length > 0]);
  useEffect(() => setT(null), [kind, range]);
  const goal = f(app.profile.goalWeightKg), v = shown.map(m => f(m.value)).concat(kind === 'weight' ? [goal] : []), low = Math.min(...v) - 1, high = Math.max(...v) + 1, a = shown[0], b = shown.at(-1), near = shown.find(m => m.id === touch) ?? b;
  const span = a ? Math.max(Day.between(a.date, b.date), 1) : 1, H = 150, x = m => (shown.length < 2 ? w / 2 : 10 + Day.between(a.date, m.date) / span * (w - 20)), y = val => 8 + (high - val) / (high - low) * (H - 16), pts = shown.map(m => [x(m), y(f(m.value))]), line = smooth(pts);
  const seek = e => { const px = e.clientX - box.current.getBoundingClientRect().left; setT(shown.reduce((m, q) => (Math.abs(x(q) - px) < Math.abs(x(m) - px) ? q : m)).id); };
  const diff = a && a !== b ? f(b.value) - f(a.value) : null, ticks = shown.length > 1 ? [0, 1 / 3, 2 / 3, 1].map(k => Day.add(a.date, Math.round(span * k))).filter((d, i, l) => l.indexOf(d) === i) : a ? [a.date] : [];
  return html`<section class="chart"><header class="row sp top0"><div><span>${touch ? dayTitle(near.date) : L('الحالي')}</span><strong><${Num} v=${near ? f(near.value) : 0} f=${n => Fmt.num(n)} /> <small>${unit}</small></strong></div>${diff != null && html`<span class="sun">${Math.abs(diff) < 0.05 ? L('ثابت') : diff < 0 ? L('نزل %@ %@', Fmt.num(-diff), unit) : L('زاد %@ %@', Fmt.num(diff), unit)}</span>`}</header>
    ${!shown.length ? html`<p class="nodata">${L('ما فيه قياسات في هالمدة')}</p>` : html`<div class="plot" dir="ltr" ref=${box} role="img" aria-label=${shown.map(m => `${dayTitle(m.date)} ${Fmt.num(f(m.value))}`).join(L('، '))}
        onPointerDown=${seek} onPointerMove=${e => (e.pointerType === 'mouse' || e.buttons) && seek(e)} onPointerLeave=${() => setT(null)} onPointerUp=${e => e.pointerType !== 'mouse' && setT(null)}>
        <svg width=${w} height=${H} viewBox=${`0 0 ${w} ${H}`} style=${{ clipPath: `inset(-10px ${on ? '-10px' : '100%'} -10px -10px)` }}><defs><linearGradient id=${grad} x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFC45C" stop-opacity=".35" /><stop offset="1" stop-color="#FFC45C" stop-opacity="0" /></linearGradient></defs>
          ${kind === 'weight' && html`<line x1="0" x2=${w} y1=${y(goal)} y2=${y(goal)} stroke="#fff" stroke-opacity=".55" stroke-width="1.5" stroke-dasharray="5 5" />`}
          ${line && html`<path d=${`${line}L${pts.at(-1)[0]} ${H}L${pts[0][0]} ${H}Z`} fill=${`url(#${grad})`} /><path d=${line} fill="none" stroke="#FFC45C" stroke-width="3.5" stroke-linecap="round" />`}
          <circle cx=${x(near)} cy=${y(f(near.value))} r="7" fill="#fff" /><circle cx=${x(near)} cy=${y(f(near.value))} r="4.2" fill="#FFC45C" /></svg><div class="ticks">${ticks.map(d => html`<span>${when(d, { day: 'numeric', month: 'short' })}</span>`)}</div></div>
      ${kind === 'weight' && html`<p>${L('الخط المتقطع هدفك، %@', app.weight(app.profile.goalWeightKg))}</p>`}`}
    <div class="row pair"><button class="white" onClick=${() => Nav.open(MeasureEntry, { kind })}><${Icon} n="plus" s=${18} />${L('سجّل قياس')}</button>${all.length > 0 && html`<button class="veil" onClick=${() => Nav.open(MeasureList, { kind }, 'page')}>${L('كل السجلات')}</button>`}</div></section>`;
}

function WeekCards({ offset, move }) {
  const days = Day.week(Day.add(Day.key(), offset * 7)), s = days.map(d => app.summary(d)), logged = s.filter(x => x.entries.length), avg = scale(total(logged.map(x => x.food)), 1 / Math.max(logged.length, 1)), goal = app.journal.goal(Day.key()).base;
  return html`<section class="card"><header class="row sp"><button class="ic" aria-label=${L('الأسبوع السابق')} onClick=${() => move(offset - 1)}><${Icon} n=${back()} s=${18} /></button><b>${offset === 0 ? L('هذا الأسبوع') : L('أسبوع %@', when(days[0], { day: 'numeric', month: 'long' }))}</b><button class="ic" disabled=${offset >= 0} aria-label=${L('الأسبوع التالي')} onClick=${() => move(offset + 1)}><${Icon} n=${forward()} s=${18} /></button></header>
      ${!logged.length ? html`<p class="mute nodata">${L('ما فيه أكل مسجل في هالأسبوع')}</p>` : html`<p class="avg"><strong><${Num} v=${avg.calories} f=${app.energy} /></strong> <span class="mute s">${L('متوسط %@ أيام مسجلة', logged.length)}</span></p><${WeekBars} days=${s} goal=${goal.calories} />`}</section>
    ${logged.length > 0 && html`<${Card} title=${L('متوسط العناصر')}>${['carbs', 'protein', 'fat', 'fiber'].map(k => html`<div class="nbar"><div class="row sp"><span>${tr(NUTRIENTS[k][0])}</span><span class="mute s">${L('%@ من %@ %@', Fmt.int(avg[k] ?? 0), Fmt.int(goal[k]), unitOf(k))}</span></div><${Bar} v=${avg[k] ?? 0} goal=${goal[k]} color=${colorOf(k)} /></div>`)}
      <button class="link wide sp row" onClick=${() => Nav.open(DigestView, { days }, 'page')}>${L('التقرير الأسبوعي')}<${Icon} n=${forward()} s=${15} /></button><//>`}`;
}
function WeekBars({ days, goal }) {
  const on = useShown(), T = 150, top = Math.max(1, goal, ...days.map(d => d.food.calories)) * 1.08, today = Day.key();
  return html`<div class="weekbars"><div class="bars" style=${{ height: T + 'px' }}>${days.map(d => { const k = d.food.calories; return html`<i role="img" aria-label=${`${dayTitle(d.day)}: ${app.energy(k)} ${app.energyUnit}`} class=${cx(k > d.goal.target.calories * 1.05 && 'over', d.day === today && 'today')} style=${{ height: (on ? Math.max(k > 0 ? 14 : 5, T * k / top) : 5) + 'px' }}></i>`; })}<u style=${{ bottom: T * goal / top + 'px' }}><span>${L('الهدف %@', app.energy(goal))}</span></u></div>
    <div class="bars names" aria-hidden="true">${days.map(d => html`<span class=${d.day === today ? 'today' : ''}>${when(d.day, { weekday: 'narrow' })}</span>`)}</div></div>`;
}
function Shot({ m }) { const u = usePhoto(m.photo); return u && html`<button class="shotcard" onClick=${() => Nav.open(PhotoPage, { m }, 'full')}><img src=${u} alt=${dayTitle(m.date)} /><span><b>${app.weight(m.value)}</b>${dayTitle(m.date)}</span></button>`; }
function PhotoPage({ nav, m }) { const u = usePhoto(m.photo); return html`<div class="photopage"><button class="ic" aria-label=${L('إغلاق')} onClick=${nav.close}><${Icon} n="x" s=${20} /></button><${Look} />${u && html`<img src=${u} alt="" />`}<b>${app.weight(m.value)}${L('، ')}${dayTitle(m.date)}</b></div>`; }

export function MeasureList({ nav, kind }) {
  const list = app.journal.measures(kind).reverse();
  return html`<${Page} t=${tr(MEASURES[kind][0])} nav=${nav}><${Form}><${Section}>${list.map(m => html`<${Swipe} key=${m.id} on=${() => { if (m.photo) Photos.del(m.photo).catch(() => {}); app.change(null, j => j.store.delete('measure', m.id)); }}><${Line} a=${dayTitle(m.date)} b=${kind === 'weight' ? app.weight(m.value) : `${Fmt.num(m.value)} ${unitFor(kind)}`} /><//>`)}<//><//><//>`;
}
export function MeasureEntry({ nav, kind: k0 }) {
  const last = k => { const v = app.journal.measures(k).at(-1)?.value; return k === 'weight' ? Math.round(app.weightValue(v ?? app.profile.startWeightKg) * 10) / 10 : v ?? (k === 'bodyFat' ? 25 : 80); };
  const [kind, setK] = useState(k0), [v, setV] = useState(() => last(k0)), [date, setD] = useState(app.day > Day.key() ? Day.key() : app.day), [pic, setPic] = useState(null), [told, tell] = useState(null);
  const lim = kind === 'weight' ? [Math.ceil(app.weightValue(20)), Math.floor(app.weightValue(400))] : kind === 'bodyFat' ? [1, 75] : [10, 300];
  useEffect(() => () => pic && URL.revokeObjectURL(pic.url), [pic]);
  const take = async f => { const { verdict: v, image } = await MediaCheck.open(f); tell(v); if (!image) return; image.close(); try { const b = await shrink(f, 1600, 0.82); setPic({ b, url: URL.createObjectURL(b) }); } catch { tell(verdict('photo-open')); } };
  const pasted = c => (c.file ? take(c.file) : tell(c.verdict ?? verdict('paste-text')));
  useDrops(nav, f => kind === 'weight' && take(f), () => {});
  const save = async () => {
    let photo; if (pic && kind === 'weight') { photo = newID(); try { await Photos.put(photo, pic.b); } catch { photo = null; app.show(L('ما قدرنا نحفظ الصورة')); } }
    if (app.change(L('انحفظ القياس'), j => { j.logMeasure(kind, kind === 'weight' ? app.kilograms(v) : v, date); if (photo) { const r = j.store.get('measure', `${date}:${kind}`); if (r.photo) Photos.del(r.photo).catch(() => {}); j.store.save('measure', { ...r, photo }); } })) nav.close();
  };
  return html`<${Page} t=${L('تسجيل قياس')} nav=${nav} foot=${html`<${Btn} onClick=${save}>${L('حفظ')}<//>`}><div class="stack pad"><${Chips} items=${kinds()} pick=${kind} on=${k => { setK(k); setV(last(k)); }} />
    <div class="bigruler"><${RulerField} key=${kind} v=${v} on=${setV} min=${lim[0]} max=${lim[1]} step=${0.1} unit=${unitFor(kind)} label=${tr(MEASURES[kind][0])} size=${92} /></div>
    <div class="box"><${When} a=${L('التاريخ')} v=${date} max=${Day.key()} on=${d => d <= Day.key() && setD(d)} /></div>
    ${kind === 'weight' && html`<section class="card">${pic && html`<img class="preview" src=${pic.url} alt="" />`}<div class="row pair pick3"><${PickFile} icon="image" t=${pic ? L('تغيير الصورة') : L('إضافة صورة تقدم')} on=${take} /><${PasteBtn} on=${pasted} /></div><${Verdict} v=${told} nav=${nav} /><p class="mute s">${L('الصور تبقى في جوالك')}</p></section>`}</div><//>`;
}

export function TopFoods({ n, days, limit = 10 }) {
  const t = app.journal.topFoods(n, days, limit), top = Math.max(t[0]?.amount ?? 1, 0.001);
  return t.length > 0 && html`<${Section} t=${L('أعلى الأصناف في %@', tr(NUTRIENTS[n][0]))}>${t.map(x => html`<div class="nbar pad0"><div class="row sp"><span class="one">${x.name}</span><span class="mute s nowrap">${Fmt.big(x.amount)} ${unitOf(n)}</span></div><${Bar} v=${x.amount} goal=${top} color=${colorOf(n)} h=${5} /></div>`)}<//>`;
}
export function DigestView({ nav, days }) {
  const s = days.map(d => app.summary(d)).filter(x => x.entries.length), sum = f => s.reduce((t, x) => t + f(x), 0), eaten = sum(x => x.food.calories), goal = sum(x => x.goal.target.calories);
  return html`<${Page} t=${L('التقرير الأسبوعي')} nav=${nav}><${Form}><${Section} t=${L('السعرات في الأيام المسجلة')}><${Line} a=${L('المأكول')} b=${app.energy(eaten)} /><${Line} a=${L('الهدف')} b=${app.energy(goal)} /><${Line} a=${eaten > goal ? L('الزيادة') : L('الباقي')} b=${app.energy(Math.abs(goal - eaten))} /><${Line} a=${L('حرق التمارين')} b=${app.energy(sum(x => x.exerciseCalories))} /><//>
    ${['calories', 'protein', 'sugar', 'sodium', 'fiber'].map(n => html`<${TopFoods} n=${n} days=${days} limit=${5} />`)}<//><//>`;
}
const NutrientTop = ({ nav, n, days }) => html`<${Page} t=${tr(NUTRIENTS[n][0])} nav=${nav}><${Form}><${TopFoods} n=${n} days=${days} />${!app.journal.topFoods(n, days, 1).length && html`<p class="mute pad">${L('ما فيه أكل مسجل فيه هالعنصر')}</p>`}<//><//>`;
export function NutritionView({ nav }) {
  const [tab, setTab] = useState(0), [weekly, setW] = useState(false), days = weekly ? Day.last(7, app.day) : [app.day], s = days.map(d => app.summary(d)).filter(x => !weekly || x.entries.length), k = 1 / Math.max(s.length, 1);
  const food = { calories: 0, ...scale(total(s.map(x => x.food)), k) }, goal = s.length ? scale(total(s.map(x => x.goal.target)), k) : app.journal.goal(app.day).target, split = app.settings.split;
  const calories = () => html`<${Section}>${food.calories > 0 && app.settings.mealNames.map((_, i) => { const v = s.reduce((t, x) => t + x.mealTotal(i).calories, 0) * k; return html`<div class="nbar pad0"><div class="row"><span class="grow">${app.mealName(i)}</span><b>${app.energy(v)}</b><span class="mute s pc">${Fmt.int(v / food.calories * 100)}%</span></div><${Bar} v=${v} goal=${food.calories} color=${`var(--${['carbs', 'brand', 'protein', 'fat', 'water', 'mute'][Math.min(i, 5)]})`} /></div>`; })}
      <${Line} a=${L('المجموع')} b=${app.energy(food.calories)} /><${Line} a=${L('الصافي بعد التمرين')} b=${app.energy(s.reduce((t, x) => t + x.net, 0) * k)} /><${Line} a=${L('الهدف')} b=${app.energy(goal.calories)} /><//><${TopFoods} n="calories" days=${days} />`;
  const nutrients = () => html`<${Section} foot=${L('بعض المنتجات ما تذكر كل العناصر، فالمجموع الفعلي قد يكون أعلى')}>${Object.keys(NUTRIENTS).filter(n => n !== 'calories').map(n => { const v = food[n] ?? 0, g = goal[n] ?? 0, bad = LIMITS.has(n) && g > 0 && v > g; return html`<button class="nbar pad0" onClick=${() => nav.page(NutrientTop, { n, days })}><div class="row sp"><span>${tr(NUTRIENTS[n][0])}</span><span class=${cx('s', bad ? 'bad' : 'mute')}>${Fmt.int(v)}${g > 0 ? ` / ${Fmt.int(g)}` : ''} ${unitOf(n)}</span></div><${Bar} v=${v} goal=${g} color=${bad ? 'var(--over)' : colorOf(n)} /></button>`; })}<//>`;
  const macros = () => { const t = Math.max((food.carbs ?? 0) * 4 + (food.protein ?? 0) * 4 + (food.fat ?? 0) * 9, 1); return html`<${Section}><${MacroLine} n=${food} />${[['carbs', 4], ['protein', 4], ['fat', 9]].map(([n, c]) => html`<${Line} a=${tr(NUTRIENTS[n][0])} b=${`${Fmt.int((food[n] ?? 0) * c / t * 100)}%${L('، ')}${L('الهدف %@%', split[n])}`} />`)}<//><${TopFoods} n="protein" days=${days} />`; };
  return html`<${Page} t=${L('التغذية')} nav=${nav}><${Form}><${Section}><div class="line"><${Segments} label=${L('القسم')} items=${[[0, L('السعرات')], [1, L('العناصر')], [2, L('الماكروز')]]} pick=${tab} on=${setTab} /></div><${Select} a=${L('المدة')} v=${weekly} on=${setW} items=${[[false, dayTitle(app.day)], [true, L('متوسط 7 أيام')]]} /><//>${[calories, nutrients, macros][tab]()}<//><//>`;
}
