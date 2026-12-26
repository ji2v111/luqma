// The connector: a stateless MCP server over HTTP. Descriptions are written for Claude, so they stay in English.
import { Refused, json, put, isDay, clampMeal } from './index.js';
import { Store, Journal, Day, NUTRIENTS, entryNutrients, entryTitle, amountText, per100g, portion, toRef, Goal, newID } from '../../web/src/core.js';

const VERSIONS = ['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05'];
const INSTRUCTIONS = `Luqma (لقمة) is the user's food diary. The phone is the source of truth and this server only relays the last 7 days, so older days are not here.
When the user says they photographed a product or a meal, or asks you to process their photos: call list_captures, then get_capture for each one, read the label or judge the portion, and call submit_capture. Take nutrition from the printed label or the product_database field; if you had to estimate, set estimated to true and say so.
What you write shows up in the app at its next sync. Reply in the user's language.`;

const num = (description, extra) => ({ type: 'number', description, ...extra });
const str = description => ({ type: 'string', description });
const date = str('Day as YYYY-MM-DD. Default: today in the user\'s time zone.');
const meal = { description: 'Meal name as shown by get_day (e.g. "الغداء" or "lunch") or its index starting at 0.', type: ['string', 'integer'] };
const nutrition = {
  type: 'object', description: 'Amounts in 100 g (or 100 ml) of the food, not in the serving.', required: ['calories', 'protein', 'carbs', 'fat'],
  properties: {
    calories: num('kcal'), protein: num('g'), carbs: num('g'), fat: num('g'), fiber: num('g'), sugar: num('g'), saturatedFat: num('g'), transFat: num('g'),
    cholesterol: num('mg'), sodium: num('mg (salt in g × 400)'), potassium: num('mg'), calcium: num('mg'), iron: num('mg'),
  },
};
const item = {
  type: 'object', required: ['name', 'per_100g', 'grams'],
  properties: {
    name: str('Specific name in the user\'s language, e.g. "زبادي المراعي كامل الدسم".'), name_en: str('English name.'), brand: str('Brand.'), barcode: str('Digits only.'),
    per_100g: nutrition, grams: num('Total grams (or ml) the user ate.', { exclusiveMinimum: 0, maximum: 10000 }),
    serving_name: str('What one serving is, e.g. "علبة", "حبة", "شريحة".'), serving_grams: num('Grams in that serving.', { exclusiveMinimum: 0, maximum: 10000 }),
    estimated: { type: 'boolean', description: 'True when the numbers are your estimate rather than read from a label or database.' },
  },
};
const RO = { readOnlyHint: true, openWorldHint: false }, W = { readOnlyHint: false, destructiveHint: false, openWorldHint: false };
const obj = (properties, required = []) => ({ type: 'object', properties, required });

