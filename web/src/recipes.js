// Recipes: browsing them by kind and kitchen, the short page, the full recipe, and cooking step by step.
import { html, Look, useState, useEffect, useRef, Icon, Plate, Round, Num, Ring, Heading, Rise, Btn, Empty, Ruler, Chips, Rows, FoodRow, menu, ask, cx, buzz, back, forward } from './ui.js';
import { L, tr, sentences, Fmt, Day, fold, scale, portion, title, amountText } from './core.js';
import { Planner, PlanRules, TAGS, HIGH_PROTEIN, QUICK, BREAKFAST, SOUP, SWEET, VEGETARIAN, Cooking } from './logic.js';
import { app, Nav, Prefs } from './state.js';
import { intoMeal, MacroLine, FoodDetail, RecipeEditor, RecipeImport, HeartOff, SearchView } from './food.js';
import { askCoach, tweakRecipe } from './coach.js';
import { Shared } from './shared.js';
import { left } from './plan.js';

const facts = c => [`${app.energy(c.per.calories)} ${app.energyUnit}`, L('بروتين %@ غ', Fmt.int(c.per.protein)), L('%@ دقيقة', c.minutes)].join(L('، '));
export const openRecipe = c => Nav.open(RecipeDetail, { item: c }, 'page');
export const logRecipe = (c, n = 1, done) => intoMeal(null, i => { if (c.today !== false) app.day = Day.key(); app.log([portion(c.food, 0, n)], i); done?.(); }, { name: tr(c.recipe.name), kcal: c.per.calories * n });
/** For places that log without opening the recipe: asks how much was eaten first. */
export const eatRecipe = c => Nav.open(EatSheet, { item: c }, 'small');
const TINTS = ['a', 'b', 'c', 'd', 'e', 'f'];
export const tint = c => 't' + TINTS[[...c.id].reduce((n, x) => (n * 31 + x.codePointAt(0)) % 9973, 7) % 6];
const PAGE = 20;

/** Round pictures of the world's kitchens; the same strip leads to dishes and to recipes. */
export const Kitchens = ({ items, pick, on, all }) => html`<div class="shelf kitchens">${items.map(k => html`<button key=${k.name} class=${cx(k.name === pick && 'on')} aria-pressed=${k.name === pick} onClick=${() => { buzz(); on(k.name === pick ? null : k.name); }}><span><${Plate} food=${k.food} s=${64} /></span><b>${tr(k.name)}</b><small>${k.count}</small></button>`)}${all && html`<button onClick=${all}><span><${Round} n="globe-hemisphere" s=${64} /></span><b>${L('الكل')}</b><small> </small></button>`}</div>`;

/** Cards of recipes, a page of them at a time. */
function Grid({ list, reset }) {
  const [shown, setShown] = useState(PAGE), fav = c => app.isFavourite(c.food.id);
  useEffect(() => setShown(PAGE), [reset]);
  return html`<div class="rgrid">${list.slice(0, shown).map((c, i) => html`<button key=${c.id} class="rcard rise" style=${{ animationDelay: Math.min(i % PAGE, 6) * 40 + 'ms' }} onClick=${() => openRecipe(c)}><span class=${cx('top', tint(c))}><${Plate} food=${c.food} s=${118} />${fav(c) && html`<i><${Icon} n="heart-fill" s=${16} /></i>`}${(c.chat || c.shared) && html`<i class="ai"><${Icon} n=${c.shared ? 'users' : 'sparkle'} s=${15} /></i>`}</span>
      <span class="txt"><b class="two">${tr(c.recipe.name)}</b><small class="two">${tr(c.about)}</small><span class="bits"><em><${Icon} n="flame" s=${13} />${app.energy(c.per.calories)}</em>${c.minutes > 0 && html`<em><${Icon} n="clock" s=${13} />${L('%@ د', c.minutes)}</em>`}</span></span></button>`)}</div>
    ${list.length > shown && html`<${Btn} cls="soft" onClick=${() => setShown(shown + PAGE)}>${L('عرض المزيد (%@)', list.length - shown)}<//>`}`;
}
const NONE = () => html`<${Empty} card icon="fork-knife" t=${L('ما لقينا وصفة')} text=${L('جرّب اسمًا ثانيًا أو نوعًا ثانيًا')} />`;
const holds = q => c => [c.recipe.name, ...c.kitchens, ...c.recipe.ingredients.map(p => p.food.name)].some(s => fold(s).includes(q) || fold(tr(s)).includes(q));
const order = (list, q) => { const fav = c => app.isFavourite(c.food.id); return list.sort((a, b) => fav(b) - fav(a) || (q ? fold(b.recipe.name).includes(q) - fold(a.recipe.name).includes(q) : 0)); };
/** Recipes the user keeps: what the coach wrote, and what they wrote or brought in themselves. */
export const MINE = { chat: () => L('من المدرب'), own: () => L('وصفاتي'), shared: () => L('من الناس') };
const mineOf = k => k === 'shared' ? app.shared : app.myRecipes.filter(c => (k === 'chat' ? c.chat : !c.chat));
const asking = text => askCoach(text ? L('اكتب لي وصفة %@', text) : L('اكتب لي وصفة '), { type: !text });

