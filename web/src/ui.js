// The design system: icons, plates, sky, orb, waves, rulers, sheets and forms. Matches App/Sources/Theme.swift.
import { html, render, useState, useEffect, useRef, useLayoutEffect } from '../vendor/preact.js';
import { RINGS } from './mark.js';
import { ICONS } from './data.js';
import { L, Lang, Fmt, Day, tr, SOURCE, title, amount, amountText } from './core.js';
import { foodKind } from './logic.js';
import { app, refresh } from './state.js';
export { html, render, useState, useEffect, useRef, useLayoutEffect };

export const still = () => document.documentElement.classList.contains('still') || matchMedia('(prefers-reduced-motion: reduce)').matches;
export const buzz = (ms = 8) => { try { if (!still()) navigator.vibrate?.(ms); } catch { /* not allowed before the first tap */ } };
export const cx = (...a) => a.filter(Boolean).join(' ');
export const uid = (() => { let n = 0; return () => 'u' + ++n; })();

// ── Dates ──
const loc = () => (Lang.en ? 'en-US' : 'ar-SA-u-ca-gregory-nu-latn'), formats = new Map();
export function when(d, o) {
  const k = loc() + JSON.stringify(o);
  if (!formats.has(k)) formats.set(k, new Intl.DateTimeFormat(loc(), o));
  return formats.get(k).format(typeof d === 'string' ? Day.date(d) : d);
}
export const clock = d => when(d, { hour: 'numeric', minute: '2-digit' });
export function dayTitle(k) {
  const t = Day.key();
  return k === t ? L('اليوم') : k === Day.add(t, -1) ? L('أمس') : k === Day.add(t, 1) ? L('بكرة') : when(k, { weekday: 'long', day: 'numeric', month: 'long' });
}

// ── Drawings ──
export const Icon = ({ n, s = 22 }) => html`<svg class="i" style=${{ width: s + 'px', height: s + 'px' }} viewBox="0 0 256 256" aria-hidden="true" dangerouslySetInnerHTML=${{ __html: ICONS[n] ?? '' }}></svg>`;
export const back = () => (Lang.en ? 'caret-left' : 'caret-right');
export const forward = () => (Lang.en ? 'caret-right' : 'caret-left');
export const Plate = ({ kind, food, s, cls }) => {
  const k = kind ?? foodKind(food);
  return k ? html`<img class=${cx('plate', cls)} src=${`/dishes/${s > 90 ? '' : 's-'}${k}.webp`} width=${s} height=${s} alt="" loading=${s > 90 ? 'eager' : 'lazy'} decoding="async" draggable="false" />`
    : html`<span class=${cx('plate none', cls)} style=${{ width: s + 'px', height: s + 'px', borderWidth: Math.max(1.5, s / 34) + 'px' }}><${Icon} n="fork-knife" s=${s * 0.36} /></span>`;
};
export const Round = ({ n, s = 44, bg = 'var(--soft)', fg = 'var(--brand)' }) => html`<span class="round" style=${{ width: s + 'px', height: s + 'px', background: bg, color: fg }}><${Icon} n=${n} s=${s * 0.46} /></span>`;

export { Sky } from './sky.js';

/** False on the first frame, then true: what depends on it grows in. */
export function useShown() {
  const [on, set] = useState(still());
  useEffect(() => { if (on) return; let b; const a = requestAnimationFrame(() => { b = requestAnimationFrame(() => set(true)); }); return () => { cancelAnimationFrame(a); cancelAnimationFrame(b); }; }, []);
  return on;
}
/** A number that counts to its new value. */
export function Num({ v, f = Fmt.big }) {
  const [now, set] = useState(v), at = useRef(v);
  useEffect(() => {
    const from = at.current;
    if (from === v) return;
    if (still() || document.hidden) { at.current = v; set(v); return; }
    const t0 = performance.now();
    let id;
    const step = t => { const k = Math.min(1, (t - t0) / 450), e = 1 - (1 - k) ** 3; at.current = k === 1 ? v : from + (v - from) * e; set(at.current); if (k < 1) id = requestAnimationFrame(step); };
    id = requestAnimationFrame(step);
    return () => cancelAnimationFrame(id);
  }, [v]);
  return f(now);
}