const TOOLS = [
  { name: 'get_day', title: 'Read a day', annotations: RO, description: 'The diary for one day: goal, what was eaten by meal, what is left, exercise, water, steps and weight.', inputSchema: obj({ date }), run: getDay },
  { name: 'get_week', title: 'Read the last week', annotations: RO, description: 'Totals for each of the last 7 days, the averages, and weigh-ins. Older days are only on the phone.', inputSchema: obj({}), run: getWeek },
  { name: 'log_food', title: 'Add food', annotations: W, description: 'Adds one or more foods to a meal.', inputSchema: obj({ date, meal, items: { type: 'array', items: item, minItems: 1, maxItems: 20 } }, ['meal', 'items']), run: logFood },
  { name: 'log_other', title: 'Add water, weight, steps or exercise', annotations: W, description: 'water adds millilitres to the day; weight and steps replace the day\'s value; exercise adds a cardio session.',
    inputSchema: obj({ date, type: { type: 'string', enum: ['water_ml', 'weight_kg', 'steps', 'exercise'] }, value: num('Millilitres, kilograms, steps, or minutes of exercise.', { exclusiveMinimum: 0 }), exercise_name: str('For exercise.'), calories: num('For exercise: kcal burned.') }, ['type', 'value']), run: logOther },
  { name: 'delete_entry', title: 'Delete an entry', annotations: { ...W, destructiveHint: true }, description: 'Deletes one diary entry by the id shown in get_day. Ask the user first unless they named the entry.', inputSchema: obj({ id: str('Entry id.') }, ['id']), run: deleteEntry },
  { name: 'list_captures', title: 'List waiting photos', annotations: RO, description: 'Photos of products, barcodes and meals the user sent from the app and that still need reading.', inputSchema: obj({}), run: listCaptures },
  { name: 'get_capture', title: 'See a photo', annotations: { ...RO, openWorldHint: true }, description: 'The photo itself, the barcode, the user\'s note, and the product from Open Food Facts when the barcode is known there. The note may say how much was eaten.', inputSchema: obj({ id: str('Capture id.') }, ['id']), run: getCapture },
  { name: 'submit_capture', title: 'Send the result to the app', annotations: W, description: 'Adds what the photo shows to the meal the user chose, and deletes the photo from the server. Leave items empty and give a reason when it cannot be read.',
    inputSchema: obj({ id: str('Capture id.'), items: { type: 'array', items: item, maxItems: 20 }, reason: str('Why it could not be read, in the user\'s language.') }, ['id', 'items']), run: submitCapture },
];

const rpc = (id, result) => ({ jsonrpc: '2.0', id, result });
const rpcError = (id, code, message) => ({ jsonrpc: '2.0', id, error: { code, message } });

export async function handleMcp(request, env, owner) {
  if (request.method !== 'POST') return new Response(null, { status: 405, headers: { allow: 'POST' } });
  let m;
  try { m = await request.json(); } catch { return json(rpcError(null, -32700, 'parse error'), 400); }
  if (Array.isArray(m)) {
    const out = (await Promise.all(m.slice(0, 20).map(x => handle(x, env, owner)))).filter(Boolean);
    return out.length ? json(out) : new Response(null, { status: 202 });
  }
  const r = await handle(m, env, owner);
  return r ? json(r) : new Response(null, { status: 202 });
}

async function handle(m, env, owner) {
  if (!m || m.jsonrpc !== '2.0' || typeof m.method !== 'string') return rpcError(m?.id ?? null, -32600, 'invalid request');
  if (m.id == null) return null; // a notification
  switch (m.method) {
    case 'initialize': {
      const v = m.params?.protocolVersion;
      return rpc(m.id, { protocolVersion: VERSIONS.includes(v) ? v : VERSIONS[0], capabilities: { tools: {} }, serverInfo: { name: 'luqma', title: 'Luqma', version: '1.0.0' }, instructions: INSTRUCTIONS });
    }
    case 'ping': return rpc(m.id, {});
    case 'tools/list': return rpc(m.id, { tools: TOOLS.map(({ run, ...t }) => t) });
    case 'tools/call': {
      const tool = TOOLS.find(t => t.name === m.params?.name);
      if (!tool) return rpcError(m.id, -32602, 'unknown tool');
      try {
        const out = await tool.run(await open(env, owner), m.params.arguments ?? {});
        return rpc(m.id, { content: out.content ?? [{ type: 'text', text: JSON.stringify(out) }] });
      } catch (e) {
        if (!(e instanceof Problem)) { console.error(e.stack ?? e); e = new Problem('server error, try again'); }
        return rpc(m.id, { isError: true, content: [{ type: 'text', text: e.message }] });
      }
    }
    default: return rpcError(m.id, -32601, 'method not found');
  }
}
class Problem extends Error {}

