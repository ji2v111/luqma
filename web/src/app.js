import { html, render, useState, useEffect, useLayoutEffect, useRef, Icon, Sky, Btn, Dialog, Menu, cx, buzz, forward, still } from './ui.js';
import { L, Day, newID, portion, toRef, Lang } from './core.js';
import { Shared } from './shared.js';
import { app, Nav, Cloud, Prefs, setPaint, refresh } from './state.js';
import { HOME, OLD_HOME } from './more.js';
import { Onboarding } from './onboarding.js';
import { Today, QuickAdd } from './today.js';
import { Plan } from './plan.js';
import { ProgressTab, MeasureEntry } from './progress.js';
import { CoachTab } from './coach.js';
import { SearchView } from './food.js';
import { BarcodeView, VoiceView, PhotoView } from './capture.js';
import { WaterView, ExerciseView, FastingView } from './habits.js';

const TABS = { today: [Today, 'sun-horizon', () => L('اليوم')], plan: [Plan, 'fork-knife', () => L('الخطة')], progress: [ProgressTab, 'chart-line-up', () => L('التقدم')], coach: [CoachTab, 'sparkle', () => L('المدرب')] };

function Tab({ name, on }) {
  const box = useRef(), sky = useRef(), shade = useRef(), View = TABS[name][0];
  const scroll = e => { const y = e.currentTarget.scrollTop; shade.current.classList.toggle('on', y > 6); if (!still()) sky.current.style.transform = `translateY(${-y * 0.55}px)`; };
  return html`<main class=${cx('tab', on && 'on')} inert=${!on}><div class="skywrap" ref=${sky}><${Sky} /></div><div class="shade" ref=${shade}></div>
    <div class="scroll" ref=${box} onScroll=${scroll}><div class="wrap"><${View} /></div></div></main>`;
}
function Bar() {
  const item = t => html`<button class=${app.tab === t ? 'on' : ''} aria-current=${app.tab === t ? 'page' : undefined} onClick=${() => { if (app.tab === t) document.querySelector('.tab.on .scroll')?.scrollTo({ top: 0, behavior: still() ? 'auto' : 'smooth' }); app.tab = t; Prefs.set('tab', t); buzz(); refresh(); }}><${Icon} n=${TABS[t][1]} s=${23} /><span>${TABS[t][2]()}</span></button>`;
  return html`<nav class="tabbar" aria-label=${L('الأقسام')}>${item('today')}${item('plan')}<span></span>${item('progress')}${item('coach')}</nav>
    <button class=${cx('fab', app.adding && 'open')} aria-expanded=${app.adding} aria-label=${app.adding ? L('إغلاق') : L('تسجيل')} onClick=${() => { buzz(12); app.adding = !app.adding; refresh(); }}><${Icon} n="plus" s=${25} /></button>`;
}
function AddMenu() {
  const go = (v, p = {}, k) => () => Nav.open(v, p, k), box = useRef();
  useEffect(() => { box.current.querySelector('button').focus({ preventScroll: true }); }, []);
  const tiles = [['magnifying-glass', L('بحث'), '#fff', '#0C5B45', go(SearchView)], ['camera', L('صوّر وجبتك'), '#FFC45C', '#4A2C00', go(PhotoView, { kind: 'meal' })], ['barcode', L('باركود'), '#FFB3A0', '#5D1A10', go(BarcodeView)], ['microphone', L('قلها بصوتك'), '#BDEBD3', '#0A4131', go(VoiceView)]];
  const more = [['lightning', L('سريعة'), go(QuickAdd)], ['drop', L('ماء'), go(WaterView)], ['scales', L('وزن'), go(MeasureEntry, { kind: 'weight' })], ['person-simple-run', L('تمرين'), go(ExerciseView)], ['timer', L('صيام'), go(FastingView, {}, 'full')]];
  const d = i => ({ animationDelay: i * 30 + 'ms' });
  return html`<div class="addmenu" role="dialog" aria-modal="true" aria-label=${L('وش تبي تسجل؟')} ref=${box} onClick=${() => { app.adding = false; refresh(); }}><div class="wrap">
    <h2 class="pop" style=${d(0)}>${L('وش تبي تسجل؟')}</h2><p class="pop" style=${d(1)}>${L('تختار الوجبة بعد ما تأكد')}</p>
    <div class="grid2">${tiles.map(([i, t, bg, fg, on], k) => html`<button class="pop" style=${{ ...d(k + 2), background: bg, color: fg }} onClick=${on}><${Icon} n=${i} s=${30} /><b>${t}</b></button>`)}</div>
    <button class="wideveil pop" style=${d(6)} onClick=${go(PhotoView, { kind: 'product' })}><${Icon} n="image" s=${24} /><b>${L('صوّر ملصق منتج ويقراه Claude')}</b><${Icon} n=${forward()} s=${16} /></button>
    <div class="minis">${more.map(([i, t, on], k) => html`<button class="pop" style=${d(k + 7)} onClick=${on}><i><${Icon} n=${i} s=${25} /></i>${t}</button>`)}</div></div></div>`;
}

