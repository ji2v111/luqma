import { RecipeDetail } from './recipes.js';
import { CHAT, userRecipe } from './ask.js';
import { html, Look, useState, useEffect, useRef, Icon, Plate, Round, Bar, Ring, Heading, Rows, Btn, Empty, Notice, Swipe, FoodRow, Form, Section, Line, Act, Go, Field, NumberField, Select, Ruler, When, Chips, Page, Spin, Rise, Num, menu, ask, tell, cx, buzz, fit, hm, colorOf, forward, still, useShown } from './ui.js';
import { L, tr, Lang, Fmt, Day, NUTRIENTS, SOURCE, fold, newID, title, servingLabel, gramIndex, portion, amount, total, macros4, makeFood, recipePerServing, recipeFood, fromRef, toRef } from './core.js';
import { foodKind, offSearch, normalizeBarcode, parseLine, resolveItem, parseRecipePage } from './logic.js';
import { app, Nav, Cloud, refresh } from './state.js';
import { BarcodeView, VoiceView, PhotoView } from './capture.js';
import { Kitchens, KitchenView, places } from './recipes.js';
import { QuickAdd, short, unitOf } from './today.js';

export const MealChips = ({ v, on }) => html`<${Chips} items=${app.settings.mealNames.map((_, i) => [i, app.mealName(i)])} pick=${v} on=${on} />`;
const MEAL_ART = ['shakshuka', 'kabsa', 'soup', 'dates', 'sandwich', 'fruit'];
/** Comes up once a food is confirmed and asks which meal it goes to. */
function MealSheet({ nav, add, name, kcal, near, later }) {
  const s = app.summary(), names = app.settings.mealNames, [got, setGot] = useState(null);
  const choose = i => { if (got != null) return; setGot(i); buzz(14); setTimeout(() => { nav.close(); add(i); }, still() ? 0 : 240); };
  return html`<div class="mealsheet"><header><h2>${L('وين تضيفها؟')}</h2><p class="mute">${[name, kcal > 0 && `${app.energy(kcal)} ${app.energyUnit}`].filter(Boolean).join(L('، '))}</p></header>
    <div class="mealgrid">${names.map((_, i) => { const k = s.mealTotal(i).calories; return html`<button class=${cx('mealtile rise', i === near && 'near', got === i && 'got')} style=${{ animationDelay: 60 + i * 45 + 'ms' }} onClick=${() => choose(i)} aria-label=${app.mealName(i)}>
      <${Plate} kind=${MEAL_ART[i]} s=${66} /><b>${app.mealName(i)}</b><span class="mute s">${k > 0 ? `${app.energy(k)} ${app.energyUnit}` : L('فاضية')}</span><i><${Icon} n="check" s=${15} /></i></button>`; })}</div>
    ${later && html`<${Btn} cls="soft" onClick=${nav.close}>${L('مو الآن')}<//>`}</div>`;
}
/** `meal` is a number when the user started from that meal; otherwise they are asked. `add` logs to the meal it is given. */
export const intoMeal = (meal, add, about = {}) => (meal == null ? Nav.open(MealSheet, { add, near: app.mealNow, ...about }, 'small') : add(meal));
const mealsMenu = (e, on) => menu(e, app.settings.mealNames.map((_, i) => [app.mealName(i), () => on(i)]));
const Link = ({ t, icon, on }) => html`<button class="linkrow" onClick=${on}><${Round} n=${icon} s=${40} /><b class="grow">${t}</b><span class="mute"><${Icon} n=${forward()} s=${15} /></span></button>`;

/** Takes a favourite off the list, and offers to bring it back. */
export const HeartOff = ({ f }) => html`<button class="heartoff" aria-label=${L('شيل %@ من المفضلة', title(f.food))} onClick=${() => { buzz(14); app.remove('favorite', [f], L('انشال من المفضلة')); }}><${Icon} n="heart-fill" s=${20} /></button>`;