/** Loads the device's week into the same Journal the app uses, so the numbers agree. */
async function open(env, owner) {
  const who = await env.DB.prepare('select * from owner where id=?').bind(owner).first();
  if (!who) throw new Problem('Nothing has been synced with this link yet, or it was idle for over a week. Ask the user to open Luqma, go to Settings > Advanced settings, and sync.');
  const { results } = await env.DB.prepare('select kind,id,json from record where owner=? and json is not null order by seq').bind(owner).all();
  const store = new Store();
  store.load({ rows: results.map(r => ({ kind: r.kind, id: r.id, value: JSON.parse(r.json) })) });
  const j = new Journal(store);
  j.fallbackWeight = who.weight ?? undefined;
  const today = new Intl.DateTimeFormat('en-CA', { timeZone: who.tz ?? 'UTC', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date());
  return { env, owner, j, today, who };
}
const save = (c, kind, value, day) => put(c.env, c.owner, 'claude', { kind, id: value.id, day, json: JSON.stringify(value) });
const dayArg = (c, a) => { if (a.date == null) return c.today; if (!isDay(a.date)) throw new Problem('date must be YYYY-MM-DD'); return a.date; };

const EN_MEALS = { breakfast: 0, lunch: 1, dinner: 2, snack: 3, snacks: 3 };
function mealArg(c, v) {
  const names = c.j.settings.mealNames;
  if (Number.isInteger(v) && v >= 0 && v < names.length) return v;
  const s = String(v ?? '').trim().toLowerCase(), i = names.findIndex(n => n.toLowerCase() === s);
  const found = i >= 0 ? i : EN_MEALS[s];
  if (found == null || found >= names.length) throw new Problem(`Unknown meal. Use one of: ${names.join(', ')}`);
  return found;
}
const round = n => Object.fromEntries(Object.entries(n).map(([k, v]) => [k, +v.toFixed(1)]));
const main = n => round({ calories: n.calories ?? 0, protein: n.protein ?? 0, carbs: n.carbs ?? 0, fat: n.fat ?? 0 });

function getDay(c, a) {
  const day = dayArg(c, a), s = c.j.summary(day), names = c.j.settings.mealNames;
  return {
    date: day, today: c.today, goal: main(s.goal.target), eaten: round(s.food), remaining_calories: Math.round(s.remaining),
    meals: names.map((name, i) => ({ name, entries: s.meal(i).map(e => ({ id: e.id, food: entryTitle(e), ...(e.portion && { amount: amountText(e.portion) }), ...main(entryNutrients(e)) })) })),
    exercise: s.exercises.map(e => ({ name: e.name, minutes: e.minutes, calories: Math.round(e.calories) })),
    water_ml: s.log.waterMl, water_goal_ml: c.j.settings.waterGoalMl, steps: s.log.steps, weight_kg: c.j.weight(day), goal_weight_kg: c.j.profile.goalWeightKg,
  };
}
function getWeek(c) {
  const days = Day.last(7, c.today), { average, logged } = c.j.averages(days);
  return {
    days: days.map(d => { const s = c.j.summary(d); return { date: d, logged: s.entries.length > 0, goal_calories: Math.round(s.goal.target.calories), ...main(s.food), water_ml: s.log.waterMl, steps: s.log.steps }; }),
    average_of_logged_days: { days: logged, ...round(average) }, goal: main(c.j.goal(c.today).base), weigh_ins: c.j.measures('weight').map(m => ({ date: m.date, kg: m.value })),
    profile: { sex: c.j.profile.sex, age: Goal.age(c.j.profile.birth), height_cm: c.j.profile.heightCm, goal_weight_kg: c.j.profile.goalWeightKg, weekly_change_kg: c.j.profile.weeklyKg },
  };
}

function foodFrom(i, id) {
  const text = (v, n) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, n) : undefined);
  const name = text(i?.name, 120), grams = i?.grams, raw = i?.per_100g ?? {};
  if (!name) throw new Problem('Each item needs a name.');
  if (!(grams > 0 && grams <= 10000)) throw new Problem(`"${name}": grams must be between 0 and 10000.`);
  const n = {};
  for (const k of Object.keys(NUTRIENTS)) if (typeof raw[k] === 'number' && raw[k] >= 0 && raw[k] <= 100000) n[k] = raw[k];
  for (const k of ['calories', 'protein', 'carbs', 'fat']) if (n[k] == null) throw new Problem(`"${name}": per_100g.${k} is missing.`);
  // Catches a value typed for the serving instead of 100 g, and kJ typed as kcal.
  if (n.calories > 902 || n.protein + n.carbs + n.fat > 101) throw new Problem(`"${name}": these numbers are impossible for 100 g. Convert the label to 100 g and use kcal.`);
  const energy = 4 * n.protein + 4 * n.carbs + 9 * n.fat;
  if (n.calories > 40 && energy > 40 && (n.calories > energy * 1.9 || n.calories < energy * 0.45)) throw new Problem(`"${name}": ${n.calories} kcal does not fit ${n.protein} g protein, ${n.carbs} g carbs and ${n.fat} g fat. Check the label again.`);
  const sg = i.serving_grams > 0 && i.serving_grams <= 10000 ? i.serving_grams : null;
  const food = per100g({ id, name, nameEn: text(i.name_en, 120), brand: text(i.brand, 60), barcode: (text(i.barcode, 20) ?? '').replace(/\D/g, '').replace(/^0+/, ''), nutrients: n, serving: text(i.serving_name, 30), grams: sg, source: i.estimated ? 'ai' : 'custom' });
  // "2 cans" reads better than "660 g" when the amount is a round number of servings.
  const q = sg ? grams / sg : 0;
  return q && Math.abs(q * 4 - Math.round(q * 4)) < 0.02 ? portion(food, 0, Math.round(q * 4) / 4) : portion(food, food.servings.length - 1, grams);
}
const entry = (p, day, meal, id = newID()) => ({ id, date: day, meal, portion: p, loggedAt: toRef() });
const written = (e, names) => ({ id: e.id, food: e.portion.food.name, amount: amountText(e.portion), meal: names[e.meal], date: e.date, ...main(entryNutrients(e)) });

