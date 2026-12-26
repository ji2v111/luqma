// Nothing the AI writes is saved before the user has read it: the page of a proposed recipe, and the foods of a proposed meal.
import { html, Look, useState, useEffect, useRef, Icon, Plate, Round, Heading, Btn, Form, Section, Page, Ring, cx, buzz, back, still } from './ui.js';
import { L, tr, sentences, Fmt, amount, total, title } from './core.js';
import { Cooking } from './logic.js';
import { app } from './state.js';
import { FoodDetail, MacroLine, Portions, intoMeal } from './food.js';
import { Ask, userRecipe } from './ask.js';
import { weightOf, gramsOf, tint } from './recipes.js';

const LOOKS = { ok: 'check', warn: 'warning', bad: 'x' };
/** Read to the end first: the button that adds it appears only when the last step has been on screen. */
export function RecipeReview({ nav, item, env, changed, tweak }) {
  const [r, setR] = useState(item.recipe), [seen, setSeen] = useState(0), [read, setRead] = useState(false), box = useRef(), last = useRef();
  const c = userRecipe(r), checks = Ask.check(r, env), stop = checks.some(x => x.state === 'bad'), orbit = r.ingredients.slice(0, 7);
  const put = ingredients => { const n = { ...r, ingredients }; setR(n); changed?.(n); };
  useEffect(() => {
    const o = new IntersectionObserver(l => { if (l.some(x => x.isIntersecting)) { setRead(true); buzz(14); o.disconnect(); } }, { root: box.current, threshold: 0.6 });
    o.observe(last.current); return () => o.disconnect();
  }, []);
  const scroll = e => { const b = e.currentTarget; b.previousElementSibling.classList.toggle('solid', b.scrollTop > 290); setSeen(Math.min(1, b.scrollTop / Math.max(1, b.scrollHeight - b.clientHeight))); };
  const on = () => { box.current.scrollBy({ top: box.current.clientHeight * 0.72, behavior: still() ? 'auto' : 'smooth' }); };
  const add = () => { if (app.change(L('انضافت لوصفاتك'), j => j.store.save('recipe', r))) nav.close(); };
  return html`<div class="dish recipe full2 review"><div class="dishbar"><button class="ic glass" aria-label=${L('رجوع')} onClick=${nav.close}><${Icon} n=${back()} s=${20} /></button><span class="grow"></span><${Look} /></div>
    <div class="scroll" ref=${box} onScroll=${scroll}><div class=${cx('orbit', tint(c))} aria-hidden="true"><div class="spinner" style=${{ '--n': orbit.length }}>${orbit.map((p, i) => html`<span style=${{ '--i': i }}><${Plate} food=${p.food} s=${64} /></span>`)}</div><${Plate} food=${c.food} s=${184} cls="mid" /></div>
      <div class="dishbody stack"><div class="intro center"><span class="brand s">${L('مسودة، راجعها قبل ما تنضاف')}</span><h2 dir="auto">${r.name}</h2>${r.about && html`<p class="mute">${r.about}</p>`}</div>
      <div class="badges mid">${[r.kitchen, ...(r.tags ?? [])].filter(Boolean).map(t => html`<span class="badge2">${tr(t)}</span>`)}</div>
      <section class="card checks">${checks.map(x => html`<p class=${x.state} key=${x.text}><i><${Icon} n=${LOOKS[x.state]} s=${14} /></i><span>${x.text}</span></p>`)}</section>
      <div class="rfacts">${[['clock', r.minutes, L('دقيقة')], ['list-numbers', r.steps.length, L('خطوات')], ['users', r.servings, L('أشخاص')], ['flame', app.energy(c.per.calories), app.energyUnit]].map(([i, a, b]) => html`<div><${Icon} n=${i} s=${20} /><b>${a}</b><small>${b}</small></div>`)}</div>
      <section class="card"><header class="row sp"><b>${L('للشخص الواحد')}</b></header><${MacroLine} n=${c.per} /></section>
      <${Heading} t=${L('المقادير')} />
      <p class="mute s hint">${L('اضغط أي مكوّن تعدل وزنه أو تحذفه')}</p>
      <div class="igrid">${r.ingredients.map((p, i) => html`<button key=${p.id} class="itile rise" style=${{ animationDelay: Math.min(i, 9) * 30 + 'ms' }} onClick=${() => nav.sheet(FoodDetail, { start: p, change: true, drop: r.ingredients.length > 2 && (() => put(r.ingredients.filter(x => x.id !== p.id))), pick: q => put(r.ingredients.map(x => (x.id === p.id ? { ...q, id: p.id } : x))) })}><${Plate} food=${p.food} s=${58} /><b class="two">${title(p.food)}</b><strong>${weightOf(gramsOf(p))}</strong><small>${p.food.source === 'ai' ? L('تقدير') : L('من لقمة')}</small><i class="pen"><${Icon} n="note-pencil" s=${13} /></i></button>`)}</div>
      <${Heading} t=${L('الخطوات')} />
      <ol class="path">${r.steps.map((s, i) => { const min = Cooking.minutes(s), use = Cooking.used(s, r.ingredients); return html`<li key=${i}><span class="num">${i + 1}</span><div class="stepcard"><p dir="auto">${s}</p>${(use.length > 0 || min) && html`<div class="uses">${use.slice(0, 5).map(p => html`<span title=${title(p.food)}><${Plate} food=${p.food} s=${38} /></span>`)}${min && html`<span class="timerpill"><${Icon} n="timer" s=${16} />${L('%@ دقيقة', min)}</span>`}</div>`}</div></li>`; })}</ol>
      <p class="mute s hint" ref=${last}>${L('كتبها AI والقيم تقريبية. تنحفظ في جوالك فقط، وتقدر تعدلها أو تحذفها بعدين')}</p></div></div>
    <div class="actions">${stop ? html`<p class="mute s center">${L('ما نقدر نضيفها كذا، اطلب تعديلها')}</p>` : null}<div class="row"><button class="btn soft slim" onClick=${() => { nav.close(); tweak?.(); }}>${L('اطلب تعديل')}</button>
      ${read && !stop ? html`<${Btn} cls="primary pop" icon="plus" onClick=${add}>${L('أضفها لوصفاتي')}<//>` : html`<button class="btn primary waitread" disabled=${read && stop} onClick=${on}><${Ring} f=${read ? 1 : seen} s=${24} w=${3} color="var(--on)" track="color-mix(in srgb,var(--on) 30%,transparent)" />${L('كمّل المراجعة')}</button>`}</div></div></div>`;
}

/** Foods the user told the coach they ate. */
export function LogReview({ nav, items: start, done }) {
  const [items, set] = useState(start), n = total(items.map(amount));
  const add = () => intoMeal(null, i => { if (app.log(items, i)) { done(app.mealName(i)); nav.close(); } }, { name: items.map(p => title(p.food)).slice(0, 3).join(L('، ')), kcal: n.calories });
  return html`<${Page} t=${L('راجع قبل التسجيل')} nav=${nav} foot=${html`<${Btn} disabled=${!items.length} onClick=${add}>${L('تسجيل %@ أصناف', items.length)}<//>`}><${Form}>
    <${Section}><${MacroLine} n=${n} /><//><${Portions} t=${L('راجع الأصناف والكميات')} items=${items} on=${set} nav=${nav} /><//><//>`;
}