/** Finds foods and logs them. With `pick`, a tapped food is returned instead (for meals and recipes). */
export function SearchView({ nav, meal: m = null, pick }) {
  const [meal, setMeal] = useState(m), [scope, setScope] = useState('all'), [text, setText] = useState(''), [results, setR] = useState([]), [online, setO] = useState([]), [busy, setB] = useState(false), [err, setE] = useState(null), [often, setOften] = useState(false), [added, setA] = useState(0), field = useRef(), asked = useRef('');
  useEffect(() => { app.foods.warm(); }, []);
  asked.current = text;
  useEffect(() => {
    setO([]); setE(null);
    if (!text.trim()) { setR([]); return; }
    let on = true;
    setR(app.foods.quick(text).map(h => h.food));       // the basics at once
    const t = setTimeout(async () => { const r = await app.foods.search(text); if (on) setR(r); }, 90);
    return () => { on = false; clearTimeout(t); };
  }, [text]);

  const store = app.store, favs = store.all('favorite').reverse(), hits = (...s) => !text || s.some(x => fold(x).includes(fold(text)));
  const quick = (list, name) => { if (pick) { nav.close(); pick(list[0]); } else intoMeal(meal, i => { if (app.log(list, i)) setA(n => n + 1); }, { name: name ?? title(list[0].food), kcal: total(list.map(amount)).calories }); };
  const detail = p => { field.current?.blur(); nav.sheet(FoodDetail, { start: p, meal, pick: pick && (x => { nav.close(); pick(x); }), logged: () => setA(n => n + 1) }); };
  const row = p => html`<${FoodRow} p=${p} open=${() => detail(p)} add=${() => quick([p])} />`;
  const create = (props = {}) => nav.page(CreateFood, { name: text, saved: detail, ...props });
  const netSearch = async () => {
    if (!text.trim()) return;
    if (!Cloud.online) return setE(L('البحث في الإنترنت يحتاج نت. باقي الأصناف محفوظة في جوالك'));
    const q = text; setB(true); setE(null);
    try {
      const r = await offSearch(q);
      if (asked.current === q) { const have = new Set(results.map(f => f.id)), more = r.filter(f => !have.has(f.id)); setO(more); if (!more.length) setE(L('ما لقينا نتائج إضافية')); }
    } catch { if (asked.current === q) setE(L('تعذر البحث. تأكد من الإنترنت وحاول مرة ثانية')); }
    setB(false);
  };
  const tool = (view, props, icon, name, bg, fg) => html`<button class="tool" style=${{ background: bg, color: fg }} onClick=${() => nav.page(view, { meal, ...props })}><${Icon} n=${icon} s=${25} /><span>${name}</span></button>`;

  const shelfRow = (icon, t, sub, to, fg) => html`<button class="linkrow" onClick=${() => setScope(to)}><${Round} n=${icon} s=${40} fg=${fg} bg=${fg && `color-mix(in srgb,${fg} 14%,transparent)`} /><span class="grow"><b>${t}</b><small class="mute">${sub}</small></span><span class="mute"><${Icon} n=${forward()} s=${15} /></span></button>`;
  const savedLink = () => html`<div class="rows">${shelfRow('heart-fill', L('المفضلة'), favs.length ? L('عددها %@، وتسجلها بضغطة', favs.length) : L('كل أكل تحط عليه قلب تلقاه هنا'), 'favs', 'var(--berry)')}${shelfRow('book-open', L('محفوظاتي'), L('وجبات ووصفات وأصناف سويتها أنت'), pick ? 'recipes' : 'meals')}</div>`;
  const browse = () => html`<${Heading} t=${L('مطابخ العالم')} link=${[L('الكل'), () => nav.page(KitchenView, { meal, pick })]} /><${Kitchens} items=${places().slice(0, 14)} on=${name => nav.page(KitchenView, { name, meal, pick })} all=${() => nav.page(KitchenView, { meal, pick })} />`;
  const recent = shown => {
    const have = new Set(shown.map(p => p.food.id)), fav = favs.filter(f => !have.has(f.food.id)), h = app.journal.history({ byFrequency: often }).filter(p => !have.has(p.food.id));
    return html`${pick && savedLink()}${fav.length > 0 && html`<${Heading} t=${L('المفضلة')} link=${[L('الكل'), () => setScope('favs')]} /><${Rows} items=${fav.slice(0, 5)} row=${f => row(portion(f.food))} />`}
      ${h.length > 0 && html`<${Heading} t=${often ? L('الأكثر تسجيلًا') : L('آخر ما سجلت')} link=${[often ? L('الأحدث') : L('الأكثر'), () => setOften(!often)]} /><${Rows} items=${h.slice(0, 10)} id=${p => p.food.id} row=${row} />`}`;
  };
  const all = () => {
    if (!text) {
      if (pick) return html`${browse()}${recent([])}`;
      const at = meal ?? app.mealNow, ideas = app.journal.ideas(at, n => app.foods.named(n));
      return html`<${Heading} t=${L('يناسب %@', app.mealName(at))} /><${Rise}><${Rows} items=${ideas} id=${p => p.food.id} row=${row} /><//>
        <div class="tools three">${tool(BarcodeView, {}, 'barcode', L('باركود منتج'), '#FFB3A0', '#5D1A10')}${tool(PhotoView, { kind: 'meal' }, 'camera', L('صوّر أكلك'), '#FFC45C', '#4A2C00')}${tool(QuickAdd, {}, 'lightning', L('سعرات فقط'), '#BDEBD3', '#0A4131')}</div>
        ${recent(ideas)}${savedLink()}${browse()}`;
    }
    const mine = store.all('food').map(f => f.food).filter(f => hits(f.name)), used = new Map(app.journal.history().map(p => [p.food.id, p])), list = [...mine, ...results];
    return html`${list.length > 0 && html`<${Rows} items=${list} row=${f => row(used.get(f.id) ?? portion(f))} />`}
      ${online.length > 0 && html`<${Heading} t="Open Food Facts" /><${Rows} items=${online} row=${f => row(portion(f))} />`}
      <div class="rows">${busy ? html`<div class="row linkrow"><${Spin} s=${30} color /><span class="mute">${L('نبحث في Open Food Facts')}</span></div>` : html`${err && html`<p class="mute s padt">${err}</p>`}<${Link} t=${L('ابحث في الإنترنت عن "%@"', text)} icon="globe" on=${netSearch} />`}
        <${Link} t=${L('أضف صنفًا جديدًا')} icon="plus" on=${() => create()} /></div>`;
  };
  const meals = () => {
    const list = store.all('meal').filter(m => hits(m.name));
    return html`<div class="rows"><${Link} t=${L('إنشاء وجبة')} icon="plus" on=${() => nav.page(MealEditor)} /></div>
      ${list.length > 0 && html`<${Rows} items=${list} row=${m => html`<${Swipe} on=${() => app.change(null, j => j.store.delete('meal', m.id))}><${FoodRow} name=${m.name} food=${m.items[0]?.food ?? null} detail=${m.items.map(p => title(p.food)).join(L('، '))} n=${{ calories: 0, ...total(m.items.map(amount)) }} open=${() => nav.page(MealEditor, { meal: m })} add=${() => quick(m.items, m.name)} /><//>`} />`}`;
  };
  const recipes = () => {
    const list = store.all('recipe').filter(r => hits(r.name));
    return html`<div class="rows"><${Link} t=${L('إنشاء وصفة')} icon="plus" on=${() => nav.page(RecipeEditor)} /><${Link} t=${L('استيراد وصفة من رابط')} icon="link" on=${() => nav.page(RecipeImport)} /></div>
      ${list.length > 0 && html`<${Rows} items=${list} row=${r => { const p = portion(recipeFood(r)); return html`<${Swipe} on=${() => app.change(null, j => j.store.delete('recipe', r.id))}><${FoodRow} p=${p} open=${() => (pick ? detail(p) : r.by === CHAT ? nav.page(RecipeDetail, { item: userRecipe(r) }) : nav.page(RecipeEditor, { recipe: r }))} add=${() => quick([p])} /><//>`; }} />`}`;
  };
  const foods = () => {
    const list = store.all('food').filter(f => hits(f.food.name));
    return html`<div class="rows"><${Link} t=${L('إنشاء صنف')} icon="plus" on=${() => create()} /></div>
      ${list.length > 0 && html`<${Rows} items=${list} row=${f => html`<${Swipe} on=${() => app.change(null, j => j.store.delete('food', f.id))}>${row(portion(f.food))}<//>`} />`}`;
  };
  const liked = () => {
    const list = favs.filter(f => hits(f.food.name, title(f.food)));
    return !list.length ? html`<${Empty} card icon="heart" t=${text ? L('ما لقيناه في المفضلة') : L('المفضلة فاضية')} text=${L('افتح أي أكل أو وصفة واضغط القلب فوق، وتلقاه هنا بضغطة')} />`
      : html`<${Rows} items=${list} row=${f => html`<div class="favrow"><${HeartOff} f=${f} />${row(portion(f.food))}</div>`} />`;
  };
  const saved = scope !== 'all', why = { favs: L('أكلك ووصفاتك اللي حطيت عليها قلب'), meals: L('وجبة كاملة تسجلها بضغطة، مثل فطورك المعتاد'), recipes: L('أكلة تطبخها أنت، ونحسب لك سعرات الحصة منها'), foods: L('منتج أو أكل ما لقيته في البحث وكتبت قيمه بنفسك') };
  return html`<header class="top">${saved ? html`<button class="ic" onClick=${() => { setText(''); setScope('all'); }} aria-label=${L('رجوع')}><${Icon} n=${Lang.en ? 'caret-left' : 'caret-right'} s=${20} /></button>` : html`<button class="ic" onClick=${nav.close} aria-label=${L('إغلاق')}><${Icon} n="x" s=${20} /></button>`}
      ${saved ? html`<h2>${L('محفوظاتي')}</h2>` : pick ? html`<h2>${L('اختر مكونًا')}</h2>` : meal == null ? html`<h2>${L('إضافة أكل')}</h2>` : html`<button class="mealpick" onClick=${e => mealsMenu(e, setMeal)}>${app.mealName(meal)}<${Icon} n="caret-down" s=${16} /></button>`}
      ${added > 0 ? html`<button class="pill pop" onClick=${nav.close}>${L('تم، %@', added)}</button>` : null}<${Look} /></header>
    <div class="searchhead">${!saved && !pick && !text && html`<h1 class="askfood">${meal == null ? L('وش أكلت؟') : L('وش أكلت في %@؟', app.mealName(meal))}</h1>`}<label class="search"><${Icon} n="magnifying-glass" s=${20} /><input ref=${field} type="text" enterkeyhint="search" autocomplete="off" autocorrect="off" spellcheck=${false} dir="auto" placeholder=${saved ? L('ابحث في محفوظاتي') : L('اكتب اسم الأكل، مثل: بيض')} aria-label=${L('ابحث عن أكل')} value=${text} onInput=${e => setText(e.target.value)} onKeyDown=${e => e.key === 'Enter' && netSearch()} />
      ${text ? html`<button aria-label=${L('مسح')} onClick=${() => { setText(''); field.current.focus(); }}><${Icon} n="x" s=${17} /></button>` : !pick && html`<button aria-label=${L('تسجيل صوتي')} onClick=${() => nav.page(VoiceView, { meal })}><${Icon} n="microphone" s=${22} /></button>`}</label>
      ${saved && html`<${Chips} items=${[['favs', L('المفضلة')], !pick && ['meals', L('وجباتي')], ['recipes', L('وصفاتي')], ['foods', L('أغذيتي')]].filter(Boolean)} pick=${scope} on=${setScope} /><p class="mute s">${why[scope]}</p>`}</div>
    <div key=${scope} class="scroll body stack results" onScroll=${() => document.activeElement === field.current && field.current.blur()}>${{ all, favs: liked, meals, recipes, foods }[scope]()}</div>`;
}

