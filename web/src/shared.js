// Recipes that people share with each other. What the coach wrote for one person, once they read and added it, goes to the
// public site without their name or anything from their diary; what others added comes back once a day and stays on the device.
import { Lang, newID, per100g, portion, gramIndex, amount } from './core.js';
import { app, Prefs, Photos, Cloud, refresh } from './state.js';
import { userRecipe, CHAT } from './ask.js';

const DAY = 864e5, MOST = 2000, local = /^(localhost|127\.0\.0\.1|\[::1\])$/.test(location.hostname);
/** The public site holds the shared book, wherever this copy of the app is open. */
const at = path => (local ? location.origin : 'https://luqma-71e.pages.dev') + '/api/recipes' + path;
const round = x => Math.round((x ?? 0) * 100) / 100;

/** Only what someone else needs to cook it. */
export const outward = r => ({
  id: r.id, name: r.name, about: r.about ?? '', kitchen: r.kitchen ?? '', tags: r.tags ?? [], minutes: r.minutes || 1, servings: r.servings,
  ingredients: r.ingredients.map(p => { const g = p.quantity * (p.food.servings[p.servingIndex]?.multiplier ?? 1) * 100, a = amount(p), x = k => round((a[k] ?? 0) * 100 / g); return { name: p.food.name, grams: round(g), calories: x('calories'), protein: x('protein'), carbs: x('carbs'), fat: x('fat') }; }),
  steps: r.steps,
});
/** The app's own food when the values agree, or one made from what came with the recipe. */
const inward = r => ({ ...r, by: CHAT, from: 'shared', ingredients: r.ingredients.map(i => {
  const own = app.foods.named(i.name), n = { calories: i.calories, protein: i.protein, carbs: i.carbs, fat: i.fat };
  const f = own && gramIndex(own) >= 0 && Math.abs((own.nutrients.calories ?? 0) - i.calories) <= Math.max(5, i.calories * 0.06) ? own : per100g({ id: 'ai:' + r.id + i.name, name: i.name, nutrients: n, serving: 'الكمية المقدرة', grams: i.grams, source: 'ai' });
  return portion(f, gramIndex(f), i.grams, r.id + i.name);
}) });

export const Shared = {
  raw: [], made: null,
  get gives() { return Prefs.get('give', true); },
  get takes() { return Prefs.get('take', true); },
  give(on) { Prefs.set('give', on); if (!on) Prefs.set('giving', null); refresh(); },
  async take(on) {
    Prefs.set('take', on); Prefs.set('sharedAt', null); Prefs.set('sharedNext', null);
    if (!on) await Shared.put([]); refresh();
    if (on) Shared.run();
  },
  /** In the language of the app, without what the user already keeps or hid. */
  get list() {
    const lang = Lang.en ? 'en' : 'ar', gone = Prefs.get('sharedOff', []), key = lang + gone.length;
    if (Shared.made?.key !== key) Shared.made = { key, list: Shared.raw.filter(r => r.lang === lang && !gone.includes(r.id)).map(r => ({ ...userRecipe(inward(r)), mine: false, chat: false, shared: true })).reverse() };
    return Shared.made.list.filter(c => !app.store.get('recipe', c.id));
  },
  async put(list) { Shared.raw = list; Shared.made = null; app.counts = null; await Photos.put('shared', list).catch(() => {}); },   // kept beside the photos: the diary's own rows sync and back up, these do not

  async start() {
    Shared.raw = await Photos.get('shared').catch(() => null) ?? []; Shared.made = null; app.counts = null; refresh();
    const soon = () => setTimeout(() => Shared.run(), 4000);
    addEventListener('online', soon); document.addEventListener('visibilitychange', () => { if (!document.hidden) soon(); });
    soon();
  },
  /** Hands in what waits, then asks for news when the last time is a day ago. Quiet when there is no internet. */
  async run() {
    if (Shared.busy || !Cloud.online) return;
    Shared.busy = true;
    try { await Shared.send(); await Shared.fetch(); } catch { /* the next time */ } finally { Shared.busy = false; }
  },
  add(r) { if (!Shared.gives || r.by !== CHAT || r.from === 'shared') return; Prefs.set('giving', [...new Set([...Prefs.get('giving', []), r.id])]); Shared.run(); },
  async send() {
    // A name for this device made for this alone, so it cannot be tied to the user's own server.
    let device = Prefs.get('giver'); if (!device) Prefs.set('giver', device = newID());
    if (Prefs.get('giveAfter', 0) > Date.now()) return;
    for (const id of Prefs.get('giving', [])) {
      const r = app.store.get('recipe', id);
      if (r && Shared.gives) {
        const x = await fetch(at(''), { method: 'POST', signal: AbortSignal.timeout(20000), headers: { 'content-type': 'application/json' }, body: JSON.stringify({ device, recipe: outward(r) }) });
        if (x.status === 429) return Prefs.set('giveAfter', Date.now() + DAY / 2);   // enough for today; it goes tomorrow
        if (x.status >= 500) return;
      }
      Prefs.set('giving', Prefs.get('giving', []).filter(x => x !== id));
    }
  },
  async fetch() {
    if (!Shared.takes || Date.now() - Prefs.get('sharedAt', 0) < DAY * 0.9) return;
    let next = Prefs.get('sharedNext', 0), list = Shared.raw, more = true;
    while (more) {
      const x = await fetch(at('?after=' + next), { signal: AbortSignal.timeout(20000) });
      if (!x.ok || !x.headers.get('content-type')?.includes('json')) { if (x.status === 404) Prefs.set('sharedAt', Date.now()); return; }
      const n = await x.json(), gone = new Set(n.gone), had = new Set(n.recipes.map(r => r.id));
      list = [...list.filter(r => !gone.has(r.id) && !had.has(r.id)), ...n.recipes].slice(-MOST); next = n.next; more = n.more;
    }
    await Shared.put(list); Prefs.set('sharedNext', next); Prefs.set('sharedAt', Date.now()); refresh();
  },
  /** Hides it here at once, and tells the site. */
  async report(id) {
    Prefs.set('sharedOff', [...Prefs.get('sharedOff', []), id].slice(-300)); refresh();
    try { await fetch(at(`/${id}/report`), { method: 'POST', signal: AbortSignal.timeout(20000) }); } catch { /* hidden here all the same */ }
  },
};
