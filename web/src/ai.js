// Any AI service the user adds with their own key. Requests go straight from this device to it.
// The same rules as Packages/LuqmaCore/Sources/LuqmaCore/AI.swift; the table of services is built from that file.
import { PROVIDERS, ASK } from './data.js';
import { Ask } from './ask.js';
import { L, Lang, undotted, macros4, newID, per100g, scale } from './core.js';
import { Prefs } from './state.js';

const TEXT = {
  key: p => [L('المفتاح غير مقبول'), L('تأكد إنك نسخته كامل من صفحة %@، أو سوّ مفتاح جديد', p)],
  credit: p => [L('الرصيد خلص'), L('حسابك في %@ ما فيه رصيد كافي. اشحنه من صفحة المزود، أو استخدم مزودًا ثانيًا', p)],
  limit: p => [L('وصلت حد الطلبات'), L('%@ يسمح بعدد محدود من الطلبات في وقت قصير. انتظر شوي وحاول مرة ثانية', p)],
  daily: p => [L('خلص حدك اليومي'), L('وصلت الحد اليومي لهذا النموذج في %@. انتظر لين يتجدد، أو اختر نموذجًا أو مزودًا ثانيًا', p)],
  denied: p => [L('ما عندك صلاحية'), L('مفتاحك في %@ ما يسمح بهذا النموذج. اختر نموذجًا ثانيًا أو عدّل صلاحيات المفتاح', p)],
  region: p => [L('غير متاح في منطقتك'), L('%@ ما يقدم خدمته من مكانك. اختر مزودًا ثانيًا', p)],
  model: p => [L('النموذج غير متاح'), L('هذا النموذج انشال من %@ أو اسمه غير صحيح. اختر نموذجًا ثانيًا', p)],
  vision: p => [L('النموذج ما يقرأ الصور'), L('اختر نموذجًا يدعم الصور من إعدادات %@', p)],
  long: p => [L('الطلب أطول من المسموح'), L('ابدأ محادثة جديدة، أو اختر من %@ نموذجًا يستوعب أكثر', p)],
  busy: p => [L('خوادم المزود مضغوطة'), L('المشكلة من %@ مو منك. حاول بعد شوي', p)],
  offline: p => [L('ما فيه إنترنت'), L('سؤال %@ يحتاج نت. باقي التطبيق شغّال بدونه', p)],
  time: p => [L('تأخر الرد'), L('%@ ما رد في الوقت المتوقع. حاول مرة ثانية أو اختر نموذجًا أسرع', p)],
  blocked: p => [L('ما وصلنا للمزود'), L('ممكن %@ ما يسمح بالاتصال من المتصفح. جرّب من تطبيق الآيفون، أو استخدم OpenRouter لأنه يوصلك لأغلب النماذج', p)],
  refuse: p => [L('النموذج اعتذر'), L('%@ ما جاوب على هذا الطلب. غيّر صياغته وحاول', p)],
  cut: p => [L('الرد ما كمل'), L('وصل رد ناقص من %@. حاول مرة ثانية', p)],
  other: (p, s) => [L('صار خطأ من المزود'), L('رد %@ بخطأ %@. حاول مرة ثانية', p, s || '')],
};
const RETRY = ['limit', 'busy', 'offline', 'time', 'blocked', 'cut', 'other'];
/** What went wrong, in words the user can act on. `until` is when it is worth trying again. */
export class AIError extends Error {
  constructor(kind, p, { detail, wait, status } = {}) {
    const [title, text] = TEXT[kind](p, status);
    super(title + '\n' + text);
    Object.assign(this, { kind, title, text, detail, until: wait ? Date.now() + wait * 1000 : null, canRetry: RETRY.includes(kind) });
  }
}