/** One food: the plate, its values and how much was eaten. */
export function FoodDetail({ nav, start, meal: m = null, entry, pick, change, drop, logged }) {
  const [p, setP] = useState({ ...start }), [meal, setMeal] = useState(m), [time, setTime] = useState(hm(entry ? fromRef(entry.loggedAt) : new Date())), head = useRef(), on = useShown();
  const f = p.food, n = amount(p), kind = foodKind(f), g = gramIndex(f), gram = p.servingIndex === g, fav = app.isFavourite(f.id), goal = app.journal.goal(app.day).base, mine = !!app.store.get('food', f.id);
  const setQ = q => setP(x => ({ ...x, quantity: q }));
  const setServing = i => setP(x => {   // keep the same weight when the unit changes
    const old = f.servings[x.servingIndex].multiplier * x.quantity, mul = f.servings[i].multiplier;
    return { ...x, servingIndex: i, quantity: i === g ? Math.max(1, Math.round(old / mul)) : Math.max(0.25, Math.round(old / mul * 4) / 4) };
  });
  const save = () => {
    if (pick) { nav.close(); pick(p); return; }
    const at = Day.date(entry?.date ?? app.day), [h, min] = time.split(':'); at.setHours(+h, +min, 0, 0);
    if (entry) { if (app.change(L('انحفظ التعديل'), j => j.store.save('entry', { ...entry, portion: p, meal, loggedAt: toRef(at) }))) nav.close(); } else intoMeal(meal, i => { if (app.log([p], i, at)) { logged?.(); nav.close(); } }, { name: title(f), kcal: n.calories });
  };
  const scroll = e => { const y = e.target.scrollTop; if (!still()) head.current.style.transform = `translateY(${-y * 0.35}px) rotate(${-y / 9}deg)`; };
  const cals = Math.max((n.carbs ?? 0) * 4 + (n.protein ?? 0) * 4 + (n.fat ?? 0) * 9, 0.001);
  return html`<div class=${cx('dish', !kind && 'plain')}><div class="glow"></div>
    <div class=${cx('plateau', on && 'landed')}><div ref=${head}>${kind ? html`<${Plate} kind=${kind} s=${272} />` : html`<${Icon} n="fork-knife" s=${74} />`}</div></div>
    <div class="dishbar"><button class="ic glass" aria-label=${L('إغلاق')} onClick=${nav.close}><${Icon} n="x" s=${20} /></button><span class="grow"></span><${Look} />
      ${mine && !entry && html`<button class="ic glass" aria-label=${L('تعديل')} onClick=${() => nav.page(CreateFood, { editing: f, saved: q => setP(x => ({ ...x, food: q.food, servingIndex: Math.min(x.servingIndex, q.food.servings.length - 1) })) })}><${Icon} n="note-pencil" s=${20} /></button>`}
      <button class=${cx('ic glass', fav && 'fav')} aria-pressed=${fav} aria-label=${fav ? L('إزالة من المفضلة') : L('إضافة للمفضلة')} onClick=${() => { buzz(14); app.favourite(f); }}><${Icon} n=${fav ? 'heart-fill' : 'heart'} s=${21} /></button></div>
    <div class="scroll" onScroll=${scroll}><div class="dishbody stack">
      <div class="row top0"><div class="grow"><h2>${title(f)}</h2><p class="mute s">${[f.brand && tr(f.brand), tr(SOURCE[f.source] ?? '')].filter(Boolean).join(L('، '))}</p></div><div class="kcal"><strong><${Num} v=${n.calories ?? 0} f=${app.energy} /></strong><span class="mute s">${app.energyUnit}</span></div></div>
      <div class="trio3">${[['carbs', 4], ['protein', 4], ['fat', 9]].map(([k, c]) => html`<div class="mcard"><${Ring} f=${(n[k] ?? 0) * c / cals} color=${colorOf(k)}><b>${Fmt.int(n[k] ?? 0)}</b><//><span>${short(k)}${L('، ')}${unitOf(k)}</span></div>`)}</div>
      <section class="card amount"><header class="row sp"><b>${L('الكمية')}</b><button class="link" aria-label=${L('حجم الحصة')} onClick=${e => menu(e, f.servings.map((s, i) => [servingLabel(s.label), () => setServing(i)]))}>${servingLabel(f.servings[p.servingIndex].label)}<${Icon} n="caret-down" s=${14} /></button></header>
        <button class="qty" aria-label=${L('عدد الحصص')} onClick=${async () => { const t = await ask({ title: L('عدد الحصص'), input: Fmt.num(p.quantity, 2), numeric: true, ok: L('تم') }), v = t == null ? null : Fmt.parse(t); if (v > 0 && v <= 5000) setQ(v); }}>${Fmt.num(p.quantity, 2)}</button>
        ${gram ? html`<${Ruler} key="g" v=${p.quantity} on=${setQ} min=${1} max=${3000} step=${1} h=${70} label=${L('الكمية')} unit=${L('غ')} />` : html`<${Ruler} key=${'s' + p.servingIndex} v=${p.quantity} on=${setQ} min=${0.25} max=${50} step=${0.25} major=${4} gap=${15} h=${70} label=${L('الكمية')} />`}</section>
      ${!pick && html`${entry && html`<${MealChips} v=${meal} on=${setMeal} />`}<div class="box"><${When} a=${L('الوقت')} type="time" v=${time} on=${setTime} /></div>`}
      <section class="card facts"><h3>${L('القيم الغذائية')}</h3>${Object.keys(NUTRIENTS).filter(k => n[k] != null).map(k => html`<div class="fact"><span class="grow">${tr(NUTRIENTS[k][0])}</span><b>${Fmt.num(n[k])} ${unitOf(k)}</b><span class="mute pc">${goal[k] > 0 ? Fmt.int(n[k] / goal[k] * 100) + '%' : ''}</span></div>`)}
        <p class="mute xs">${L('النسبة من هدفك اليومي. العناصر اللي ما تطلع ما ذكرها المصدر')}</p></section></div></div>
    <div class="actions">${drop && html`<button class="link bad" onClick=${() => { nav.close(); drop(); }}>${L('احذف المكوّن')}</button>`}<${Btn} disabled=${!(p.quantity > 0)} onClick=${save}>${change ? L('حفظ التعديل') : pick ? L('أضف المكون') : entry ? L('حفظ التعديل') : meal == null ? L('إضافة') : L('أضف إلى %@', app.mealName(meal))}<//></div></div>`;
}