const wave = (phase, amp) => { let d = 'M0 40'; for (let x = 0; x <= 400; x += 5) d += `L${x} ${(12 + Math.sin(x / 200 * Math.PI * 2 + phase) * amp).toFixed(1)}`; return d + 'L400 40Z'; };
const W1 = wave(0.3, 6), W2 = wave(2, 7);
/** Water that keeps moving; it rises when `level` (0…1) changes. */
export const Waves = ({ level, cls }) => {
  const on = useShown(), y = 100 - Math.min(Math.max(on ? level : 0, 0), 1) * 100;
  return html`<div class=${cx('waves', cls)} aria-hidden="true">
    <div class="tide back" style=${{ transform: `translateY(${y - 3.5}%)` }}><svg viewBox="0 0 400 40" preserveAspectRatio="none"><path d=${W2} /></svg><b></b></div>
    <div class="tide" style=${{ transform: `translateY(${y}%)` }}><svg viewBox="0 0 400 40" preserveAspectRatio="none"><path d=${W1} /></svg><b></b></div></div>`;
};
export const Ring = ({ f, color = 'var(--brand)', s = 58, w = 6, warns, track, children }) => {
  const on = useShown(), r = (s - w) / 2, c = 2 * Math.PI * r, v = on ? Math.min(Math.max(f || 0, 0), 1) : 0;
  return html`<span class="ring" style=${{ width: s + 'px', height: s + 'px', '--c': warns && f > 1.05 ? 'var(--over)' : color }}><svg viewBox=${`0 0 ${s} ${s}`} aria-hidden="true">
    <circle cx=${s / 2} cy=${s / 2} r=${r} stroke-width=${w} class="track" style=${track && { stroke: track }} />
    <circle cx=${s / 2} cy=${s / 2} r=${r} stroke-width=${w} class="arc" style=${{ strokeDasharray: `${v * c} ${c}`, opacity: v > 0.001 ? 1 : 0 }} /></svg>${children}</span>`;
};
export const Orb = ({ eaten, goal, value, caption, format }) => {
  const f = Math.min(Math.max(goal > 0 ? eaten / goal : 0, 0), 1), over = goal > 0 && eaten > goal * 1.02;
  return html`<div class=${cx('orb', over && 'over')} role="img" aria-label=${`${format(value)} ${caption}`}>
    <${Ring} f=${f} s=${216} w=${7} color=${over ? 'var(--over)' : 'var(--brand)'} track="var(--orbtrack)" />
    <div class="ball"><${Waves} level=${f * 0.97} /><div class="words"><strong><${Num} v=${value} f=${format} /></strong><span>${caption}</span></div></div></div>`;
};
export const Bar = ({ v, goal, color = 'var(--brand)', h = 7 }) => {
  const on = useShown(), f = Math.min(Math.max(goal > 0 ? v / goal : 0, 0), 1);
  return html`<div class="bar" style=${{ '--c': color, height: h + 'px' }} aria-hidden="true"><u style=${{ width: on && f > 0 ? `max(${h}px, ${f * 100}%)` : 0 }}></u></div>`;
};
export const colorOf = k => ({ carbs: 'var(--carbs)', protein: 'var(--protein)', fat: 'var(--fat)' })[k] ?? 'var(--brand)';
export const MacroStrip = ({ n }) => {
  const p = [['protein', (n.protein ?? 0) * 4], ['carbs', (n.carbs ?? 0) * 4], ['fat', (n.fat ?? 0) * 9]].filter(x => x[1] > 0.4);
  return html`<span class="strip" aria-hidden="true">${p.map(([k, v]) => html`<i style=${{ flex: v, background: colorOf(k) }}></i>`)}</span>`;
};

