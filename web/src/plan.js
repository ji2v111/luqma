import { html, Look, useState, Icon, Plate, Round, Num, Ring, Heading, Rows, Rise, Btn, Card, Empty, Toggle, Ruler, Chips, menu, ask, cx, buzz, back, dayTitle } from './ui.js';
import { L, tr, Fmt, Day, fold, scale, portion, recipePerServing, recipeFood, title } from './core.js';
import { Planner, TAGS, HIGH_PROTEIN, QUICK, BREAKFAST, SNACK, MAIN, VEGETARIAN } from './logic.js';
import { app, Nav, Prefs, refresh } from './state.js';
import { Recipes, openRecipe } from './recipes.js';
import { TabTitle } from './today.js';

export const left = () => { const s = app.summary(Day.key()); return { calories: s.remaining, protein: Math.max(0, s.goal.target.protein - s.food.protein) }; };

export function Plan() {
  const [tab, setTab] = useState(0), days = Array.from({ length: 7 }, (_, i) => Day.add(Day.key(), i)), plan = app.store.between('plan', days[0], days[6]);
  return html`<${TabTitle} t=${L('الخطة')} sub=${L('وصفات وخطة أسبوعك ومقاضيه')} /><div class="stack"><${Chips} items=${[[0, L('الوصفات')], [1, L('خطتي')], [2, L('المقاضي')]]} pick=${tab} on=${setTab} />
    <div class="stack fade" key=${tab}>${tab === 0 ? html`<${Recipes} />` : tab === 1 ? html`<${Week} days=${days} plan=${plan} />` : html`<${Groceries} plan=${plan} />`}</div></div>`;
}

function Week({ days, plan }) {
  const veg = Prefs.get('planVeg', false), quick = Prefs.get('planQuick', false), pref = k => v => { Prefs.set(k, v); refresh(); };
  const make = async () => {
    if (plan.length && !await ask({ title: L('خطة جديدة تستبدل الخطة الحالية'), ok: L('استبدال'), bad: true })) return;
    const fresh = Planner.plan(days, d => app.journal.goal(d).base, app.catalog, { vegetarian: veg, quickOnly: quick });
    Prefs.set('groceries', []);
    app.change(L('خطتك جاهزة'), j => { plan.forEach(m => j.store.delete('plan', m.id)); fresh.forEach(m => j.store.save('plan', m)); });
  };
  const swap = p => {
    const kind = p.meal === 0 ? BREAKFAST : p.meal === 3 ? SNACK : MAIN, want = recipePerServing(p.recipe).calories * p.servings, l = app.catalog.filter(c => c.tags.includes(kind) && c.id !== p.recipe.id && (!veg || c.tags.includes(VEGETARIAN)) && (!quick || c.tags.includes(QUICK))), c = l[Math.floor(Math.random() * l.length)];
    if (!c) return app.show(L('ما فيه بديل بهالخيارات'));
    app.change(null, j => j.store.save('plan', { ...p, recipe: c.recipe, logged: false, servings: Math.min(2.5, Math.max(0.5, Math.round(want / c.per.calories * 4) / 4)) }));
  };
  const planned = p => {
    const food = recipeFood(p.recipe), name = tr(p.recipe.name), c = app.catalog.find(x => x.id === p.recipe.id) ?? { id: p.recipe.id, recipe: p.recipe, tags: [], minutes: 0, per: recipePerServing(p.recipe), food };
    return html`<div class="food"><button class="main" onClick=${() => openRecipe(c)}><${Plate} food=${food} s=${54} /><span class="grow"><b class="two">${name}</b><span class="mute s">${[app.mealName(p.meal), L('%@ حصة', Fmt.num(p.servings, 2)), app.energy(food.nutrients.calories * p.servings)].join(L('، '))}</span></span></button>
      ${p.logged ? html`<span role="img" aria-label=${L('مسجلة')}><${Round} n="check" bg="var(--brand)" fg="var(--on)" /></span>` : html`<button class="ic" aria-label=${L('خيارات %@', name)} onClick=${e => menu(e, [[L('بدّلها بوصفة ثانية'), () => swap(p)], [L('حذف'), () => app.change(null, j => j.store.delete('plan', p.id)), true]])}><${Icon} n="dots-three" s=${22} /></button>
        <button class="plus" aria-label=${L('سجّل %@', name)} onClick=${() => { buzz(14); app.change(L('انضافت لليوميات'), j => { j.add([portion(food, 0, p.servings)], p.date, Math.min(p.meal, app.settings.mealNames.length - 1)); j.store.save('plan', { ...p, logged: true }); }); }}><${Round} n="plus" /></button>`}</div>`;
  };
  return html`<${Card} title=${L('خطة على قد هدفك')}><p class="mute s">${L('نختار الوجبات والكميات حسب هدف سعراتك وبروتينك.')}</p><${Toggle} a=${L('نباتي')} v=${veg} on=${pref('planVeg')} /><${Toggle} a=${L('وصفات سريعة فقط')} v=${quick} on=${pref('planQuick')} /><${Btn} icon="sparkle" cls=${plan.length ? 'soft' : 'primary'} onClick=${make}>${plan.length ? L('أنشئ خطة جديدة') : L('أنشئ خطة 7 أيام')}<//><//>
    ${!plan.length && html`<${Empty} icon="calendar-blank" t=${L('ما عندك خطة')} text=${L('أنشئ خطة وتطلع لك وجبات الأسبوع هنا.')} />`}
    ${days.map((d, i) => { const order = m => (m.meal === 3 ? 1.5 : m.meal), m = plan.filter(p => p.date === d).sort((a, b) => order(a) - order(b)); return m.length > 0 && html`<${Rise} key=${d} i=${Math.min(i, 4)} cls="stack8"><div class="heading"><h2>${dayTitle(d)}</h2><span class="mute s">${app.energy(m.reduce((t, p) => t + recipePerServing(p.recipe).calories * p.servings, 0))} ${app.energyUnit}</span></div><${Rows} items=${m} row=${planned} /><//>`; })}`;
}

