import { html, Look, useState, useEffect, useRef, Icon, Plate, Sky, Orb, Btn, RulerField, cx, when, back, buzz } from './ui.js';
import { L, tr, Lang, Fmt, Day, ACTIVITY, Goal, MUSCLE, PROTEIN_PER_KG, defaultProfile, toRef } from './core.js';
import { app } from './state.js';
import { short, unitOf } from './today.js';
import { restoreFrom } from './more.js';

export const rates = (a, b) => (b < a ? [-0.25, -0.5, -0.75, -1, 0] : b > a ? [0.25, 0.5, 0] : [0, -0.25, 0.25]);
export const rateName = r => (r === 0 ? L('أثبت على وزني') : r < 0 ? L('أنزل %@ كغ في الأسبوع', Fmt.num(-r, 2)) : L('أزيد %@ كغ في الأسبوع', Fmt.num(r, 2)));
export const GOALS = ['أنزل وزني', 'أثبت وزني', 'أزيد وزني', 'أبني عضل', 'أحسّن أكلي', 'أخطط وجباتي', 'أزيد حركتي'], BARRIERS = ['ضيق الوقت', 'صعوبة الالتزام', 'الجوع والرغبة بالأكل', 'العزايم والمطاعم', 'أكل صحي ما يعجبني', 'أول مرة أجرب'];
const LAST = 9;