/** A page or sheet. Sheets can be pulled down to close. */
function Layer({ l, leaving, top }) {
  const el = useRef(), S = useRef({}).current, View = l.view, sheet = l.kind === 'sheet' || l.kind === 'small';
  useEffect(() => { if (!el.current.contains(document.activeElement)) el.current.focus({ preventScroll: true }); }, []);
  const start = e => {
    if (!sheet || e.touches.length > 1 || e.target.closest('.ruler,input,textarea,.shelf,.chips,.camera,.plot')) return;
    const s = e.target.closest('.scroll'); S.y = !s || s.scrollTop <= 0 ? e.touches[0].clientY : null; S.t = e.timeStamp; S.dy = 0;
  };
  const move = e => {
    if (S.y == null) return;
    const dy = e.touches[0].clientY - S.y;
    if (!S.on && dy < 12) { if (dy < -4) S.y = null; return; }
    S.on = true; S.dy = Math.max(0, dy - 12); if (e.cancelable) e.preventDefault();
    el.current.style.transition = 'none'; el.current.style.transform = `translateY(${S.dy}px)`;
  };
  const end = e => {
    if (!S.on) return;
    S.on = false; S.y = null; const v = S.dy / Math.max(1, e.timeStamp - S.t);
    el.current.style.transition = '';
    if (S.dy > 140 || (v > 0.6 && S.dy > 40)) l.nav.close(); else el.current.style.transform = '';
  };
  useEffect(() => { const n = el.current; n.addEventListener('touchstart', start, { passive: true }); n.addEventListener('touchmove', move, { passive: false }); n.addEventListener('touchend', end); n.addEventListener('touchcancel', end); return () => { n.removeEventListener('touchstart', start); n.removeEventListener('touchmove', move); n.removeEventListener('touchend', end); n.removeEventListener('touchcancel', end); }; }, []);
  return html`<div class=${cx('layer', l.kind, l.inSheet && 'insheet', leaving && 'leaving')} inert=${!top}>${l.kind !== 'page' && html`<div class="veilbg" onClick=${l.nav.close}></div>`}
    <div class="surface" role="dialog" aria-modal="true" tabindex="-1" ref=${el}>${sheet && html`<i class="grab" aria-hidden="true"></i>`}<${View} nav=${l.nav} ...${l.props} /></div></div>`;
}

function Root() {
  const [, tick] = useState(0);
  useLayoutEffect(() => { setPaint(() => tick(n => n + 1)); }, []);
  if (!app.journal.isSetUp) return html`<${Onboarding} />${app.dialog && html`<${Dialog} key=${app.dialog.t} d=${app.dialog} />`}`;
  const shown = app.leaving ? [...app.layers, app.leaving] : app.layers, free = !app.layers.length && !app.dialog;
  return html`<div class=${cx('tabs', app.layers.length > 0 && 'covered')} inert=${!free}>${Object.keys(TABS).map(t => (app.seen?.has(t) || t === app.tab) && ((app.seen ??= new Set()).add(t), html`<${Tab} key=${t} name=${t} on=${app.tab === t} />`))}${app.adding && html`<${AddMenu} />`}<${Bar} /></div>
    ${shown.map((l, i) => html`<${Layer} key=${l.id} l=${l} leaving=${l === app.leaving} top=${!app.dialog && !app.menu && l === app.layers.at(-1)} />`)}
    ${app.menu && html`<${Menu} m=${app.menu} />`}${app.dialog && html`<${Dialog} key=${app.dialog.t} d=${app.dialog} />`}
    <div class="toasts" role="status">${app.toast && html`<div class=${cx('toast', app.toast.undo && 'undo')} style=${{ '--ms': app.toast.ms + 'ms' }} key=${app.toast.id}><${Icon} n=${app.toast.undo ? 'trash' : 'check'} s=${18} />${app.toast.text}${app.toast.undo && html`<button onClick=${app.toast.undo}>${L('تراجع')}</button>`}</div>`}</div>
    ${app.saveError && html`<div class="toast fixed bad" role="alert"><${Icon} n="info" s=${18} />${app.saveError}</div>`}
    ${app.update && free && html`<div class="toast fixed"><span>${L('فيه نسخة جديدة')}</span><button onClick=${() => { app.update.postMessage('update'); }}>${L('حدّث')}</button><button aria-label=${L('إغلاق')} onClick=${() => { app.update = null; refresh(); }}><${Icon} n="x" s=${15} /></button></div>`}`;
}