async function logFood(c, a) {
  const day = dayArg(c, a), m = mealArg(c, a.meal);
  if (!Array.isArray(a.items) || !a.items.length || a.items.length > 20) throw new Problem('items must hold 1 to 20 foods.');
  const es = a.items.map(i => entry(foodFrom(i, 'ai:' + newID()), day, m));
  await c.env.DB.batch(es.map(e => save(c, 'entry', e, day)));
  return { added: es.map(e => written(e, c.j.settings.mealNames)), note: 'Shows in the app at its next sync.' };
}
async function logOther(c, a) {
  const day = dayArg(c, a), v = a.value, max = { water_ml: 10000, weight_kg: 400, steps: 200000, exercise: 1440 }[a.type];
  if (!max) throw new Problem('Unknown type.');
  if (!(v > 0 && v <= max)) throw new Problem(`value must be between 0 and ${max}.`);
  if (a.type === 'weight_kg') { if (v < 20) throw new Problem('weight is in kilograms.'); await save(c, 'measure', { id: `${day}:weight`, date: day, type: 'weight', value: v }, day).run(); }
  else if (a.type === 'exercise') {
    if (!(a.calories >= 0 && a.calories <= 10000)) throw new Problem('Give the calories burned.');
    await save(c, 'exercise', { id: newID(), date: day, name: String(a.exercise_name ?? 'تمرين').slice(0, 80), isCardio: true, minutes: v, calories: a.calories, sets: 0, reps: 0, weightKg: 0 }, day).run();
  } else { const l = c.j.log(day); await save(c, 'day', a.type === 'steps' ? { ...l, steps: Math.round(v) } : { ...l, waterMl: l.waterMl + v }, day).run(); }
  return { saved: true, date: day, type: a.type, value: v };
}
/** Today's steps from the Health app. */
export async function setSteps(env, owner, n) {
  let c;
  try { c = await open(env, owner); } catch (e) { throw e instanceof Problem ? new Refused(404, 'unknown link') : e; }
  await save(c, 'day', { ...c.j.log(c.today), steps: n }, c.today).run();
  return { saved: true, date: c.today, steps: n };
}
async function deleteEntry(c, a) {
  const e = c.j.store.get('entry', String(a.id));
  if (!e) throw new Problem('No entry with that id in the last 7 days.');
  await put(c.env, c.owner, 'claude', { kind: 'entry', id: e.id, day: e.date }).run();
  return { deleted: entryTitle(e) };
}

