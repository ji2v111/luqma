import { html, Look, useState, Icon, Plate, Round, Num, Ring, Heading, Rows, Rise, Btn, Card, Empty, Chips, menu, ask, cx, buzz, back, dayTitle } from './ui.js';
import { L, tr, Fmt, Day, newID, portion, recipePerServing, recipeFood } from './core.js';
import { Planner, PlanRules, Cooking } from './logic.js';
import { app, Nav, Prefs, refresh } from './state.js';
import { Recipes, openRecipe } from './recipes.js';
import { TabTitle } from './today.js';
import { PlanBuilder, PlanPick, planOptions, splitNote } from './planbuild.js';

export const left = () => { const s = app.summary(Day.key()); return { calories: s.remaining, protein: Math.max(0, s.goal.target.protein - s.food.protein) }; };

export function Plan() {
  const tab = app.planTab ?? 0, setTab = t => { app.planTab = t; refresh(); }, days = Array.from({ length: 14 }, (_, i) => Day.add(Day.key(), i)), plan = app.store.between('plan', days[0], days[13]);
  return html`<${TabTitle} t=${L('الخطة')} sub=${L('وصفات وخطة أسبوعك ومقاضيه')} /><div class="stack"><${Chips} items=${[[0, L('الوصفات')], [1, L('خطتي')], [2, L('المقاضي')]]} pick=${tab} on=${setTab} />
    <div class="stack fade" key=${tab}>${tab === 0 ? html`<${Recipes} />` : tab === 1 ? html`<${Week} days=${days} plan=${plan} />` : html`<${Groceries} plan=${plan} />`}</div></div>`;
}

function Week({ days, plan }) {
  const o = planOptions(), slots = Planner.slots(o), note = splitNote(slots), goalOf = d => app.journal.goal(d).base;
  const make = async (options, done) => {
    if (plan.length && !await ask({ title: L('خطة جديدة تستبدل الخطة الحالية'), ok: L('استبدال'), bad: true })) return;
    const fresh = Planner.plan(days.slice(0, options.days), goalOf, app.catalog, options);
    if (!fresh.length) return app.show(L('ما قدرنا نبني خطة بهالاختيارات'));
    done?.(); Prefs.set('groceries', []);
    app.change(L('خطتك جاهزة'), j => { plan.forEach(m => j.store.delete('plan', m.id)); fresh.forEach(m => j.store.save('plan', m)); });
  };
  const build = () => Nav.open(PlanBuilder, { make }, 'page');
  const again = d => { const fresh = Planner.plan([d], goalOf, app.catalog, o); if (!fresh.length) return app.show(L('ما فيه بديل بهالخيارات')); app.change(L('تغيرت وجبات اليوم'), j => { plan.filter(p => p.date === d && !p.logged).forEach(m => j.store.delete('plan', m.id)); fresh.filter(m => !plan.some(p => p.date === d && p.logged && p.meal === m.meal)).forEach(m => j.store.save('plan', m)); }); };
  const swap = p => { const n = recipePerServing(p.recipe); Nav.open(PlanPick, { t: L('بدّل %@', tr(p.recipe.name)), meal: p.meal, calories: n.calories * p.servings, protein: (n.protein ?? 0) * p.servings, side: Planner.isSide(app.catalog.find(c => c.id === p.recipe.id) ?? { tags: [] }, p.meal), not: p.recipe.id, on: (c, servings) => app.change(null, j => j.store.save('plan', { ...p, recipe: c.recipe, servings, logged: false })) }); };
  const add = (d, e) => menu(e, [...new Set([...o.meals, 3])].map(m => [app.mealName(m), () => { const s = slots.find(x => x.meal === m), g = goalOf(d), share = s?.share ?? 0.1; Nav.open(PlanPick, { t: L('أضف إلى %@', app.mealName(m)), meal: m, calories: g.calories * share, protein: g.protein * share, on: (c, servings) => app.change(L('انضافت للخطة'), j => j.store.save('plan', { id: newID(), date: d, meal: m, recipe: c.recipe, servings, logged: false })) }); }]));
  const planned = p => {
    const food = recipeFood(p.recipe), name = tr(p.recipe.name), c = app.catalog.find(x => x.id === p.recipe.id) ?? { id: p.recipe.id, recipe: p.recipe, tags: [], minutes: 0, per: recipePerServing(p.recipe), food };
    return html`<div class="food"><button class="main" onClick=${() => openRecipe(c)}><${Plate} food=${food} s=${54} /><span class="grow"><b class="two">${name}</b><span class="mute s">${[app.mealName(p.meal), L('%@ حصة', Fmt.num(p.servings, 2)), app.energy(food.nutrients.calories * p.servings)].join(L('، '))}</span></span></button>
      ${p.logged ? html`<span role="img" aria-label=${L('مسجلة')}><${Round} n="check" bg="var(--brand)" fg="var(--on)" /></span>` : html`<button class="ic" aria-label=${L('خيارات %@', name)} onClick=${e => menu(e, [[L('بدّلها بوصفة ثانية'), () => swap(p)], ...(p.servings > 0.5 ? [[L('قلل الكمية'), () => app.change(null, j => j.store.save('plan', { ...p, servings: p.servings - 0.25 }))]] : []), ...(p.servings < 4 ? [[L('زد الكمية'), () => app.change(null, j => j.store.save('plan', { ...p, servings: p.servings + 0.25 }))]] : []), [L('حذف'), () => app.change(null, j => j.store.delete('plan', p.id)), true]])}><${Icon} n="dots-three" s=${22} /></button>
        <button class="plus" aria-label=${L('سجّل %@', name)} onClick=${() => { buzz(14); app.change(L('انضافت لليوميات'), j => { j.add([portion(food, 0, p.servings)], p.date, Math.min(p.meal, app.settings.mealNames.length - 1)); j.store.save('plan', { ...p, logged: true }); }); }}><${Round} n="plus" /></button>`}</div>`;
  };
  const facts = [[...o.meals.map(m => app.mealName(m)), ...(o.snacks ? [L('سناك') + (o.snacks > 1 ? ' × ' + o.snacks : '')] : [])].join(L('، ')), o.kitchens.length ? (o.kitchens.length === 1 ? tr(o.kitchens[0]) : L('%@ مطبخ', o.kitchens.length)) : L('كل المطابخ'), o.minutes ? L('لين %@ دقيقة', o.minutes) : null, ...(PlanRules.meats.every(m => o.out.includes(m)) ? [L('بدون لحوم')] : []), ...o.out.filter(x => !(PlanRules.meats.includes(x) && PlanRules.meats.every(m => o.out.includes(m)))).slice(0, 4).map(x => L('بدون %@', tr(PlanRules.foods.find(g => g.id === x)?.name ?? x))), o.moreProtein ? L('بروتين أكثر') : null, o.cookTwice ? L('طبخ كل يومين') : null].filter(Boolean);
  return html`<${Card} title=${L('خطة على قد هدفك')} link=${plan.length ? [L('عدّل الخيارات'), build] : null}><p class="mute s">${L('اختر وجباتك ومطابخك وما لا تأكله، ونوزع سعراتك وبروتينك عليها')}</p><div class="wrapchips facts">${facts.map(f => html`<button key=${f} class="chip" onClick=${build}>${f}</button>`)}</div>
      <${Btn} icon="sparkle" cls=${plan.length ? 'soft' : 'primary'} onClick=${() => (plan.length ? make(o) : build())}>${plan.length ? L('أنشئ خطة جديدة') : L('ابنِ خطتك')}<//><//>
    ${plan.length > 0 && note && html`<div class="splitnote card row"><${Icon} n="info" s=${19} /><span><b>${note[0]}</b></span></div>`}
    ${!plan.length && html`<${Empty} icon="calendar-blank" t=${L('ما عندك خطة')} text=${L('ابنِ خطتك وتطلع لك وجبات كل يوم هنا')} />`}
    ${days.map((d, i) => { const order = m => (m.meal === 3 ? 1.5 : m.meal), m = plan.filter(p => p.date === d).sort((a, b) => order(a) - order(b)); return m.length > 0 && html`<${Rise} key=${d} i=${Math.min(i, 4)} cls="stack8"><div class="heading"><h2 class="grow">${dayTitle(d)}<small class="mute">${app.energy(m.reduce((t, p) => t + recipePerServing(p.recipe).calories * p.servings, 0))} ${app.energyUnit}${L('، ')}${L('بروتين %@ غ', Fmt.int(m.reduce((t, p) => t + (recipePerServing(p.recipe).protein ?? 0) * p.servings, 0)))}</small></h2><button class="ic" aria-label=${L('أضف وصفة لهذا اليوم')} onClick=${e => add(d, e)}><${Icon} n="plus" s=${20} /></button><button class="ic" aria-label=${L('غيّر وجبات هذا اليوم')} onClick=${() => again(d)}><${Icon} n="arrows-clockwise" s=${20} /></button></div><${Rows} items=${m} row=${planned} /><//>`; })}`;
}