export function MacroLine({ n }) {
  const parts = [['carbs', 4], ['protein', 4], ['fat', 9]].map(([k, c]) => [k, (n[k] ?? 0) * c]), t = Math.max(parts.reduce((a, x) => a + x[1], 0), 0.001), c = 2 * Math.PI * 43;
  let at = 0;
  return html`<div class="macroline"><span class="ring donut" style="width:98px;height:98px"><svg viewBox="0 0 98 98" aria-hidden="true"><circle cx="49" cy="49" r="43" stroke-width="10" class="track" />${parts.map(([k, v]) => { const o = at; at += v / t; return html`<circle cx="49" cy="49" r="43" stroke-width="10" fill="none" style=${{ stroke: colorOf(k), strokeDasharray: `${v / t * c} ${c}`, strokeDashoffset: -o * c, transform: 'rotate(-90deg)', transformOrigin: 'center' }} />`; })}</svg><span><b>${app.energy(n.calories)}</b><small>${app.energyUnit}</small></span></span>
    ${parts.map(([k]) => html`<span class="m3"><b style=${{ color: `color-mix(in srgb,${colorOf(k)} 82%,var(--ink))` }}>${Fmt.int(n[k] ?? 0)} ${unitOf(k)}</b><small>${short(k)}</small></span>`)}</div>`;
}