export function readError(status, body, { message, after, name, image } = {}) {
  const t = body.toLowerCase(), has = r => r.test(t);
  const kind = status === 402 || has(/insufficient[_ ](quota|balance|credit|funds)|credit[_ ]balance|out of credits|(spend|usage)[_ ]limit[_ ]reached|billing_|arrearage|resource package|payment required/) ? 'credit'
    : has(/unsupported_country|country, region|location is not supported|not available in your (country|region|location)/) ? 'region'
    : status === 429 ? (has(/per[ _-]?day|daily|\brpd\b|\btpd\b/) ? 'daily' : 'limit')
    : status === 401 || has(/(invalid|incorrect|missing)[^.]{0,20}(api|auth)[ _-]?key|api[ _]key[ _](not valid|invalid)|authentication_error/) ? 'key'
    : image && status >= 400 && status <= 422 && has(/image|vision|multimodal|modalit/) ? 'vision'
    : status === 403 ? 'denied'
    : status === 413 || has(/context[_ ]length|maximum context|too many tokens|(prompt|request|input)[^.]{0,20}too (long|large)/) ? 'long'
    : status === 404 || has(/model[_ ]not[_ ]found|does not exist|decommissioned|unknown model|invalid model|no endpoints/) ? 'model'
    : status === 408 || status === 504 ? 'time'
    : status >= 500 || has(/overloaded/) ? 'busy' : 'other';
  return new AIError(kind, name, { status, detail: message ? String(message).slice(0, 300) : null, wait: ['limit', 'daily', 'busy'].includes(kind) ? seconds(after, t) : null });
}
/** From the Retry-After header, or from words such as "try again in 1m20s" or "retryDelay": "34s". */
export function seconds(header, t) {
  if (+header > 0) return Math.min(+header, 86400);
  const m = t.match(/(retrydelay"?\s*:\s*"|(try again|retry|wait)( in| after)?\s+)((\d+(\.\d+)?\s*(ms|h|m|s)[a-z]*\s*)+)/);
  if (!m) return null;
  let n = 0;
  for (const [, v, , u] of m[4].matchAll(/(\d+(\.\d+)?)\s*(ms|h|m|s)/g)) n += v * { ms: 0.001, h: 3600, m: 60, s: 1 }[u];
  return n > 0 ? Math.min(Math.max(1, Math.ceil(n)), 86400) : null;
}

// ── The user's services: [{ id, key, model, name?, base? }], kept in this browser only ──
const load = () => {
  const old = Prefs.get('claudeKey');
  if (old) { Prefs.set('ai', { on: 'claude', list: [{ id: 'claude', key: old, model: 'claude-opus-5-6' }] }); Prefs.set('claudeKey', null); }
  return Prefs.get('ai', { on: null, list: [] });
};
export const provider = id => PROVIDERS.find(p => p.id === id);
export const titleOf = a => a.name || provider(a.id)?.name || '';
export const AIKeys = {
  get list() { return load().list; },
  get active() { const s = load(); return s.list.find(a => a.id === s.on) ?? s.list[0] ?? null; },
  save(a) { const s = load(), i = s.list.findIndex(x => x.id === a.id); if (i < 0) s.list.push(a); else s.list[i] = a; Prefs.set('ai', { ...s, on: a.id }); },
  use(id) { Prefs.set('ai', { ...load(), on: id }); },
  remove(id) { const s = load(), list = s.list.filter(a => a.id !== id); Prefs.set('ai', list.length ? { on: s.on === id ? list[0].id : s.on, list } : null); },
};

const SKIP = /embed|whisper|tts|audio|speech|transcri|realtime|moderation|dall-e|image|imagen|veo|sora|rerank|guard|-live|aqa|babbage|davinci|codex|flux|diffusion|lyria|robotics|computer-use|deep-research/i;
const newer = (a, b) => b.localeCompare(a, 'en', { numeric: true });