const weight = g => (g >= 1000 ? `${Fmt.num(g / 1000, 2)} ${L('كغ')}` : `${Fmt.int(g)} ${L('غ')}`);
function Groceries({ plan }) {
  const list = Planner.groceries(plan.filter(p => !p.logged)), done = new Set(Prefs.get('groceries', [])), got = list.filter(g => done.has(g.name)).length;
  if (!list.length) return html`<${Empty} card icon="shopping-cart" t=${L('القائمة فاضية')} text=${L('أنشئ خطة وتطلع لك المقاضي هنا')} />`;
  const text = () => list.filter(g => !done.has(g.name)).map(g => `• ${Cooking.name(app.foods.named(g.name) ?? { name: g.name })}: ${weight(g.grams)}`).join('\n');
  const copy = async () => { try { await navigator.clipboard.writeText(text()); buzz(14); app.show(L('انتسخت المقاضي')); } catch { app.show(L('ما قدرنا ننسخ. جرّب المشاركة')); } };
  const share = async () => { try { await navigator.share({ text: text() }); } catch { /* closed */ } };
  return html`<div class="card row wide"><${Ring} f=${got / list.length} s=${60}><span class="brand"><${Icon} n="shopping-cart" s=${22} /></span><//><span class="grow"><b>${L('%@ من %@ في السلة', got, list.length)}</b><span class="mute s">${L('مقاضي الأيام اللي ما سجلتها')}</span></span></div>
    <div class="row pair"><${Btn} icon="copy" disabled=${got === list.length} onClick=${copy}>${L('انسخ المقاضي')}<//>${navigator.share && html`<${Btn} cls="soft" icon="export" onClick=${share}>${L('مشاركة')}<//>`}</div>
    <${Rows} items=${list} id=${g => g.name} row=${g => { const on = done.has(g.name); return html`<button class=${cx('tick', on && 'on')} aria-pressed=${on} onClick=${() => { buzz(); if (on) done.delete(g.name); else done.add(g.name); Prefs.set('groceries', [...done]); refresh(); }}><i><${Icon} n="check" s=${16} /></i><b class="grow">${Cooking.name(app.foods.named(g.name) ?? { name: g.name })}</b><span class="mute s">${weight(g.grams)}</span></button>`; }} />`;
}