/** Fixed sample data for the screenshots; only on this computer. */
function demo() {
  const j = app.journal, today = Day.key();
  j.setUp({ ...j.profile, name: Lang.en ? 'Sara' : 'سارة', goals: ['أنزل وزني'], activity: 'light', heightCm: 172, startWeightKg: 84, goalWeightKg: 74, weeklyKg: -0.5 }, Day.add(today, -28));
  const days = [[['بيض مسلوق', 0, 2], ['خبز عربي بر', 0, 1], ['كبسة دجاج', 1, 1], ['سلطة خضراء', 1, 1], ['زبادي يوناني', 3, 1], ['شوربة عدس', 2, 1], ['تمر', 3, 3]], [['شوفان جاف', 0, 1], ['موز', 0, 1], ['شاورما دجاج', 1, 1], ['قهوة عربية', 3, 2], ['سلمون مطبوخ', 2, 1], ['رز بسمتي مطبوخ', 2, 1]], [['فول مدمس', 0, 1], ['تميس', 0, 1], ['كبسة لحم', 1, 1], ['لبن', 1, 1], ['كنافة', 3, 1], ['شيش طاووق', 2, 1]]];
  for (let b = 15; b >= 0; b--) if (b !== 9) {
    const d = Day.add(today, -b);
    for (const [n, meal, q] of days[b % 3]) { const f = app.foods.named(n); if (f && !(b === 0 && meal === 2)) j.add([portion(f, 0, q)], d, meal, Day.date(d)); }
    j.updateLog(d, { waterMl: 1000 + b % 4 * 350, steps: 5200 + b * 377 % 4000 });
  }
  for (let w = 0; w < 9; w++) j.logMeasure('weight', 84 - w * 0.27, Day.add(today, -28 + w * 3));
  j.store.save('exercise', { id: newID(), date: today, name: 'مشي سريع (6.5 كم/س)', isCardio: true, minutes: 30, calories: 160, sets: 0, reps: 0, weightKg: 0 });
  j.store.save('fast', { id: newID(), start: toRef() - 5 * 3600, goalHours: 16 }); j.setSettings({ showFasting: true }); j.retune();
}

async function worker() {
  if (!('serviceWorker' in navigator)) return;
  const r = await navigator.serviceWorker.register('/sw.js');
  const had = !!navigator.serviceWorker.controller; let once = false;
  navigator.serviceWorker.addEventListener('controllerchange', () => { if (had && !once) { once = true; location.reload(); } });
  navigator.serviceWorker.addEventListener('message', e => { if (e.data.type === 'saved') { app.saved = e.data.n / e.data.of; if (app.saved >= 1) Prefs.set('saved', 1); refresh(); } });
  const offer = w => { if (w && navigator.serviceWorker.controller) { app.update = w; refresh(); } };
  offer(r.waiting);
  r.addEventListener('updatefound', () => { const w = r.installing; w?.addEventListener('statechange', () => w.state === 'installed' && offer(r.waiting)); });
  (await navigator.serviceWorker.ready).active.postMessage('finish');
  document.addEventListener('visibilitychange', () => { if (!document.hidden && Date.now() - (app.checked ?? 0) > 36e5) { app.checked = Date.now(); r.update().catch(() => {}); } });
}

(async () => {
  const q = new URLSearchParams(location.search), local = ['localhost', '127.0.0.1'].includes(location.hostname);
  if (local && q.has('still')) document.documentElement.classList.add('still');
  if (Prefs.get('saved')) app.saved = 1;
  app.sharedList = () => Shared.list;
  try { await app.start(); Shared.start(); } catch (e) {
    console.error(e);
    document.getElementById('app').innerHTML = '<div class="fail"><h2></h2><p></p></div>';
    document.querySelector('.fail h2').textContent = L('تعذر فتح البيانات'); document.querySelector('.fail p').textContent = L('تأكد إن المتصفح مو في وضع التصفح الخاص وفيه مساحة، ثم افتح الصفحة من جديد');
    return;
  }
  if (local && q.has('demo') && !app.journal.isSetUp) demo();
  // The site has a new address. A diary belongs to the address it was written at, so only a visitor without one is sent on.
  app.moved = location.hostname === OLD_HOME || (local && q.has('moved'));
  if (app.moved && !app.journal.isSetUp && navigator.onLine && !local) return location.replace(HOME + location.pathname + location.search + location.hash);
  addEventListener('popstate', e => Nav.popped(e));
  addEventListener('keydown', e => { if (e.key !== 'Escape') return; if (app.adding) { app.adding = false; refresh(); } else if (!app.dialog && !app.menu) app.layers.at(-1)?.nav.close(); });
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => { app.applyTheme(); refresh(); });
  app.retune();
  let today = Day.key();
  const midnight = () => { if (document.hidden || Day.key() === today) return; if (app.day === today) app.day = Day.key(); today = Day.key(); app.retune(); refresh(); };
  document.addEventListener('visibilitychange', midnight); setInterval(midnight, 30000);
  if (history.state?.depth) history.replaceState(null, '');
  document.getElementById('app').textContent = '';
  render(html`<${Root} />`, document.getElementById('app'));
  if (local) window.luqma = app;
  if (!q.has('nosw')) worker().catch(e => console.warn(e));
})();