const MAIN4 = ['calories', 'fat', 'carbs', 'protein'];
export function CreateFood({ nav, name: n0 = '', barcode: b0 = '', editing: ed, saved }) {
  const g0 = ed ? gramIndex(ed) : -1, [v, set] = useState({ name: ed?.name ?? n0, brand: ed?.brand ?? '', barcode: ed?.barcode ?? b0, serving: ed ? servingLabel(ed.servings[0].label) : tr('حصة'), grams: g0 >= 0 ? 1 / ed.servings[g0].multiplier : 0, n: { ...ed?.nutrients } });
  const put = k => x => set(o => ({ ...o, [k]: x })), num = k => html`<${NumberField} key=${k} a=${tr(NUTRIENTS[k][0])} v=${v.n[k] ?? 0} unit=${unitOf(k)} on=${x => set(o => { const m = { ...o.n }; if (x) m[k] = x; else if (k === 'calories') m[k] = 0; else delete m[k]; return { ...o, n: m }; })} />`;
  const save = () => {
    const label = !v.serving.trim() || v.serving === tr('حصة') ? 'حصة' : ed && v.serving === servingLabel(ed.servings[0].label) ? ed.servings[0].label : v.serving.trim();
    const f = makeFood({ id: ed?.id ?? 'my:' + newID(), name: v.name.trim(), brand: v.brand.trim(), barcode: normalizeBarcode(v.barcode), nutrients: v.n, servings: [{ label, multiplier: 1 }, ...(v.grams > 0 ? [{ label: '100 غ', multiplier: 100 / v.grams }, { label: 'غرام', multiplier: 1 / v.grams }] : [])], source: 'custom' });
    if (app.change(L('انحفظ الصنف'), j => j.store.save('food', { id: f.id, food: f }))) { nav.close(); saved?.(portion(f)); }
  };
  return html`<${Page} t=${ed ? L('تعديل الصنف') : L('صنف جديد')} nav=${nav} action=${[L('حفظ'), save]} disabled=${!v.name.trim() || v.n.calories == null}><${Form}>
    <${Section}><${Field} v=${v.name} on=${put('name')} placeholder=${L('اسم الصنف')} aria-label=${L('اسم الصنف')} /><${Field} v=${v.brand} on=${put('brand')} placeholder=${L('الشركة (اختياري)')} aria-label=${L('الشركة (اختياري)')} /><${Field} v=${v.barcode} on=${put('barcode')} inputmode="numeric" placeholder=${L('الباركود (اختياري)')} aria-label=${L('الباركود (اختياري)')} /><//>
    <${Section} foot=${L('اكتب الوزن إذا تبي تسجل بالغرام')}><${Field} v=${v.serving} on=${put('serving')} placeholder=${L('وصف الحصة، مثل: كوب')} aria-label=${L('وصف الحصة، مثل: كوب')} /><${NumberField} a=${L('وزن الحصة (اختياري)')} v=${v.grams} on=${put('grams')} unit=${L('غ')} /><//>
    <${Section} t=${L('القيم لكل حصة')}>${MAIN4.map(num)}<//><${Section} t=${L('اختياري')}>${Object.keys(NUTRIENTS).filter(k => !MAIN4.includes(k)).map(num)}<//><//><//>`;
}