// ── Surfaces ──
export const Card = ({ title: t, link, children, cls, pad }) => html`<section class=${cx('card', cls)} style=${pad != null && { padding: pad + 'px' }}>${t && html`<header class="row sp"><h3>${t}</h3>${link && html`<button class="link" onClick=${link[1]}>${link[0]}</button>`}</header>`}${children}</section>`;
export const Heading = ({ t, link }) => html`<div class="heading"><h2>${t}</h2>${link && html`<button class="link" onClick=${link[1]}>${link[0]}</button>`}</div>`;
export const Rows = ({ items, row, id = x => x.id }) => html`<div class="rows">${items.map(x => html`<div class="r" key=${id(x)}>${row(x)}</div>`)}</div>`;
export const Empty = ({ icon, t, text, card }) => html`<div class=${cx('empty', card && 'card')}><${Round} n=${icon} s=${76} /><h3>${t}</h3><p>${text}</p></div>`;
export const Notice = ({ text, icon = 'info' }) => html`<div class="notice" role="alert"><${Icon} n=${icon} s=${20} /><span>${text}</span></div>`;
export const Rise = ({ i = 0, children, cls }) => html`<div class=${cx('rise', cls)} style=${{ animationDelay: i * 50 + 'ms' }}>${children}</div>`;
/** Loading: the outer ring of the logo turns once, then the inner ring, then the center. In one color inside buttons, in its own colors elsewhere. */
export const Spin = ({ s = 26, color }) => html`<svg class=${cx('spin', color && 'color', color === 'dark' && 'dark')} width=${s} height=${s} viewBox="-368 -368 736 736" aria-hidden="true"><g class="l1"><path class="t" d=${RINGS.track1} /><path class="o" d=${RINGS.carbs} /></g><g class="l2"><path class="t" d=${RINGS.track2} /><path class="i" d=${RINGS.protein} /></g><circle class="k l3" r="98" /></svg>`;
export const Btn = ({ children, cls = 'primary', icon, ...p }) => html`<button class=${cx('btn', cls)} ...${p}>${icon && html`<${Icon} n=${icon} s=${20} />`}<span>${children}</span></button>`;

export function Chips({ items, pick, on, disabled }) {
  const box = useRef();
  useEffect(() => { const b = box.current, el = b?.querySelector('.on'); if (el && b.scrollWidth > b.clientWidth) { const r = el.getBoundingClientRect(), q = b.getBoundingClientRect(); if (r.left < q.left + 18 || r.right > q.right - 18) b.scrollBy({ left: r.left + r.width / 2 - q.left - q.width / 2, behavior: still() ? 'auto' : 'smooth' }); } }, [pick]);
  return html`<div class="chips" ref=${box}>${items.map(([v, t]) => html`<button key=${String(v)} class=${cx('chip', v === pick && 'on')} aria-pressed=${v === pick} disabled=${disabled} onClick=${() => { buzz(); on(v); }}>${t}</button>`)}</div>`;
}
export const Segments = ({ items, pick, on, label }) => {
  const i = Math.max(0, items.findIndex(x => x[0] === pick));
  return html`<div class="segments" role="radiogroup" aria-label=${label} style=${{ '--n': items.length, '--i': i }}><i></i>${items.map(([v, t]) => html`<button role="radio" aria-checked=${v === pick} class=${v === pick ? 'on' : ''} onClick=${() => { buzz(); on(v); }}>${t}</button>`)}</div>`;
};

// ── Food rows ──
export const portionDetail = p => [amountText(p), p.food.brand ? tr(p.food.brand) : (p.food.source === 'usda' ? null : tr(SOURCE[p.food.source] ?? ''))].filter(Boolean).join(L('، '));
/** `edit`: tapping the row changes the amount, which a pencil says. */
export function FoodRow({ p, name, detail, n, food, add, open, noPlate, edit }) {
  const [done, set] = useState(false), nut = n ?? amount(p), t = name ?? title(p.food), f = food === undefined ? p?.food : food;
  return html`<div class="food">
    <button class="main" aria-label=${edit ? L('عدّل كمية %@', t) : undefined} onClick=${open}>${!noPlate && html`<${Plate} food=${f} s=${46} />`}
      <span class="grow"><b class="two">${t}</b><span class="sub"><${MacroStrip} n=${nut} />${edit ? html`<span class="amt"><span class="one">${amountText(p)}</span><${Icon} n="note-pencil" s=${16} /></span>` : html`<span class="one">${detail ?? portionDetail(p)}</span>`}</span></span>
      <strong>${app.energy(nut.calories)}</strong></button>
    ${add && html`<button class=${cx('plus', done && 'done')} aria-label=${L('أضف %@', t)} onClick=${e => { e.stopPropagation(); add(); set(true); buzz(14); }}><${Round} n=${done ? 'check' : 'plus'} bg=${done ? 'var(--brand)' : 'var(--soft)'} fg=${done ? 'var(--on)' : 'var(--brand)'} /></button>`}</div>`;
}
/** Slide a row aside to reach its delete button; a mouse or keyboard finds the same button. */
export const Swipe = ({ children, on, label }) => html`<div class="swipe"><div class="face">${children}</div><button class="del" onClick=${() => { buzz(14); on(); }} aria-label=${label ?? L('حذف')}><${Icon} n="trash" s=${20} />${L('حذف')}</button></div>`;