export function Onboarding() {
  const [step, setStep] = useState(0), [ahead, setAhead] = useState(true), [p, setP] = useState(defaultProfile()), [age, setAge] = useState(28), box = useRef(), put = c => setP(o => ({ ...o, ...c }));
  const move = d => { setAhead(d > 0); setStep(s => s + d); buzz(); };
  useEffect(() => { if (step) box.current.querySelector('h1')?.focus({ preventScroll: true }); }, [step]);
  const next = () => {
    if (step === LAST) { app.change(null, j => j.setUp({ ...p, name: p.name.trim() })); navigator.storage?.persist?.(); return; }
    if (step === 7) put({ weeklyKg: p.goalWeightKg < p.startWeightKg ? -0.5 : p.goalWeightKg > p.startWeightKg ? 0.25 : 0 });
    if (step === 4) { const d = new Date(); d.setFullYear(d.getFullYear() - age); put({ birth: toRef(d) }); }
    move(1);
  };
  const T = (t, s) => html`<header><h1 tabindex="-1">${t}</h1><p class="mute">${s}</p></header>`;
  const choice = (i, t, on, tap, d) => html`<button class=${cx('choice rise', on && 'on')} style=${{ animationDelay: i * 45 + 'ms' }} aria-pressed=${on} onClick=${() => { buzz(); tap(); }}><span class="grow"><b>${t}</b>${d && html`<small>${d}</small>`}</span><${Icon} n="check" s=${20} /></button>`;
  const flip = (k, v, max) => put({ [k]: p[k].includes(v) ? p[k].filter(x => x !== v) : p[k].length < max ? [...p[k], v] : p[k] });
  const ruler = (t, k, a, b, unit, s) => html`${T(t, L('اسحب المسطرة، وتقدر تعدله بعدين'))}<div class="bigruler"><${RulerField} key=${k} v=${p[k]} on=${v => put({ [k]: v })} min=${a} max=${b} step=${s} unit=${unit} label=${t} size=${92} /></div>`;
  const page = () => {
    switch (step) {
      case 0: return html`<div class="center rise"><${Plate} kind="kabsa" s=${210} /></div>${T(L('حياك في لقمة'), L('وش نسميك؟'))}<input class="pillinput name" dir="auto" autocomplete="given-name" maxlength="40" placeholder=${L('اسمك')} aria-label=${L('اسمك')} value=${p.name} onInput=${e => put({ name: e.target.value })} onKeyDown=${e => e.key === 'Enter' && p.name.trim() && next()} /><label class="line act center"><${Icon} n="arrows-clockwise" s=${19} />${L('عندي نسخة محفوظة')}<input type="file" accept=".json,application/json" onChange=${e => restoreFrom(e)} /></label>`;
      case 1: return html`${T(L('وش أهدافك؟'), L('اختر لين 3 أهداف'))}${GOALS.map((g, i) => choice(i, tr(g), p.goals.includes(g), () => flip('goals', g, 3)))}`;
      case 2: return html`${T(L('وش اللي وقف طريقك قبل؟'), L('اختياري، تقدر تتخطاه'))}${BARRIERS.map((g, i) => choice(i, tr(g), p.barriers.includes(g), () => flip('barriers', g, 6)))}`;
      case 3: return html`${T(L('كيف نشاطك اليومي؟'), L('بدون حساب التمارين'))}${Object.entries(ACTIVITY).map(([k, a], i) => choice(i, tr(a[0]), p.activity === k, () => put({ activity: k }), tr(a[1])))}`;
      case 4: return html`${T(L('عنك شوي'), L('نستخدمها لحساب احتياجك من السعرات'))}<div class="row pair">${choice(0, L('ذكر'), p.sex === 'male', () => put({ sex: 'male' }))}${choice(1, L('أنثى'), p.sex === 'female', () => put({ sex: 'female' }))}</div><div class="bigruler"><${RulerField} key="age" v=${age} on=${setAge} min=${18} max=${95} step=${1} places=${0} unit=${L('سنة')} label=${L('العمر')} /></div>`;
      case 5: return ruler(L('كم طولك؟'), 'heightCm', 120, 220, L('سنتيمتر'), 0.5);
      case 6: return ruler(L('كم وزنك الآن؟'), 'startWeightKg', 30, 250, L('كيلوغرام'), 0.1);
      case 7: return ruler(L('كم الوزن اللي تبيه؟'), 'goalWeightKg', 30, 250, L('كيلوغرام'), 0.1);
      case 8: return html`${T(L('هدفك الأسبوعي'), L('التغيير الهادي أسهل في الاستمرار'))}${rates(p.startWeightKg, p.goalWeightKg).map((r, i) => choice(i, rateName(r), p.weeklyKg === r, () => put({ weeklyKg: r }), r === -0.5 && L('المقترح')))}`;
      default: {
        const kcal = Goal.calories(p, p.startWeightKg), m = Goal.macros(kcal, { carbs: 50, protein: 20, fat: 30 }, p.goals.includes(MUSCLE) ? Math.round(p.startWeightKg * PROTEIN_PER_KG) : 0), n = Goal.daysToGoal(p, p.startWeightKg);
        return html`${T(L('خطتك جاهزة يا %@', p.name.trim()), L('هدفك الصافي في اليوم'))}<div class="center"><${Orb} eaten=${62} goal=${100} value=${kcal} format=${Fmt.big} caption=${L('سعرة')} /></div><div class="trio3">${['carbs', 'protein', 'fat'].map(k => html`<div class="mcard"><b class="big">${Fmt.int(m[k])} ${unitOf(k)}</b><span>${short(k)}</span></div>`)}</div>
          ${n && html`<p class="card">${L('على هالمعدل توصل %@ كغ تقريبًا في %@.', Fmt.num(p.goalWeightKg), when(Day.add(Day.key(), n), { month: 'long', year: 'numeric' }))}</p>`}<p class="mute s">${L('الأرقام تقدير عام وليست نصيحة طبية. بياناتك تنحفظ في جوالك.')}</p>`;
      }
    }
  };
  const ok = step === 0 ? p.name.trim() : step === 1 ? p.goals.length : true;
  return html`<div class="onboard"><${Sky} kind=${step === LAST ? 'coach' : 'morning'} />
    <div class="steps"><button class="ic" style=${{ visibility: step ? 'visible' : 'hidden' }} aria-label=${L('رجوع')} onClick=${() => move(-1)}><${Icon} n=${back()} s=${20} /></button><span role="img" aria-label=${L('خطوة %@ من %@', step + 1, LAST + 1)}>${Array.from({ length: LAST + 1 }, (_, i) => html`<i class=${i <= step ? 'on' : ''}></i>`)}</span>
      <${Look} /></div>
    <div class="scroll" ref=${box}><div key=${step} class=${cx('step', ahead ? 'fwd' : 'bwd')}>${page()}</div></div>
    <div class="actions flat"><${Btn} disabled=${!ok} onClick=${next}>${step === LAST ? L('ابدأ التسجيل') : L('التالي')}<//></div></div>`;
}