async function call(a, path, body, { image, limit = 120000 } = {}) {
  const name = titleOf(a), native = a.id === 'claude', base = (a.base || provider(a.id)?.base || '').trim().replace(/\/+$/, '');
  if (!/^https:\/\/[^/]+/.test(base)) throw new AIError('blocked', name);
  if (navigator.onLine === false) throw new AIError('offline', name);
  const headers = native ? { 'x-api-key': a.key, 'anthropic-version': '2026-10-21', 'anthropic-dangerous-direct-browser-access': 'true' } : a.key ? { authorization: 'Bearer ' + a.key } : {};
  if (body) headers['content-type'] = 'application/json';
  if (body?.fallbacks) headers['anthropic-beta'] = 'server-side-fallback-2026-07-01';
  let r, text;
  try {
    r = await fetch(base + path, { method: body ? 'POST' : 'GET', headers, body: body && JSON.stringify(body), signal: AbortSignal.timeout(limit), credentials: 'omit', referrerPolicy: 'no-referrer' });
    text = await r.text();
  } catch (e) { throw new AIError(e.name === 'TimeoutError' ? 'time' : navigator.onLine === false ? 'offline' : r ? 'cut' : 'blocked', name); }
  let j = {}; try { j = JSON.parse(text); } catch { /* not JSON: the status says enough */ }
  if (Array.isArray(j) && j[0]?.error) j = j[0];
  // Some services answer 200 and put the error inside.
  const e = j?.error, status = r.ok && e ? +e.code || 500 : r.status;
  if (status < 200 || status > 299) throw readError(status, text.slice(0, 6000), { message: e?.message ?? (typeof e === 'string' ? e : null) ?? j?.message ?? j?.detail, after: r.headers.get('retry-after'), name, image });
  return j;
}
/** The answer and how many tokens it took. */
async function chat(a, { system, turns, jpeg, schema, limit, effort: how = 'medium', most = 16000 }) {
  const native = a.id === 'claude', name = titleOf(a);
  const messages = turns.map((t, i) => ({
    role: t.user ? 'user' : 'assistant',
    content: jpeg && i === turns.length - 1 ? [{ type: 'text', text: t.text }, native ? { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: jpeg } } : { type: 'image_url', image_url: { url: 'data:image/jpeg;base64,' + jpeg } }] : t.text,
  }));
  let body;
  if (native) {
    const effort = /-5(-|$)|opus-4-[5-8]|sonnet-4-6/.test(a.model) && !a.model.includes('haiku-4'), out = { ...(effort && { effort: how }), ...(schema && { format: { type: 'json_schema', schema } }) };
    body = { model: a.model, max_tokens: most, messages, ...(system && { system }), ...(Object.keys(out).length && { output_config: out }), ...(/opus-5|fable-5|sonnet-5-[56]/.test(a.model) && { fallbacks: 'default' }) };
  } else body = { model: a.model, messages: system ? [{ role: 'system', content: system }, ...messages] : messages };
  const j = await call(a, native ? '/messages' : '/chat/completions', body, { image: !!jpeg, limit });
  let text, stop;
  const join = c => (typeof c === 'string' ? c : (c ?? []).filter(b => b.type === 'text').map(b => b.text).join(''));
  if (native) { stop = j.stop_reason; text = join(j.content); if (stop === 'schema_enforcement_failed') throw new AIError('cut', name); }
  else { const c = j.choices?.[0]; stop = c?.finish_reason; text = join(c?.message?.content).replace(/<think>[\s\S]*?<\/think>/g, ''); if (!text && c?.message?.refusal) stop = 'refusal'; }
  if (stop === 'refusal' || stop === 'content_filter') throw new AIError('refuse', name);
  if (!text.trim()) throw new AIError('cut', name);
  const u = j.usage ?? {};
  return { text: text.trim(), tokens: u.total_tokens ?? (((u.input_tokens ?? 0) + (u.cache_read_input_tokens ?? 0) + (u.cache_creation_input_tokens ?? 0) + (u.output_tokens ?? 0)) || null) };
}
const json = (t, a) => { try { return JSON.parse(t.slice(t.indexOf('{'), t.lastIndexOf('}') + 1)); } catch { throw new AIError('cut', titleOf(a)); } };