export function Recipes() {
  const [tag, setTag] = useState(null), [text, setText] = useState(''), browsing = !text && !tag, q = fold(text), fav = c => app.isFavourite(c.food.id);
  const hero = Planner.suggestions(app.suited, left(), 1)[0] ?? app.catalog[0], mine = app.myRecipes;
  const list = order([...mine, ...app.catalog, ...app.shared].filter(c => (!tag || c.tags.includes(tag)) && (!q || holds(q)(c))), q);
  const shelf = (t, g) => html`<div class="shelfwrap"><${Heading} t=${t} link=${[L('الكل'), () => setTag(g)]} /><div class="shelf">${app.catalog.filter(c => c.tags.includes(g)).slice(0, 10).map(c => html`<button key=${c.id} class=${tint(c)} onClick=${() => openRecipe(c)}><${Plate} food=${c.food} s=${116} /><b class="two">${tr(c.recipe.name)}</b><span>${app.energy(c.per.calories)} ${app.energyUnit}</span></button>`)}</div></div>`;
  return html`<label class="search"><${Icon} n="magnifying-glass" s=${20} /><input dir="auto" autocomplete="off" placeholder=${L('ابحث باسم الوصفة أو مكوّن')} value=${text} onInput=${e => setText(e.target.value)} />${text && html`<button aria-label=${L('مسح')} onClick=${() => setText('')}><${Icon} n="x" s=${17} /></button>`}</label>
    ${browsing && html`<${FavBar} /><${KitchenWall} />`}
    ${browsing && hero && html`<${Rise}><div class="herocard" onClick=${() => openRecipe(hero)}><${Plate} food=${hero.food} s=${250} /><div><span>${L('تناسب الباقي من يومك')}</span><h2><button onClick=${() => openRecipe(hero)}>${tr(hero.recipe.name)}</button></h2><p>${facts(hero)}</p>
      <div class="row"><button class="white" onClick=${e => { e.stopPropagation(); eatRecipe(hero); }}>${L('أضفها ليومك')}</button><button class="heart" aria-pressed=${fav(hero)} aria-label=${fav(hero) ? L('إزالة من المفضلة') : L('إضافة للمفضلة')} onClick=${e => { e.stopPropagation(); buzz(14); app.favourite(hero.food); }}><${Icon} n=${fav(hero) ? 'heart-fill' : 'heart'} s=${21} /></button></div></div></div><//>`}
    <${Chips} items=${[[null, L('كل الأنواع')], ...TAGS.map(t => [t, tr(t)])]} pick=${tag} on=${setTag} />
    ${browsing && html`${shelf(L('جاهزة بسرعة'), QUICK)}${shelf(L('بروتين عالي'), HIGH_PROTEIN)}${shelf(L('فطورك'), BREAKFAST)}${shelf(L('شوربات تدفّي'), SOUP)}${shelf(L('حلى بحساب'), SWEET)}`}
    <${Heading} t=${browsing ? L('كل الوصفات') : L('%@ وصفة', list.length)} />
    ${list.length ? html`<${Grid} list=${list} reset=${tag + q} />` : html`<${NONE} />`}
    ${text && html`<${AskCard} text=${text} />`}`;
}
/** What to do when a recipe is not here. */
const AskCard = ({ text }) => html`<button class="askcard" onClick=${() => asking(text)}><${Round} n="sparkle" s=${46} bg="rgba(255,255,255,.18)" fg="#fff" /><span class="grow"><b>${text ? L('خل المدرب يكتب لك %@', text) : L('ما لقيت وصفتك؟')}</b><small>${L('بالمقادير والأوقات، وتراجعها قبل ما تنضاف')}</small></span><${Icon} n=${forward()} s=${18} /></button>`;

/** Everything with a heart on it, in one place. */
export function Favourites({ nav }) {
  const [kind, setKind] = useState(null), all = app.store.all('favorite').reverse(), q = n => all.filter(f => f.food.id.startsWith('recipe:') === n), recipes = q(true), foods = q(false);
  const known = new Map(recipes.length ? [...app.shared, ...app.catalog, ...app.myRecipes].map(c => ['recipe:' + c.id, c]) : []), top = all[0]?.food;
  const row = f => { const c = known.get(f.food.id), p = portion(f.food);
    return html`<div class="r favrow" key=${f.id}><${HeartOff} f=${f} />${c ? html`<${FoodRow} p=${p} detail=${c.minutes > 0 ? L('%@ دقيقة', c.minutes) : L('وصفة')} open=${() => openRecipe(c)} add=${() => eatRecipe(c)} />`
      : html`<${FoodRow} p=${p} open=${() => nav.sheet(FoodDetail, { start: p })} add=${() => intoMeal(null, i => app.log([p], i), { name: title(f.food), kcal: f.food.nutrients.calories * (f.food.servings[0]?.multiplier ?? 1) })} />`}</div>`; };
  const part = (t, list) => list.length > 0 && html`<${Heading} t=${t} /><div class="rows">${list.map(row)}</div>`;
  return html`<header class="top"><button class="ic" onClick=${nav.close} aria-label=${L('رجوع')}><${Icon} n=${back()} s=${20} /></button><span class="grow"></span><${Look} /></header>
    <div class="scroll body stack results"><div class="khero fav"><span><h2>${L('المفضلة')}</h2><p>${all.length ? L('عددها %@، وتسجلها بضغطة', all.length) : L('كل أكل أو وصفة تحط عليها قلب تلقاها هنا')}</p></span>${top ? html`<${Plate} food=${top} s=${150} />` : html`<${Round} n="heart-fill" s=${84} bg="rgba(255,255,255,.2)" fg="#fff" />`}</div>
      ${!all.length ? html`<section class="card howfav">${[['magnifying-glass', L('افتح أي أكل أو وصفة')], ['heart', L('اضغط القلب فوق في الصفحة')], ['plus', L('ترجع هنا وتسجله بضغطة')]].map(([n, t], i) => html`<p class="rise" style=${{ animationDelay: 80 + i * 70 + 'ms' }}><${Round} n=${n} s=${42} bg="color-mix(in srgb,var(--berry) 13%,transparent)" fg="var(--berry)" />${t}</p>`)}</section>
        <${Btn} icon="magnifying-glass" onClick=${() => nav.page(SearchView)}>${L('ابحث عن أكل')}<//><${Btn} cls="soft" icon="globe-hemisphere" onClick=${() => nav.page(AllKitchens)}>${L('تصفّح الوصفات')}<//>`
        : html`${recipes.length > 0 && foods.length > 0 && html`<${Chips} items=${[[null, L('الكل')], ['recipe', L('وصفات')], ['food', L('أكل ومنتجات')]]} pick=${kind} on=${setKind} />`}
          ${kind !== 'food' && part(L('وصفات'), recipes)}${kind !== 'recipe' && part(L('أكل ومنتجات'), foods)}`}</div>`;
}

/** Leads to the favourites from the top of the recipes, so they are never looked for. */
function FavBar() {
  const favs = app.store.all('favorite'), n = favs.length;
  return html`<button class="favbar" onClick=${() => { buzz(); Nav.open(Favourites, {}, 'page'); }}><${Round} n="heart-fill" s=${46} bg="color-mix(in srgb,var(--berry) 14%,transparent)" fg="var(--berry)" /><span class="grow"><b>${L('المفضلة')}</b><small>${n ? L('عددها %@، وتسجلها بضغطة', n) : L('كل أكل أو وصفة تحط عليها قلب تلقاها هنا')}</small></span>${n > 0 && html`<span class="pile">${favs.slice(-3).reverse().map(f => html`<${Plate} key=${f.id} food=${f.food} s=${38} />`)}</span>`}<${Icon} n=${forward()} s=${18} /></button>`;
}
/** The world's kitchens, by region, with the user's own shelves first. */
export function KitchenWall() {
  const groups = PlanRules.kitchens, [at, setAt] = useState(Prefs.get('wall', 0)), counts = app.kitchenCounts, chat = mineOf('chat').length, own = mineOf('own').length, others = app.shared.length, group = groups[at] ?? groups[0];
  const names = group.parts.flatMap(p => p.kitchens).filter(k => counts[k]), face = Object.fromEntries(places().map(p => [p.name, p.food]));
  const open = name => { buzz(); Nav.open(KitchenRecipes, { name }, 'page'); };
  return html`<section class="wall"><${Heading} t=${L('اختر مطبخك')} link=${[L('الكل'), () => Nav.open(AllKitchens, {}, 'page')]} />
    <${Chips} items=${groups.map((g, i) => [i, tr(g.name)])} pick=${at} on=${i => { setAt(i); Prefs.set('wall', i); }} />
    <div class="walls" key=${at}>${names.map((k, i) => html`<${Tile} key=${k} name=${k} food=${face[k]} count=${counts[k]} i=${i} on=${() => open(k)} />`)}</div>
    <div class="mineshelf"><button class="ai" onClick=${() => (chat ? open('chat') : asking())}><${Round} n="sparkle" s=${46} bg="rgba(255,255,255,.18)" fg="#fff" /><span class="grow"><b>${MINE.chat()}</b><small>${chat ? L('%@ وصفة', chat) : L('اطلب وصفة ما لقيتها')}</small></span></button>
      <button onClick=${() => open('own')}><${Round} n="chef-hat" s=${46} /><span class="grow"><b>${MINE.own()}</b><small>${own ? L('%@ وصفة', own) : L('أضف وصفتك')}</small></span></button>
      ${others > 0 && html`<button class="wide" onClick=${() => open('shared')}><${Round} n="users" s=${46} /><span class="grow"><b>${MINE.shared()}</b><small>${L('%@ وصفة كتبها المدرب لغيرك، وتتجدد كل يوم', others)}</small></span><${Icon} n=${forward()} s=${18} /></button>`}</div></section>`;
}
const Tile = ({ name, food, count, i = 0, on }) => html`<button class=${cx('ktile rise', 't' + TINTS[i % 6])} style=${{ animationDelay: Math.min(i, 9) * 35 + 'ms' }} onClick=${on}><span class="kname"><b>${tr(name)}</b><small>${L('%@ وصفة', count)}</small></span><${Plate} food=${food} s=${104} /></button>`;
export function AllKitchens({ nav }) {
  const counts = app.kitchenCounts, face = Object.fromEntries(places().map(p => [p.name, p.food]));
  return html`<header class="top"><button class="ic" onClick=${nav.close} aria-label=${L('رجوع')}><${Icon} n=${back()} s=${20} /></button><h2>${L('مطابخ العالم')}</h2><${Look} /></header>
    <div class="scroll body stack">${PlanRules.kitchens.map(g => html`<${Heading} t=${tr(g.name)} />${g.parts.map(p => { const l = p.kitchens.filter(k => counts[k]); return l.length > 0 && html`<h4 class="mute partname">${tr(p.name)}</h4><div class="walls">${l.map((k, i) => html`<${Tile} key=${k} name=${k} food=${face[k]} count=${counts[k]} i=${i} on=${() => nav.page(KitchenRecipes, { name: k })} />`)}</div>`; })}`)}</div>`;
}
/** One kitchen's recipes, or a shelf of the user's own. */
export function KitchenRecipes({ nav, name }) {
  const [tag, setTag] = useState(null), [text, setText] = useState(''), q = fold(text), mine = MINE[name], all = mine ? mineOf(name) : [...app.myRecipes, ...app.catalog, ...app.shared].filter(c => c.kitchens.includes(name));
  const tags = TAGS.filter(t => all.some(c => c.tags.includes(t))), list = order(all.filter(c => (!tag || c.tags.includes(tag)) && (!q || holds(q)(c))), q), food = mine ? all[0]?.food : places().find(k => k.name === name)?.food;
  return html`<header class="top"><button class="ic" onClick=${nav.close} aria-label=${L('رجوع')}><${Icon} n=${back()} s=${20} /></button><span class="grow"></span><${Look} /></header>
    <div class="scroll body stack results"><div class=${cx('khero', name === 'chat' ? 'ai' : tint({ id: name }))}><span><h2>${mine ? mine() : tr(name)}</h2><p>${name === 'chat' ? L('كتبها المدرب وراجعتها أنت، ومحفوظة في جوالك') : name === 'own' ? L('اللي كتبتها أو استوردتها') : name === 'shared' ? L('كتبها المدرب لناس غيرك وراجعوها، وأضافوها') : L('%@ وصفة بمقاديرها وأوقاتها', all.length)}</p></span>${food ? html`<${Plate} food=${food} s=${150} />` : html`<${Round} n=${name === 'chat' ? 'sparkle' : name === 'shared' ? 'users' : 'chef-hat'} s=${84} />`}</div>
      ${all.length > 8 && html`<label class="search"><${Icon} n="magnifying-glass" s=${20} /><input dir="auto" autocomplete="off" placeholder=${L('ابحث باسم الوصفة أو مكوّن')} value=${text} onInput=${e => setText(e.target.value)} /></label>`}
      ${tags.length > 1 && html`<${Chips} items=${[[null, L('كل الأنواع')], ...tags.map(t => [t, tr(t)])]} pick=${tag} on=${setTag} />`}
      ${list.length ? html`<${Grid} list=${list} reset=${tag + q} />` : all.length || !mine ? html`<${NONE} />` : null}
      ${name === 'own' && html`<div class="row pair"><${Btn} icon="plus" onClick=${() => nav.page(RecipeEditor)}>${L('وصفة جديدة')}<//><${Btn} cls="soft" icon="link" onClick=${() => nav.page(RecipeImport)}>${L('من رابط')}<//></div>`}
      ${name !== 'own' && html`<${AskCard} text=${text} />`}</div>`;
}

const FavButton = ({ food }) => { const fav = app.isFavourite(food.id); return html`<button class=${cx('ic glass', fav && 'fav')} aria-pressed=${fav} aria-label=${fav ? L('إزالة من المفضلة') : L('إضافة للمفضلة')} onClick=${() => { buzz(14); app.favourite(food); }}><${Icon} n=${fav ? 'heart-fill' : 'heart'} s=${21} /></button>`; };
/** The buttons over the picture get a plain ground once the text scrolls under them. */
const solid = e => e.currentTarget.previousElementSibling.classList.toggle('solid', e.currentTarget.scrollTop > 290);
const People = ({ v, on }) => html`<span class="stepper"><button aria-label=${L('أقل')} disabled=${v <= 1} onClick=${() => { buzz(); on(v - 1); }}>−</button><b><${Num} v=${v} f=${x => Fmt.num(x, 0)} /></b><button aria-label=${L('أكثر')} disabled=${v >= 30} onClick=${() => { buzz(); on(v + 1); }}>+</button></span>`;
/** The whole pot as a pie, one slice for each person it was cooked for. */
const Pot = ({ food, pot, ate, s = 124 }) => { const r = s / 2 - 5, c = 2 * Math.PI * r, gap = pot > 1 ? Math.min(9, c / pot / 3) : 0, one = c / pot; return html`<span class="pot" style=${{ width: s + 'px', height: s + 'px' }} aria-hidden="true"><svg viewBox=${`0 0 ${s} ${s}`}>${Array.from({ length: pot }, (_, i) => { const f = Math.min(1, Math.max(0, ate - i)), len = Math.max(0, one - gap), at = -(i * one + gap / 2); return html`<circle class="track" cx=${s / 2} cy=${s / 2} r=${r} stroke-dasharray=${`${len} ${c}`} stroke-dashoffset=${at} /><circle class="arc" cx=${s / 2} cy=${s / 2} r=${r} style=${{ strokeDasharray: `${len * f} ${c}`, strokeDashoffset: at, opacity: f ? 1 : 0 }} />`; })}</svg><${Plate} food=${food} s=${s - 24} /></span>`; };
/** How much was cooked and how much of it was eaten. Someone may cook for two and eat it all: that is one meal of two shares. */
export function Eaten({ item, pot, ate, on }) {
  const quick = [[1, L('نصيب شخص')], [pot / 2, L('نصفها')], [pot, L('كلها')]].filter(([v], i, a) => v >= 0.25 && a.findLastIndex(x => x[0] === v) === i);
  const said = ate === pot ? L('كلها') : ate === pot / 2 ? L('نصفها') : L('%@ من %@', Fmt.num(ate, 2), pot);
  return html`<section class="card eaten"><div class="row people"><span class="grow"><b>${L('كم طبخت؟')}</b><small class="mute">${pot === 1 ? L('تكفي شخص واحد') : pot === 2 ? L('تكفي شخصين') : L('تكفي %@ أشخاص', pot)}</small></span><${People} v=${pot} on=${v => on(v, ate === pot && pot > 1 ? v : Math.min(ate, v))} /></div>
    <div class="row potrow"><${Pot} food=${item.food} pot=${pot} ate=${ate} /><span class="grow"><b>${L('كم أكلت منها؟')}</b><strong class="brand">${said}</strong><small class="mute">${L('تنحسب وجبة وحدة: %@ %@', app.energy(item.per.calories * ate), app.energyUnit)}</small></span></div>
    ${quick.length > 1 && html`<div class="row quick">${quick.map(([v, t]) => html`<button class=${cx('chip', v === ate && 'on')} aria-pressed=${v === ate} onClick=${() => { buzz(); on(pot, v); }}>${t}</button>`)}</div>`}
    <${Ruler} key=${pot} v=${ate} on=${v => on(pot, v)} min=${0.25} max=${pot} step=${0.25} major=${4} gap=${15} h=${62} label=${L('عدد الحصص')} /><${MacroLine} n=${scale(item.per, ate)} /></section>`;
}
export function EatSheet({ nav, item }) {
  const [[pot, ate], set] = useState([1, 1]);
  return html`<div class="mealsheet eatsheet"><header><h2>${tr(item.recipe.name)}</h2></header><${Eaten} item=${item} pot=${pot} ate=${ate} on=${(p, a) => set([p, a])} /><${Btn} onClick=${() => logRecipe(item, ate, nav.close)}>${L('إضافة')}<//></div>`;
}
const Badge = ({ i, t }) => html`<span class="badge2"><${Icon} n=${i} s=${14} />${t}</span>`;