// ── Forms ──
export const Form = ({ children }) => html`<div class="form">${children}</div>`;
export const Section = ({ t, end, foot, children, id }) => html`<section class="sec" id=${id}>${(t || end) && html`<header class="row sp"><h3>${t}</h3>${end && html`<span class="mute">${end}</span>`}</header>`}<div class="box">${children}</div>${foot && html`<p class="foot">${foot}</p>`}</section>`;
export const Line = ({ a, sub, b, icon }) => html`<div class="line">${icon && html`<span class="tint"><${Icon} n=${icon} s=${20} /></span>`}<span class="grow">${a}${sub && html`<small>${sub}</small>`}</span>${b != null && html`<span class="val">${b}</span>`}</div>`;
export const Go = ({ a, sub, b, icon, on }) => html`<button class="line go" onClick=${on}>${icon && html`<${Round} n=${icon} s=${38} />`}<span class="grow">${a}${sub && html`<small>${sub}</small>`}</span>${b != null && html`<span class="val">${b}</span>`}<span class="mute"><${Icon} n=${forward()} s=${15} /></span></button>`;
export const Act = ({ children, on, bad, icon, disabled, href }) => (href ? html`<a class="line act" href=${href} target="_blank" rel="noopener">${icon && html`<${Icon} n=${icon} s=${19} />`}${children}</a>` : html`<button class=${cx('line act', bad && 'bad')} disabled=${disabled} onClick=${on}>${icon && html`<${Icon} n=${icon} s=${19} />`}${children}</button>`);
export const Toggle = ({ a, sub, v, on }) => html`<label class="line"><span class="grow">${a}${sub && html`<small>${sub}</small>`}</span><input type="checkbox" role="switch" class="switch" checked=${v} onChange=${e => { buzz(); on(e.target.checked); }} /></label>`;
export const Field = ({ v, on, area, onBlur, cls, ltr, inputRef, ...p }) => (area
  ? html`<textarea class=${cx('line input', cls)} dir="auto" value=${v} ref=${inputRef} onInput=${e => { on(e.target.value); fit(e.target); }} onBlur=${onBlur} rows="1" ...${p}></textarea>`
  : html`<input class=${cx('line input', cls, ltr && 'ltr')} dir=${ltr ? 'ltr' : 'auto'} value=${v} ref=${inputRef} onInput=${e => on(e.target.value)} onBlur=${onBlur} ...${p} />`);