const capRow = (c, r) => ({ id: r.id, kind: r.kind, has_photo: !!r.has, date: r.day, meal: c.j.settings.mealNames[r.meal] ?? r.meal, ...(r.barcode && { barcode: r.barcode }), ...(r.note && { note: r.note }) });
async function listCaptures(c) {
  const { results } = await c.env.DB.prepare(`select id,kind,day,meal,note,barcode,image is not null has from capture where owner=? and status='pending' order by at`).bind(c.owner).all();
  return { waiting: results.map(r => capRow(c, r)), ...(!results.length && { note: 'No photos are waiting.' }) };
}
async function pending(c, id) {
  const r = await c.env.DB.prepare(`select *, image is not null has from capture where owner=? and id=?`).bind(c.owner, String(id)).first();
  if (!r) throw new Problem('No such photo. It may have passed its 24 hours.');
  if (r.status !== 'pending') throw new Problem('This photo was already processed.');
  return r;
}
async function getCapture(c, a) {
  const r = await pending(c, a.id), info = capRow(c, r);
  if (r.barcode) info.product_database = (await lookUp(r.barcode)) ?? 'not found';
  return { content: [{ type: 'text', text: JSON.stringify(info) }, ...(r.image ? [{ type: 'image', data: r.image, mimeType: r.mime }] : [])] };
}
async function lookUp(code) {
  try {
    const r = await fetch(`https://world.openfoodfacts.org/api/v2/product/${code}.json?fields=product_name,product_name_ar,brands,quantity,serving_size,nutriments`, { headers: { 'user-agent': 'LuqmaFoodDiary/1.0' }, signal: AbortSignal.timeout(6000) });
    const p = r.ok && (await r.json()).product;
    if (!p) return null;
    const keep = Object.fromEntries(Object.entries(p.nutriments ?? {}).filter(([k]) => k.endsWith('_100g')).slice(0, 40));
    return { source: 'Open Food Facts', name: p.product_name_ar || p.product_name, brand: p.brands, package: p.quantity, serving: p.serving_size, nutriments_per_100g: keep };
  } catch { return null; }
}
async function submitCapture(c, a) {
  const r = await pending(c, a.id), items = Array.isArray(a.items) ? a.items.slice(0, 20) : [];
  // The photo is deleted here, in the same step that writes the result.
  const finish = (status, message) => c.env.DB.prepare(`update capture set status=?, message=?, image=null, note=null where id=? and owner=?`).bind(status, message, r.id, c.owner);
  if (!items.length) {
    if (!a.reason) throw new Problem('Give items, or a reason.');
    await finish('failed', String(a.reason).slice(0, 200)).run();
    return { photo_deleted: true };
  }
  const es = items.map((i, n) => entry(foodFrom({ barcode: n === 0 && r.kind === 'product' ? r.barcode ?? undefined : undefined, ...i }, `cap:${r.id}:${n}`), r.day, clampMeal(r.meal), `${r.id}-${n}`));
  const foods = r.kind === 'product' ? es.map(e => save(c, 'food', { id: e.portion.food.id, food: e.portion.food })) : [];
  await c.env.DB.batch([...es.map(e => save(c, 'entry', e, r.day)), ...foods, finish('done', null)]);
  return { added: es.map(e => written(e, c.j.settings.mealNames)), photo_deleted: true, note: 'Shows in the app at its next sync.' };
}