/** The first page of a recipe: what it is, in brief, and what it gives you. */
export function RecipeDetail({ nav, item }) {
  const keep = () => { if (app.change(L('انضافت لوصفاتك'), j => j.store.save('recipe', item.recipe))) nav.close(); };
  const [[pot, n], setN] = useState([1, 1]), r = item.recipe, fact = (i, a, b) => html`<div><${Icon} n=${i} s=${20} /><b>${a}</b><small>${b}</small></div>`;
  return html`<div class="dish recipe"><div class="dishbar"><button class="ic glass" aria-label=${L('رجوع')} onClick=${nav.close}><${Icon} n=${back()} s=${20} /></button><span class="grow"></span><${Look} />${item.mine && html`<button class="ic glass" aria-label=${L('خيارات %@', r.name)} onClick=${e => menu(e, [item.chat ? [L('اطلب تعديل'), () => tweakRecipe(item)] : [L('تعديل'), () => { nav.close(); Nav.open(RecipeEditor, { recipe: r }); }], [L('حذف'), async () => { if (await ask({ title: L('تحذف %@؟', r.name), ok: L('حذف'), bad: true }) && app.change(L('انحذفت الوصفة'), j => j.store.delete('recipe', r.id))) nav.close(); }]])}><${Icon} n="dots-three" s=${22} /></button>`}${item.shared && html`<button class="ic glass" aria-label=${L('خيارات %@', r.name)} onClick=${e => menu(e, [[L('أضفها لوصفاتي'), keep], [L('اطلب تعديل'), () => { keep(); tweakRecipe({ ...item, id: r.id }); }], [L('بلّغ عنها'), async () => { if (await ask({ title: L('فيها شي غلط؟'), text: L('نخفيها عنك الحين، وإذا بلّغ عنها أكثر من شخص تنحذف من عند الكل'), ok: L('بلّغ'), bad: true })) { Shared.report(r.id); app.show(L('شكرًا، أخفيناها عنك')); nav.close(); } }]])}><${Icon} n="dots-three" s=${22} /></button>`}<${FavButton} food=${item.food} /></div>
    <div class="scroll" onScroll=${solid}><div class="teal"><${Rise}><${Plate} food=${item.food} s=${262} /><//></div><div class="dishbody stack">
      <div class="intro">${(item.kitchen || item.chat || item.shared) && html`<span class="brand s">${[item.kitchen && tr(item.kitchen), item.chat && L('من المدرب'), item.shared && L('من الناس')].filter(Boolean).join(L('، '))}</span>`}<h2>${tr(r.name)}</h2>${item.about && html`<p class="mute">${tr(item.about)}</p>`}</div>
      ${item.tags.length > 0 && html`<div class="badges">${item.tags.map(t => html`<${Badge} i=${t === VEGETARIAN ? 'leaf' : 'check'} t=${tr(t)} />`)}</div>`}
      ${r.steps.length > 0 && html`<button class="fullbtn" onClick=${() => nav.page(RecipeFull, { item, start: pot })}><span class="fan">${r.ingredients.slice(0, 3).map(p => html`<${Plate} food=${p.food} s=${44} />`)}</span><span class="grow"><b>${L('الوصفة بالتفصيل')}</b><small>${L('المقادير و%@ خطوات', r.steps.length)}</small></span><${Icon} n=${forward()} s=${18} /></button>`}
      ${item.minutes > 0 && html`<div class="rfacts">${fact('clock', item.minutes, L('دقيقة'))}${fact('list-numbers', r.steps.length, L('خطوات'))}${fact('shopping-cart', r.ingredients.length, L('مكونات'))}${fact('flame', app.energy(item.per.calories), app.energyUnit)}</div>`}
      <${Eaten} item=${item} pot=${pot} ate=${n} on=${(p, a) => setN([p, a])} /></div></div>
    <div class="actions"><${Btn} onClick=${() => logRecipe({ ...item, today: false }, n, nav.close)}>${L('إضافة')}<//></div></div>`;
}