export const AI = {
  /** Chat models, newest first, and the one to start with. */
  async models(a) {
    const j = await call(a, a.id === 'claude' ? '/models?limit=1000' : '/models', null, { limit: 20000 }), list = Array.isArray(j) ? j : j.data ?? j.models ?? [];
    const ids = [...new Map(list.map(m => [String(m.id ?? m.name ?? '').replace(/^models\//, ''), +m.created || 0])).entries()].filter(([id]) => id && !SKIP.test(id)).sort((x, y) => y[1] - x[1] || newer(x[0], y[0])).map(x => x[0]);
    const p = provider(a.id)?.prefer, best = p ? ids.filter(id => new RegExp(p).test(id)).sort(newer)[0] : null;
    return { list: ids, best: best ?? ids[0] ?? null };
  },
  test: a => chat(a, { turns: [{ user: true, text: 'Reply with one word: ok' }], limit: 45000 }),
/** A question with only the references that fit it, never the whole diary or all the recipes. */
  coach: (a, facts, turns) => chat(a, { turns, system: ASK.chat + '\n\n' + facts, effort: 'low', most: 4000 }),
  /** A recipe the app does not have, or a change to one it just wrote. Nothing is saved here. */
  async recipe(a, q, env, from) {
    const { text, tokens } = await chat(a, { turns: [{ user: true, text: from ? `عدّل هذي الوصفة حسب الطلب وأرجعها كاملة\n${Ask.plain(from)}\n\nالطلب: ${q}` : q }], system: Ask.prompt(env), schema: Ask.schema(env) });
    const d = json(text, a), made = (Array.isArray(d.recipes) ? d.recipes : d.name ? [d] : []).slice(0, 3).map(r => Ask.read(r, env)).filter(Boolean);
    if (!made.length && (!d.reply || d.recipes?.length)) throw new AIError('cut', titleOf(a));
    return { text: undotted(String(d.reply ?? '')).slice(0, 400), made, tokens };
  },
  /** A photo of a plate, or of a product's nutrition label: its foods, and what it shows for when there is no food in it. */
  async photo(a, jpeg, { label, hint }) {
    const num = { type: 'number' }, keys = ['name', 'grams', 'calories', 'protein', 'carbs', 'fat'], lang = Lang.en ? 'الإنجليزية' : 'العربية';
    const item = { type: 'object', additionalProperties: false, properties: Object.fromEntries(keys.map(k => [k, k === 'name' ? { type: 'string' } : num])), required: keys };
    const schema = { type: 'object', additionalProperties: false, properties: { items: { type: 'array', items: item }, seen: { type: 'string' } }, required: ['items', 'seen'] };
    const ask = (label
      ? `حدد الأطعمة: هذه صورة ملصق منتج غذائي. اقرأ جدول القيم الغذائية كما هو مكتوب وأرجع صنفًا واحدًا: اسم المنتج مع الشركة بـ${lang}، ووزن الكمية المأكولة بالغرام حسب ملاحظة المستخدم وإلا حصة واحدة كما في الملصق، ثم السعرات والبروتين والكربوهيدرات والدهون لهذا الوزن. لا تخمّن قيمة غير واضحة. إذا كان الجدول غير مقروء أرجع قائمة فارغة`
      : `حدد الأطعمة الظاهرة في الصورة. لكل صنف اكتب اسمه بـ${lang}، ووزنه التقريبي بالغرام كما يظهر، ثم السعرات والبروتين والكربوهيدرات والدهون لهذا الوزن كاملًا. إذا لم يوجد طعام أرجع قائمة فارغة`)
      + `. وفي seen اكتب بـ${lang} في كلمتين إلى خمس وش يظهر في الصورة`
      + (hint ? '\nملاحظة من المستخدم: ' + hint : '')
      + (a.id === 'claude' ? '' : '\nReply with JSON only, no other text: {"items":[{"name":"","grams":0,"calories":0,"protein":0,"carbs":0,"fat":0}],"seen":""}');
    const { items, seen } = json((await chat(a, { turns: [{ user: true, text: ask }], jpeg, schema })).text, a);
    if (!Array.isArray(items)) throw new AIError('cut', titleOf(a));
    const n = v => Math.max(0, +v || 0);
    const foods = items.filter(i => n(i?.grams) > 0 && String(i.name ?? '').trim()).map(i => per100g({ id: 'ai:' + newID(), name: String(i.name).trim(), nutrients: scale(macros4(n(i.calories), n(i.carbs), n(i.fat), n(i.protein)), 100 / n(i.grams)), serving: 'الكمية المقدرة', grams: n(i.grams), source: 'ai' }));
    return { foods, seen: undotted(String(seen ?? '').split(/\s+/).filter(Boolean).join(' ').slice(0, 60)) };
  },
};
