// The scene behind a screen: dunes under a sky that follows the clock. The sun crosses by day, a crescent and stars by night.
// App/Sources/Dunes.swift draws the same scene from the same table.
import { html, useState, useEffect } from '../vendor/preact.js';

// hour, then for light and dark: sky top, middle, horizon, glow, three dunes from far to near; then how much stars and clouds show
const KEYS = [
  [0, 'C3CCEA D6D6EE E9E1EE FFFFFF C6CDE2 C6D4DB CCDCD8', '0A1730 12394A 1B5551 5FD3A8 1B5450 164641 113631', 1, 0],
  [4.6, 'C3CCEA D6D6EE E9E1EE FFFFFF C6CDE2 C6D4DB CCDCD8', '0A1730 12394A 1B5551 5FD3A8 1B5450 164641 113631', 1, 0],
  [6, 'CFE0EE FFE0CC FFD0B4 FF9E6E EFC8B6 E3CFB8 D0DABF', '122138 3A3148 5E3A38 FF9A62 44353F 293A3A 183530', .25, .4],
  [8, 'CDEAEC E9F1DA FFE9BF FFC96B F2DAB0 DDE0B4 C9DEBD', '0E2E40 1A474C 414A38 FFC46B 33443A 1F4239 15382F', 0, .8],
  [12, 'BFE4F0 DDF0EC FFF2CF FFE08A F3E2B6 DAE3B4 C1DEBD', '0F3344 184C50 2B5144 FFD98A 284C40 1B433A 14372F', 0, 1],
  [16, 'FFE6B8 FFDFB4 FFE8C8 FFB25E F6D6AC E5D9AF D0DDBA', '242B38 4A3A2C 5A4228 FFB050 473D2C 2C3C34 18352E', 0, .8],
  [18, 'FFD6B2 FFC4A2 FFD2B2 FF7E4E F4BBA0 E6C5AC D2D3B6', '241B35 54293A 703A2C FF7A45 552E30 382F34 1C332E', .1, .6],
  [19.3, 'D3C7E8 F0CFDB FFD8C6 FF9A8A D9C0D1 CFC9D2 CAD6CD', '141732 33264A 50304A F08A7A 382A42 243441 15302C', .6, .2],
  [20.6, 'C3CCEA D6D6EE E9E1EE FFFFFF C6CDE2 C6D4DB CCDCD8', '0A1730 12394A 1B5551 5FD3A8 1B5450 164641 113631', 1, 0],
  [24, 'C3CCEA D6D6EE E9E1EE FFFFFF C6CDE2 C6D4DB CCDCD8', '0A1730 12394A 1B5551 5FD3A8 1B5450 164641 113631', 1, 0],
].map(([h, light, dark, stars, clouds]) => ({ h, light: rgb(light), dark: rgb(dark), stars, clouds }));
function rgb(s) { return s.split(' ').map(c => [0, 2, 4].map(i => parseInt(c.slice(i, i + 2), 16))); }
const NAMES = ['s0', 's1', 's2', 'glow', 'r0', 'r1', 'r2'];
export const RISE = 6, SET = 18;

/** What the sky looks like at an hour from 0 to 24. Places are parts of the width, and points from the top. */
export function skyAt(hour) {
  const h = ((hour % 24) + 24) % 24, i = Math.max(1, KEYS.findIndex(k => k.h > h)), a = KEYS[i - 1], b = KEYS[i], t = (h - a.h) / (b.h - a.h), mix = (x, y) => x + (y - x) * t;
  const colors = m => a[m].map((c, k) => c.map((v, q) => Math.round(mix(v, b[m][k][q]))));
  const day = (h - RISE) / (SET - RISE), night = ((h - SET - .5 + 24) % 24) / (24 - (SET - RISE) - 1);
  const sun = { x: .1 + .8 * day, y: 322 - 250 * Math.sin(Math.PI * day), up: day > -.09 && day < 1.09 }, moon = { x: .14 + .72 * night, y: 306 - 224 * Math.sin(Math.PI * night), up: night >= 0 && night <= 1 };
  // White text of the dark look crosses the upper sky, so what shines there is dimmed.
  sun.dim = Math.min(1, Math.max(.15, (sun.y - 215) / 60));
  moon.dim = moon.y > 215 || (moon.x > .38 && moon.x < .58) ? 1 : .4;
  return {
    light: colors('light'), dark: colors('dark'), stars: mix(a.stars, b.stars), clouds: mix(a.clouds, b.clouds),
    sun, moon,
  };
}
export const hourNow = (d = new Date()) => d.getHours() + d.getMinutes() / 60;

/** One dune of two equal halves, so sliding it by half its width never shows a seam. */
function dune(y, amp, k, phase) {
  let d = 'M0 560';
  for (let x = 0; x <= 200; x += 2) { const a = x / 100 * 2 * Math.PI; d += `L${x} ${(y + amp * Math.sin(a * k + phase) + amp * .4 * Math.sin(a * (k + 1) + phase * 2.1)).toFixed(1)}`; }
  return d + 'L200 560Z';
}
const DUNES = [[322, 24, 2, .4], [366, 20, 2, 2.2], [412, 17, 3, 4.1], [478, 11, 2, 1.1]].map(d => dune(...d));
const rand = (i, k) => Math.abs(Math.sin(i * 12.9898 + k * 78.233) * 43758.5453) % 1;
const STARS = Array.from({ length: 46 }, (_, i) => ({ left: rand(i, 1) * 100 + '%', top: 8 + rand(i, 2) * 290 + 'px', '--r': 1 + rand(i, 3) * 1.7 + 'px', animationDelay: -rand(i, 4) * 6 + 's' }));

/** `hour` fixes the time, for a screen that has its own. Otherwise it follows the clock. */
export function Sky({ hour }) {
  const [now, tick] = useState(hourNow());
  useEffect(() => {
    if (hour != null) return;
    const go = () => !document.hidden && tick(hourNow()), t = setInterval(go, 60000);
    document.addEventListener('visibilitychange', go); go();
    return () => { clearInterval(t); document.removeEventListener('visibilitychange', go); };
  }, [hour]);
  const s = skyAt(hour ?? now), v = { '--stars': s.stars, '--clouds': s.clouds };
  for (const [m, p] of [['light', 'l'], ['dark', 'k']]) s[m].forEach((c, i) => { v[`--${p}-${NAMES[i]}`] = `rgb(${c})`; });
  const at = o => ({ left: o.x * 100 + '%', top: o.y + 'px', opacity: o.up ? 1 : 0, '--dim': o.dim });
  return html`<div class="sky" style=${v} aria-hidden="true">
    <div class="stars">${STARS.map(x => html`<i style=${x}></i>`)}</div>
    <div class="orbs"><i class="skysun" style=${at(s.sun)}></i><i class="skymoon" style=${at(s.moon)}></i></div>
    <div class="clouds"><i></i><i></i><i></i></div>
    ${DUNES.map((d, i) => html`<div class="dune" style=${{ '--i': i }}><svg viewBox="0 0 200 560" preserveAspectRatio="none"><path d=${d} /></svg></div>`)}</div>`;
}