export const gramsOf = p => p.quantity * (p.food.servings[p.servingIndex]?.multiplier ?? 1) * 100;
export const weightOf = g => (g >= 1000 ? `${Fmt.num(g / 1000, 2)} ${L('كغ')}` : `${Fmt.num(g < 10 ? Math.round(g * 2) / 2 : Math.round(g))} ${L('غ')}`);
const homeOf = (p, g) => { const h = Cooking.home(p, g); return h && `≈ ${Fmt.num(h[0], 1)} ${tr(h[1])}`; };

/** The whole recipe: ingredients for as many people as you cook for, then the steps, each with what goes into it. */
export function RecipeFull({ nav, item, start = 1 }) {
  const r = item.recipe, [people, setP] = useState(start), [got, setGot] = useState(new Set()), [cooked, setC] = useState(new Set()), k = people / r.servings;
  const flip = (set, put, i) => { buzz(); const c = new Set(set); if (!c.delete(i)) c.add(i); put(c); }, orbit = r.ingredients.slice(0, 7), base = Math.round(r.servings);
  return html`<div class="dish recipe full2"><div class="dishbar"><button class="ic glass" aria-label=${L('رجوع')} onClick=${nav.close}><${Icon} n=${back()} s=${20} /></button><span class="grow"></span><${Look} /><${FavButton} food=${item.food} /></div>
    <div class="scroll" onScroll=${solid}><div class=${cx('orbit', tint(item))} aria-hidden="true"><div class="spinner" style=${{ '--n': orbit.length }}>${orbit.map((p, i) => html`<span style=${{ '--i': i }}><${Plate} food=${p.food} s=${64} /></span>`)}</div><${Plate} food=${item.food} s=${184} cls="mid" /></div>
      <div class="dishbody stack"><div class="intro center"><h2>${tr(r.name)}</h2><p class="mute s">${[item.minutes > 0 && L('%@ دقيقة', item.minutes), L('%@ خطوات', r.steps.length), item.kitchen && tr(item.kitchen)].filter(Boolean).join(L('، '))}</p></div>
      <section class="card row people"><${Round} n="users" /><span class="grow"><b>${L('تطبخ لكم شخص؟')}</b><small class="mute">${L('المقادير تتغير معك')}</small></span><${People} v=${people} on=${setP} /></section>
      <${Heading} t=${L('المقادير')} link=${got.size ? [L('%@ من %@ جاهزة', got.size, r.ingredients.length), () => setGot(new Set())] : null} />
      <div class="igrid">${r.ingredients.map((p, i) => { const g = gramsOf(p) * k, on = got.has(i), home = homeOf(p, g), raw = Cooking.raw(p.food.name, g); return html`<button key=${p.food.id} class=${cx('itile rise', on && 'on')} style=${{ animationDelay: i * 30 + 'ms' }} aria-pressed=${on} onClick=${() => flip(got, setGot, i)}><${Plate} food=${p.food} s=${58} /><b class="two">${Cooking.name(p.food)}</b><strong>${weightOf(g)}</strong>${raw ? html`<small>${L('مطبوخ، %@ قبل الطبخ', weightOf(raw))}</small>` : home && html`<small>${home}</small>`}<i><${Icon} n="check" s=${14} /></i></button>`; })}</div>
      <p class="mute s hint">${sentences(L('الملح والبهارات حسب ذوقك'), people < base && L('الأوقات محسوبة لطبخة تكفي %@، والكمية الأقل ممكن تستوي أسرع', base))}</p>
      ${people !== base && base > 1 && html`<button class="pill orig" onClick=${() => { buzz(); setP(base); }}>${L('الكمية الأصلية: %@ أشخاص', base)}</button>`}
      <${Heading} t=${L('الخطوات')} />
      <ol class="path">${r.steps.map((s, i) => { const on = cooked.has(i), min = Cooking.minutes(s), use = Cooking.used(s, r.ingredients); return html`<li class=${cx(on && 'on')} key=${i}><button class="num" aria-pressed=${on} aria-label=${L('الخطوة %@', i + 1)} onClick=${() => flip(cooked, setC, i)}>${on ? html`<${Icon} n="check" s=${18} />` : i + 1}</button>
        <div class="stepcard"><p>${Cooking.step(s, k)}</p>${(use.length > 0 || min) && html`<div class="uses">${use.slice(0, 5).map(p => html`<span title=${Cooking.name(p.food)}><${Plate} food=${p.food} s=${38} /></span>`)}${min && html`<button class="timerpill" onClick=${() => nav.page(CookMode, { item, people, start: i, run: true })}><${Icon} n="timer" s=${16} />${L('%@ دقيقة', min)}</button>`}</div>`}</div></li>`; })}</ol></div></div>
    <div class="actions"><${Btn} icon="cooking-pot" onClick=${() => nav.page(CookMode, { item, people })}>${L('ابدأ الطبخ')}<//></div></div>`;
}