const weight = g => (g >= 1000 ? `${Fmt.num(g / 1000, 2)} ${L('كغ')}` : `${Fmt.int(g)} ${L('غ')}`);
function Groceries({ plan }) {
  const list = Planner.groceries(plan.filter(p => !p.logged)), done = new Set(Prefs.get('groceries', [])), got = list.filter(g => done.has(g.name)).length;
  if (!list.length) return html`<${Empty} card icon="shopping-cart" t=${L('القائمة فاضية')} text=${L('أنشئ خطة وتطلع لك المقاضي هنا.')} />`;
  const share = async () => { const text = list.map(g => `• ${tr(g.name)}: ${weight(g.grams)}`).join('\n'); try { if (navigator.share) await navigator.share({ text }); else { await navigator.clipboard.writeText(text); app.show(L('انتسخت القائمة')); } } catch { /* closed */ } };
  return html`<div class="card row wide"><${Ring} f=${got / list.length} s=${60}><span class="brand"><${Icon} n="shopping-cart" s=${22} /></span><//><span class="grow"><b>${L('%@ من %@ في السلة', got, list.length)}</b><span class="mute s">${L('مقاضي الأيام اللي ما سجلتها')}</span></span><button class="plus" aria-label=${L('مشاركة القائمة')} onClick=${share}><${Round} n="export" /></button></div>
    <${Rows} items=${list} id=${g => g.name} row=${g => { const on = done.has(g.name); return html`<button class=${cx('tick', on && 'on')} aria-pressed=${on} onClick=${() => { buzz(); if (on) done.delete(g.name); else done.add(g.name); Prefs.set('groceries', [...done]); refresh(); }}><i><${Icon} n="check" s=${16} /></i><b class="grow">${tr(g.name)}</b><span class="mute s">${weight(g.grams)}</span></button>`; }} />`;
}