export const fit = el => { el.style.height = 'auto'; el.style.height = el.scrollHeight + 'px'; };
export const Select = ({ a, v, items, on }) => html`<label class="line select"><span class="grow">${a}</span><span class="val pick">${items.find(x => x[0] === v)?.[1]}<${Icon} n="caret-down" s=${13} /></span><select aria-label=${a} value=${String(v)} onChange=${e => on(items[e.target.selectedIndex][0])}>${items.map(([k, t]) => html`<option value=${String(k)} selected=${k === v}>${t}</option>`)}</select></label>`;
export const Stepper = ({ a, b, v, on, min = 0, max = 100, step = 5 }) => html`<div class="line"><span class="grow">${a}${b && html`<small>${b}</small>`}</span><span class="stepper"><button aria-label=${`${a} −`} disabled=${v <= min} onClick=${() => { buzz(); on(Math.max(min, v - step)); }}>−</button><button aria-label=${`${a} +`} disabled=${v >= max} onClick=${() => { buzz(); on(Math.min(max, v + step)); }}>+</button></span></div>`;
/** Takes Arabic or Western digits. */
export function NumberField({ a, v, on, unit }) {
  const show = x => (x ? Fmt.num(x, 2) : ''), [t, set] = useState(show(v)), busy = useRef(false);
  useEffect(() => { if (!busy.current && (Fmt.parse(t) ?? 0) !== v) set(show(v)); }, [v]);
  return html`<label class="line num"><span class="grow">${a}</span><input inputmode="decimal" dir="ltr" placeholder="0" value=${t} aria-label=${a} onFocus=${e => { busy.current = true; e.target.select(); }} onBlur=${() => { busy.current = false; }} onInput=${e => { set(e.target.value); on(Math.max(0, Fmt.parse(e.target.value) ?? 0)); }} />${unit && html`<span class="mute">${unit}</span>`}</label>`;
}
/** A date or time shown in the app's language over the device's own picker. */
export const When = ({ a, type = 'date', v, on, min, max }) => {
  const d = type === 'time' ? new Date(2020, 0, 1, ...v.split(':')) : type === 'date' ? Day.date(v) : new Date(v);
  const text = type === 'time' ? clock(d) : type === 'date' ? dayTitle(v) : when(d, { day: 'numeric', month: 'long', hour: 'numeric', minute: '2-digit' });
  return html`<label class="line select"><span class="grow">${a}</span><span class="val pick">${text}<${Icon} n="caret-down" s=${13} /></span><input type=${type} value=${v} min=${min} max=${max} aria-label=${a} onClick=${e => { try { e.target.showPicker(); } catch { /* the tap already opened it */ } }} onChange=${e => e.target.value && on(e.target.value)} /></label>`;
};
export const hm = (d = new Date()) => `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
export const localStamp = d => `${Day.key(d)}T${hm(d)}`;

// ── Ruler ── drag to choose a number; ticks pass under a fixed needle
export function Ruler({ v, on, min, max, step, major = 10, gap = 11, h = 92, label, unit = '', text = x => Fmt.num(x, 2) }) {
  const box = useRef(), canvas = useRef(), S = useRef({}).current;
  Object.assign(S, { on, min, max, step, major, gap, text });
  const snap = x => +Math.min(Math.max(Math.round(x / S.step) * S.step, S.min), S.max).toFixed(4);
  const draw = () => {
    const c = canvas.current;
    if (!c || !c.clientWidth) return;
    const w = c.clientWidth, dpr = Math.min(devicePixelRatio || 1, 3), g = c.getContext('2d'), css = getComputedStyle(c);
    if (c.width !== Math.round(w * dpr)) { c.width = Math.round(w * dpr); c.height = Math.round(h * dpr); }
    g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, w, h);
    g.font = `600 14px ${css.fontFamily}`; g.textAlign = 'center'; g.textBaseline = 'middle';
    const mid = w / 2, n = Math.ceil(mid / S.gap) + 1, at = S.pos / S.step, base = Math.round(at), ink = css.color, mute = css.getPropertyValue('--mute');
    for (let i = base - n; i <= base + n; i++) {
      const val = i * S.step;
      if (val < S.min - S.step / 2 || val > S.max + S.step / 2) continue;
      const x = mid + (i - at) * S.gap, bigT = i % S.major === 0, half = S.major % 2 === 0 && i % (S.major / 2) === 0, fade = Math.max(0, 1 - Math.abs(x - mid) / mid);
      g.globalAlpha = fade * (bigT ? 0.8 : 0.38); g.fillStyle = ink;
      g.beginPath(); g.roundRect(x - 1.25, h * 0.08, 2.5, h * (bigT ? 0.52 : half ? 0.42 : 0.3), 1.25); g.fill();
      if (bigT && Math.abs(x - mid) > 16) { g.globalAlpha = Math.min(1, fade * 1.6); g.fillStyle = mute; g.fillText(S.text(val), x, h * 0.84); }
    }
    g.globalAlpha = 1;
  };
  const put = x => { S.pos = Math.min(Math.max(x, S.min), S.max); const s = snap(S.pos); if (Math.abs(s - S.last) > S.step / 100) { S.last = s; buzz(4); S.on(s); } draw(); };
  const glide = to => {
    cancelAnimationFrame(S.raf);
    if (still()) { S.pos = to; put(to); return; }
    const from = S.pos, t0 = performance.now(), ms = Math.min(900, 260 + Math.abs(to - from) / S.step * 7);
    const f = t => { const k = Math.min(1, (t - t0) / ms), e = 1 - (1 - k) ** 3; put(k === 1 ? to : from + (to - from) * e); if (k < 1) S.raf = requestAnimationFrame(f); };
    S.raf = requestAnimationFrame(f);
  };
  if (S.pos == null) { S.pos = v; S.last = v; }
  useLayoutEffect(() => { if (S.drag || Math.abs(v - S.last) <= step / 100) { draw(); return; } S.last = v; cancelAnimationFrame(S.raf); S.pos = v; draw(); });
  useEffect(() => {
    const ro = new ResizeObserver(draw); ro.observe(canvas.current);
    document.fonts?.ready.then(draw);
    return () => { ro.disconnect(); cancelAnimationFrame(S.raf); };
  }, []);
  const down = e => { if (e.button) return; cancelAnimationFrame(S.raf); S.drag = { x: e.clientX, y: e.clientY, pos: S.pos, moves: [[e.timeStamp, e.clientX]] }; box.current.setPointerCapture(e.pointerId); };
  const move = e => { const d = S.drag; if (!d) return; d.moves.push([e.timeStamp, e.clientX]); if (d.moves.length > 6) d.moves.shift(); put(d.pos - (e.clientX - d.x) / S.gap * S.step); };
  const up = () => { const d = S.drag; if (!d) return; S.drag = null; const [t0, x0] = d.moves[0], [t1, x1] = d.moves.at(-1), speed = t1 > t0 ? (x1 - x0) / (t1 - t0) : 0; glide(snap(S.pos - (Math.abs(speed) > 0.05 ? speed * 190 : 0) / S.gap * S.step)); };
  const keys = e => { const k = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1, PageUp: S.major, PageDown: -S.major }[e.key]; if (k) { e.preventDefault(); glide(snap(S.last + k * S.step)); } };
  return html`<div class="ruler" ref=${box} style=${{ height: h + 'px' }} role="slider" tabindex="0" aria-label=${label} aria-valuemin=${min} aria-valuemax=${max} aria-valuenow=${v} aria-valuetext=${`${text(v)} ${unit}`}
    onPointerDown=${down} onPointerMove=${move} onPointerUp=${up} onPointerCancel=${up} onKeyDown=${keys}><canvas ref=${canvas} style=${{ height: h + 'px' }}></canvas><i style=${{ height: h * 0.72 + 'px' }}></i></div>`;
}
/** A big number over a ruler; tapping the number lets you type it. */
export const RulerField = ({ v, on, min, max, step, unit, label, places = 1, size = 84, major = 10 }) => html`<div class="rulerfield">
  <button class="bignum" aria-label=${L('اكتب الرقم')} onClick=${async () => { const t = await ask({ title: label, input: Fmt.num(v, places), unit, numeric: true, ok: L('تم') }); const x = t == null ? null : Fmt.parse(t); if (x != null) on(Math.min(Math.max(x, min), max)); }}>
    <strong style=${{ fontSize: `min(${size}px, 24vw)` }}>${(+v).toFixed(places)}</strong><span>${unit}</span></button>
  <${Ruler} v=${v} on=${on} min=${min} max=${max} step=${step} label=${label} major=${major} unit=${unit} /></div>`;

// ── Questions and menus ──
/** An alert in the app's own style. Resolves to true or the typed text; null when cancelled. */
export function ask({ title: t, body, input, unit, ok = L('حسنًا'), cancel = L('إلغاء'), bad, numeric, placeholder, type }) {
  return new Promise(res => {
    buzz();
    const end = v => { app.dialog = null; refresh(); before?.focus?.(); res(v); }, before = document.activeElement;
    app.dialog = { t, body, input, unit, ok, cancel, bad, numeric, placeholder, type, end };
    refresh();
  });
}
export const tell = body => ask({ title: L('تنبيه'), body, cancel: null });
export function Dialog({ d }) {
  const [v, set] = useState(d.input ?? ''), el = useRef(), has = d.input != null;
  useEffect(() => { if (has) { el.current.focus(); el.current.select?.(); } else el.current.focus({ preventScroll: true }); }, []);
  const yes = () => d.end(has ? v : true), no = () => d.end(null);
  return html`<div class="dialog" onClick=${e => e.target === e.currentTarget && d.cancel && no()} onKeyDown=${e => { if (e.key === 'Escape') { e.stopPropagation(); no(); } if (e.key === 'Enter' && has) { e.preventDefault(); yes(); } }}>
    <div class="panel" role="alertdialog" aria-modal="true" aria-label=${d.t}><h3>${d.t}</h3>${d.body && html`<p>${d.body}</p>`}
      ${has && html`<div class="typed"><input ref=${el} type=${d.type ?? 'text'} value=${v} placeholder=${d.placeholder} inputmode=${d.numeric ? 'decimal' : null} dir="auto" onInput=${e => set(e.target.value)} />${d.unit && html`<span class="mute">${d.unit}</span>`}</div>`}
      <div class="row">${d.cancel && html`<button class="btn soft" onClick=${no}><span>${d.cancel}</span></button>`}<button ref=${has ? null : el} class=${cx('btn', d.bad ? 'bad' : 'primary')} onClick=${yes}><span>${d.ok}</span></button></div></div></div>`;
}
/** items: [label, action, isDestructive] */
export function menu(e, items) {
  e.stopPropagation(); buzz();
  const r = e.currentTarget.getBoundingClientRect(), list = items.filter(Boolean), h = list.length * 50 + 12, below = r.bottom + h + 12 < innerHeight;
  app.menu = { items: list, style: { [below ? 'top' : 'bottom']: (below ? r.bottom + 6 : innerHeight - r.top + 6) + 'px', left: Math.max(12, Math.min(innerWidth - 252, r.left + r.width / 2 - 120)) + 'px', transformOrigin: below ? 'top' : 'bottom' }, from: e.currentTarget };
  refresh();
}
export function Menu({ m }) {
  const box = useRef(), end = () => { app.menu = null; refresh(); m.from?.focus?.({ preventScroll: true }); };
  useEffect(() => { box.current.querySelector('button')?.focus({ preventScroll: true }); }, []);
  return html`<div class="menu-shade" onClick=${end} onKeyDown=${e => { if (e.key === 'Escape') { e.stopPropagation(); end(); } }}><div class="menu" role="menu" ref=${box} style=${m.style}>${m.items.map(([t, run, bad]) => html`<button role="menuitem" class=${bad ? 'bad' : ''} onClick=${ev => { ev.stopPropagation(); end(); run(); }}>${t}</button>`)}</div></div>`;
}
/** Appearance and language: the same two buttons at the end of the bar on every page. Nothing typed is lost. */
export const Look = () => {
  const dark = document.documentElement.classList.contains('dark');
  return html`<div class="look glass"><button aria-label=${dark ? L('الوضع الفاتح') : L('الوضع الداكن')} onClick=${() => { buzz(); app.setTheme(dark ? 1 : 2); }}><${Icon} key=${dark} n=${dark ? 'sun-horizon' : 'moon-stars'} s=${20} /></button>
    <button lang=${Lang.en ? 'ar' : 'en'} aria-label=${Lang.en ? 'العربية' : 'English'} onClick=${() => { buzz(); document.activeElement?.blur?.(); app.setLang(Lang.en ? 'ar' : 'en'); }}><span>${Lang.en ? 'ع' : 'EN'}</span></button></div>`;
};
/** A page's bar: a close or back button, a title, maybe one action, and the look buttons. */
export const Top = ({ t, nav, action, disabled, end }) => html`<header class="top"><button class="ic" onClick=${nav.close} aria-label=${nav.kind === 'page' ? L('رجوع') : L('إغلاق')}><${Icon} n=${nav.kind === 'page' ? back() : 'x'} s=${20} /></button><h2>${t}</h2>${end ?? (action ? html`<button class="save" disabled=${disabled} onClick=${action[1]}>${action[0]}</button>` : null)}<${Look} /></header>`;
export const Page = ({ t, nav, action, disabled, end, foot, children, cls }) => html`<${Top} t=${t} nav=${nav} action=${action} disabled=${disabled} end=${end} /><div class=${cx('scroll body', cls, foot && 'hasfoot')}>${children}</div>${foot && html`<div class="actions">${foot}</div>`}`;