const mmss = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
let sound;
const chime = () => { buzz([200, 100, 200, 100, 400]); try { sound ??= new AudioContext(); [0, 0.25, 0.5].forEach((t, i) => { const o = sound.createOscillator(), g = sound.createGain(), at = sound.currentTime + t; o.frequency.value = [660, 880, 1100][i]; g.gain.setValueAtTime(0.0001, at); g.gain.exponentialRampToValueAtTime(0.3, at + 0.02); g.gain.exponentialRampToValueAtTime(0.0001, at + 0.5); o.connect(g).connect(sound.destination); o.start(at); o.stop(at + 0.55); }); } catch { /* no sound here */ } };

/** One step at a time in large type, with its timer. Timers keep running while you look at other steps. */
export function CookMode({ nav, item, people = 1, start = 0, run }) {
  const steps = item.recipe.steps, k = people / item.recipe.servings, [ate, setAte] = useState(Math.min(1, people)), [pot, setPot] = useState(people), [i, setI] = useState(start), [timers, setT] = useState(() => (run ? { [start]: { end: Date.now() + Cooking.minutes(steps[start]) * 6e4 } } : {})), [, tick] = useState(0), rang = useRef(new Set()), from = useRef(null);
  const end = i >= steps.length, min = end ? null : Cooking.minutes(steps[i]), use = end ? [] : Cooking.used(steps[i], item.recipe.ingredients);
  const leftOf = n => { const t = timers[n]; return t ? Math.max(0, t.left ?? (t.end - Date.now()) / 1000) : (Cooking.minutes(steps[n]) ?? 0) * 60; };
  useEffect(() => {
    if (run) try { sound ??= new AudioContext(); } catch { /* no sound here */ }
    let lock, gone; navigator.wakeLock?.request('screen').then(l => { lock = l; if (gone) l.release(); }).catch(() => {});
    return () => { gone = true; lock?.release().catch(() => {}); };
  }, []);
  useEffect(() => {
    if (!Object.values(timers).some(t => t.end)) return;
    const id = setInterval(() => { for (const n in timers) if (timers[n].end && timers[n].end <= Date.now() && !rang.current.has(n)) { rang.current.add(n); chime(); app.show(L('انتهى وقت الخطوة %@', +n + 1)); } tick(x => x + 1); }, 250);
    return () => clearInterval(id);
  }, [timers]);
  const go = d => { buzz(); setI(Math.min(steps.length, Math.max(0, i + d))); };
  const toggle = () => { buzz(14); try { sound ??= new AudioContext(); } catch { /* no sound here */ } const l = leftOf(i), t = timers[i]; rang.current.delete(String(i)); setT({ ...timers, [i]: t?.end && l > 0 ? { left: l } : { end: Date.now() + (l > 0 ? l : min * 60) * 1000 } }); };
  const running = !end && timers[i]?.end && leftOf(i) > 0, others = Object.keys(timers).filter(n => +n !== i && timers[n].end && leftOf(n) > 0);
  const swipe = e => { if (from.current == null) return; const d = e.clientX - from.current; from.current = null; if (Math.abs(d) > 60) go((d < 0 ? 1 : -1) * (document.dir === 'rtl' ? -1 : 1)); };
  return html`<div class="cookmode" onPointerDown=${e => { from.current = e.target.closest('button,.ruler') ? null : e.clientX; }} onPointerUp=${swipe}><header><button class="ic" aria-label=${L('إغلاق')} onClick=${nav.close}><${Icon} n="x" s=${20} /></button><div class="track3" role="img" aria-label=${L('الخطوة %@ من %@', Math.min(i + 1, steps.length), steps.length)}>${steps.map((_, n) => html`<i class=${cx(n < i && 'on', n === i && 'now')}></i>`)}</div><${Look} /></header>
    ${others.length > 0 && html`<div class="others">${others.map(n => html`<button onClick=${() => setI(+n)}><${Icon} n="timer" s=${15} />${L('الخطوة %@', +n + 1)} <b dir="ltr">${mmss(leftOf(n))}</b></button>`)}</div>`}
    <div class="cookbody" key=${i}>${end
      ? html`<div class="bravo"><h2>${L('بالعافية!')}</h2><p>${L('%@ جاهز للأكل', tr(item.recipe.name))}</p><${Eaten} item=${item} pot=${pot} ate=${ate} on=${(p, a) => { setPot(p); setAte(a); }} /></div>`
      : html`<span class="which">${L('الخطوة %@ من %@', i + 1, steps.length)}</span>
        ${use.length > 0 ? html`<div class="usebig">${use.slice(0, 4).map((p, n) => html`<span class="rise" style=${{ animationDelay: n * 60 + 'ms' }}><${Plate} food=${p.food} s=${use.length > 2 ? 78 : 104} /><small>${Cooking.name(p.food)}</small></span>`)}</div>` : html`<${Plate} food=${item.food} s=${150} />`}
        <h2>${Cooking.step(steps[i], k)}</h2>
        ${min && html`<button class=${cx('clock3', running && 'run', leftOf(i) === 0 && 'over')} onClick=${toggle} aria-label=${running ? L('إيقاف المؤقت') : L('تشغيل المؤقت')}><${Ring} f=${1 - leftOf(i) / (min * 60)} s=${136} w=${8} color="#FFC45C" track="rgba(255,255,255,.16)"><span><b dir="ltr">${mmss(Math.ceil(leftOf(i)))}</b><${Icon} n=${running ? 'pause' : leftOf(i) === 0 ? 'arrows-clockwise' : 'play'} s=${20} /></span><//></button>`}`}</div>
    <footer>${end ? html`<button class="veil" onClick=${nav.close}>${L('رجوع للوصفة')}</button><button class="white" onClick=${() => logRecipe(item, ate, nav.close)}>${L('سجّل اللي أكلته')}</button>`
      : html`<button class="veil" disabled=${i === 0} onClick=${() => go(-1)}>${L('السابق')}</button><button class="white" onClick=${() => go(1)}>${i === steps.length - 1 ? L('خلصت') : L('التالي')}</button>`}</footer></div>`;
}