/** The ingredient rows shared by meals, recipes and the review after voice or photo. */
export const Portions = ({ t, items, on, nav }) => html`<${Section} t=${t} foot=${items.length > 0 && L('اضغط الصنف لتعديل كميته، واسحبه على جنب لحذفه')}>
  ${items.map(p => html`<${Swipe} key=${p.id} on=${() => on(x => x.filter(q => q.id !== p.id))}><${FoodRow} p=${p} edit open=${() => nav.sheet(FoodDetail, { start: p, change: true, pick: q => on(x => x.map(o => (o.id === p.id ? { ...q, id: p.id } : o))) })} /><//>`)}
  <${Act} icon="plus" on=${() => nav.sheet(SearchView, { meal: 0, pick: p => on(x => [...x, { ...p, id: newID() }]) })}>${L('إضافة صنف')}<//><//>`;

/** A new meal or recipe was saved: log it now as well? */
const offer = (items, name) => intoMeal(null, i => app.log(items, i), { name, kcal: total(items.map(amount)).calories, later: true });
export function MealEditor({ nav, meal }) {
  const [name, setName] = useState(meal?.name ?? ''), [items, set] = useState(meal?.items ?? []);
  return html`<${Page} t=${L('وجبة محفوظة')} nav=${nav} disabled=${!name.trim() || !items.length} action=${[L('حفظ'), () => app.change(L('انحفظت الوجبة'), j => j.store.save('meal', { id: meal?.id ?? newID(), name: name.trim(), items })) && (nav.close(), !meal && offer(items, name.trim()))]}><${Form}>
    <${Section}><${Field} v=${name} on=${setName} placeholder=${L('اسم الوجبة')} aria-label=${L('اسم الوجبة')} /><//><${Portions} t=${L('الأصناف')} items=${items} on=${set} nav=${nav} /><${Section} t=${L('المجموع')}><${MacroLine} n=${total(items.map(amount))} /><//><//><//>`;
}
export function RecipeEditor({ nav, recipe: r, unmatched = [] }) {
  const [name, setName] = useState(r?.name ?? ''), [servings, setS] = useState(r?.servings ?? 1), [items, set] = useState(r?.ingredients ?? []), [steps, setSteps] = useState((r?.steps ?? []).join('\n')), area = useRef();
  useEffect(() => fit(area.current), []);
  const now = { ...r, id: r?.id ?? newID(), name: name.trim(), servings, ingredients: items, steps: steps.split('\n').map(s => s.trim()).filter(Boolean) };
  return html`<${Page} t=${L('وصفة')} nav=${nav} disabled=${!name.trim() || !items.length || !(servings > 0)} action=${[L('حفظ'), () => app.change(L('انحفظت الوصفة'), j => j.store.save('recipe', now)) && (nav.close(), !r?.id && offer([portion(recipeFood(now))], now.name))]}><${Form}>
    <${Section}><${Field} v=${name} on=${setName} placeholder=${L('اسم الوصفة')} aria-label=${L('اسم الوصفة')} /><${NumberField} a=${L('عدد الحصص')} v=${servings} on=${setS} /><//>
    <${Portions} t=${L('المكونات')} items=${items} on=${set} nav=${nav} />
    ${unmatched.length > 0 && html`<${Section} t=${L('مكونات ما لقيناها، أضفها يدويًا')}>${unmatched.map(u => html`<${Line} a=${u} />`)}<//>`}
    <${Section} t=${L('لكل حصة')}><${MacroLine} n=${recipePerServing(now)} /><//>
    <${Section} t=${L('الطريقة')}><${Field} area inputRef=${area} v=${steps} on=${setSteps} placeholder=${L('كل خطوة في سطر')} aria-label=${L('الطريقة')} /><//>
    ${/^https?:/.test(r?.url ?? '') && html`<${Section}><${Act} icon="link" href=${r.url}>${L('فتح المصدر')}<//><//>`}<//><//>`;
}
/** Most sites do not let another page read them, so pasting the ingredients is offered as well. */
export function RecipeImport({ nav }) {
  const [link, setLink] = useState(''), [text, setText] = useState(''), [busy, setB] = useState(false), [err, setE] = useState(null), [done, setD] = useState(null);
  if (done) return html`<${RecipeEditor} nav=${nav} ...${done} />`;
  const match = async (page, url) => {
    const items = [], miss = [];
    for (const l of page.ingredients) { const it = parseLine(l), p = it && await resolveItem(it, app.foods, app.store.all('food').map(f => f.food)); if (p) items.push(p); else miss.push(l); }
    setD({ recipe: { name: page.name, servings: page.servings, ingredients: items, steps: page.steps, url }, unmatched: miss });
  };
  const load = async () => {
    let u; try { u = new URL(link.includes('://') ? link.trim() : 'https://' + link.trim()); } catch { /* reported below */ }
    if (u?.protocol !== 'https:') return setE(L('اكتب رابطًا يبدأ بـ https'));
    setB(true); setE(null);
    try { const r = await fetch(u, { signal: AbortSignal.timeout(15000), credentials: 'omit' }), page = parseRecipePage(await r.text()); if (page) await match(page, u.href); else setE(L('ما لقينا وصفة مقروءة في هالصفحة')); } catch { setE(L('هالموقع ما يسمح للمتصفح يقرأ صفحته. انسخ المكونات والصقها تحت')); }
    setB(false);
  };
  return html`<${Page} t=${L('استيراد وصفة')} nav=${nav}><${Form}><${Section}><${Field} ltr v=${link} on=${setLink} type="url" inputmode="url" placeholder="https://" aria-label=${L('استيراد وصفة من رابط')} />${err && html`<p class="line bad">${err}</p>`}<${Act} disabled=${busy || !link.trim()} on=${load}>${busy ? html`<${Spin} />` : L('استيراد')}<//><//>
    <${Section} t=${L('أو الصق المكونات')} foot=${L('كل مكون في سطر، مثل: 2 كوب رز')}><${Field} area v=${text} on=${setText} placeholder=${L('كل مكون في سطر، مثل: 2 كوب رز')} aria-label=${L('أو الصق المكونات')} /><${Act} disabled=${!text.trim()} on=${() => match({ name: '', servings: 1, steps: [], ingredients: text.split('\n').map(s => s.trim()).filter(Boolean) })}>${L('عرض الأصناف')}<//><//><//><//>`;
}