/** All dishes of one kitchen, or the list of kitchens. */
export function KitchenView({ nav, name = null, meal, pick }) {
  const [at, setAt] = useState(name), [text, setText] = useState(''), place = app.foods.kitchens.find(k => k.name === at), q = fold(text);
  const list = place ? place.dishes().filter(f => !q || fold(f.name).includes(q) || fold(f.nameEn).includes(q)) : [];
  const quick = f => { if (pick) { nav.close(); pick(portion(f)); } else intoMeal(meal, i => app.log([portion(f)], i), { name: title(f), kcal: f.nutrients.calories * f.servings[0].multiplier }); };
  return html`<header class="top"><button class="ic" onClick=${() => (at && !name ? (setAt(null), setText('')) : nav.close())} aria-label=${L('رجوع')}><${Icon} n=${back()} s=${20} /></button><h2>${at ? tr(at) : L('مطابخ العالم')}</h2><${Look} /></header>
    <div class="scroll body stack results">${place ? html`<label class="search"><${Icon} n="magnifying-glass" s=${20} /><input dir="auto" autocomplete="off" placeholder=${L('ابحث في %@ طبق', place.count)} value=${text} onInput=${e => setText(e.target.value)} /></label>
        ${list.length ? html`<${Rows} items=${list} row=${f => html`<${FoodRow} p=${portion(f)} detail=${amountText(portion(f))} open=${() => nav.sheet(FoodDetail, { start: portion(f), meal, pick: pick && (x => { nav.close(); pick(x); }) })} add=${() => quick(f)} />`} />` : html`<${Empty} card icon="fork-knife" t=${L('ما لقينا الطبق')} text=${L('جرّب اسمًا ثانيًا')} />`}`
      : html`<div class="kgrid">${places().map((k, i) => html`<button key=${k.name} class="rise" style=${{ animationDelay: Math.min(i, 12) * 25 + 'ms' }} onClick=${() => setAt(k.name)}><${Plate} food=${k.food} s=${72} /><b>${tr(k.name)}</b><small>${L('%@ طبق', k.count)}</small></button>`)}</div>`}</div>`;
}
/** A kitchen is shown by the dish that says it best. */
const FACE = { سعودي: 'كبسة لحم', يمني: 'سلتة', إماراتي: 'بلاليط', 'كويتي وبحريني وقطري': 'مجبوس روبيان', عماني: 'شواء عماني', عراقي: 'دولمة عراقية', سوري: 'كباب حلبي', لبناني: 'تبولة', 'فلسطيني وأردني': 'منسف لحم', مصري: 'كشري', مغربي: 'كسكس بسبع خضار', 'جزائري وتونسي وليبي': 'عجة مرقاز', تركي: 'سيميت', هندي: 'دال تادكا', صيني: 'لو مين خضار', ياباني: 'سوشي رول', كوري: 'بيبيمباب', إيطالي: 'بيتزا نابوليتانا', فرنسي: 'كرواسون سادة', أمريكي: 'برجر سماش دبل', مكسيكي: 'تاكو لحم', يوناني: 'سلطة يونانية', 'صحي ونباتي': 'بوكي بول سلمون', 'مشروبات وحلويات مقاهي': 'لاتيه', 'إسباني وبرتغالي': 'باييلا مأكولات بحرية', 'بريطاني وإيرلندي': 'فطور إنجليزي حلال', 'ألماني ونمساوي وسويسري': 'بريتزل ألماني', تايلندي: 'توم يوم روبيان', إيراني: 'جوجه كباب', 'شرق أوروبي': 'بورش' };
let cache;
export const places = () => (cache ??= app.foods.kitchens.map(k => ({ name: k.name, count: k.count, food: (FACE[k.name] && app.foods.named(FACE[k.name])) ?? k.dishes()[0] })));
