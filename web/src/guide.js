// The one-time Shortcut that brings steps from Health, one screen a step. App/Sources/Guide.swift shows the same pictures.
import { html, useState, Icon, Round, Btn, Form, Section, Line, Act, Go, Page, ask, cx, buzz } from './ui.js';
import { L, Lang } from './core.js';
import { app, Cloud, Prefs } from './state.js';
import { AdvancedView } from './more.js';

/** The finished shortcut, shared by the project's owner: today's steps, added up and copied. */
export const READY = 'https://www.icloud.com/shortcuts/7f3ea9f2cfdc467f8d9fd8dd4b5e30ca';
const make = () => [
  { img: 'new', t: L('أنشئ اختصارًا جديدًا'), d: L('افتح تطبيق الاختصارات Shortcuts، واضغط علامة الزائد فوق.'), open: true },
  { img: 'find', t: L('أضف البحث في صحتي'), d: L('اضغط خانة البحث تحت، واكتب هالكلمة، ثم اختر Find Health Samples.'), word: 'Health' },
  { img: 'today', t: L('حدّد خطوات اليوم'), d: L('خلّ Type على Steps. بعدها اضغط is in the last وغيّرها إلى is today. لا تضيف أي فلتر ثاني.') },
  { img: 'stats', t: L('أضف الجمع'), d: L('ارجع لخانة البحث تحت، واكتب هالكلمة، ثم اختر Calculate Statistics.'), word: 'Statistics' },
  { img: 'sum', t: L('خلّه يجمع الخطوات'), d: L('اضغط كلمة Average الزرقاء، واختر Sum.') }
];
const onHome = () => [
  { img: 'share', t: L('افتح قائمته'), d: L('في صفحة الاختصارات اضغط على اختصارك مطولًا، ثم اختر Share.') },
  { img: 'home', t: L('أضفه للشاشة الرئيسية'), d: L('انزل لآخر القائمة، واضغط Add to Home Screen، ثم Add.') },
  { img: 'icons', t: L('حطه جنب لقمة'), d: L('اسحب أيقونته جنب أيقونة لقمة عشان تلقاه بسرعة. خلص التجهيز، وما تعيده مرة ثانية.') }];
const ready = () => [
  { icon: 'plus', t: L('أضف الاختصار'), d: L('اضغط الزر، وتنفتح صفحة الاختصار. اضغط Get Shortcut إذا طلع لك، ثم Add Shortcut، وارجع هنا.'), get: true },
  { img: 'card', t: L('شغّله مرة'), d: L('في تطبيق الاختصارات اضغط على بطاقته. أول مرة يطلب إذن صحتي، فاسمح له. إذا طلعت علامة صح فخطواتك انتسخت.') },
  ...onHome()];
const pasted = () => [...make(),
  { img: 'clip', t: L('أضف النسخ'), d: L('من خانة البحث اكتب هالكلمة، واختر Copy to Clipboard. انتبه، مو Get Clipboard.'), word: 'Clipboard' },
  { img: 'run', t: L('جرّبه مرة'), d: L('اضغط زر التشغيل تحت. أول مرة يطلب إذن صحتي، فاسمح له. لازم يطلع لك عدد خطواتك اليوم.') },
  { img: 'name', t: L('سمّه'), d: L('اضغط الاسم فوق، ثم Rename، واكتب هالاسم. بعدها ارجع بالسهم.'), word: 'Steps To Luqma' },
  ...onHome()];
const sent = () => [...make(),
  { t: L('أضف إرسال الخطوات'), d: L('من خانة البحث اكتب هالكلمة، واختر Get Contents of URL. الصق رابطك مكان URL، وبعده مباشرة بدون مسافة أضف نتيجة Sum.'), word: 'Contents of URL', link: true },
  { img: 'name', t: L('سمّه'), d: L('اضغط الاسم فوق، ثم Rename، واكتب هالاسم. بعدها ارجع بالسهم.'), word: 'Steps To Luqma' },
  { img: 'auto', t: L('افتح الأتمتة'), d: L('اضغط Automation تحت، ثم علامة الزائد فوق.') },
  { img: 'autoapp', t: L('اختر App'), d: L('انزل في القائمة واضغط App.') },
  { img: 'autowhen', t: L('حدّد متى يشتغل'), d: L('اضغط Choose واختر تطبيقًا تفتحه كل يوم مثل واتساب. خلّ Is Opened وRun Immediately مختارين، ثم Next.') },
  { icon: 'check', t: L('اختر اختصارك'), d: L('اضغط Steps To Luqma من القائمة. خلص التجهيز، وتوصل خطواتك لحالها.') }];

const LISTS = { ready, pasted, sent };

const copy = async (text, said) => { buzz(10); try { await navigator.clipboard.writeText(text); app.show(said); } catch { ask({ title: said, input: text, cancel: null }); } };

/** The place is kept, since iOS may reload the page while the user is in Shortcuts. */
function ShortcutSteps({ nav, id }) {
  const list = LISTS[id](), [i, set] = useState(Math.min(Prefs.get('guide.' + id) ?? 0, list.length - 1)), [back, setBack] = useState(false), s = list[i], last = i === list.length - 1;
  const go = n => { buzz(8); setBack(n < i); set(n); Prefs.set('guide.' + id, n); };
  const done = () => { Prefs.set('guide.' + id, 0); if (id !== 'sent') Prefs.set('pasteSteps', true); app.show(L('الاختصار جاهز')); nav.close(); };
  return html`<${Page} t=${L('الخطوة %@ من %@', i + 1, list.length)} nav=${nav} foot=${html`<div class="gnav">${i > 0 && html`<${Btn} cls="soft" onClick=${() => go(i - 1)}>${L('السابق')}<//>`}<${Btn} onClick=${() => (last ? done() : go(i + 1))}>${last ? L('خلصت') : L('التالي')}<//></div>`}>
    <div class="gbar" role="progressbar" aria-valuenow=${i + 1} aria-valuemin="1" aria-valuemax=${list.length}>${list.map((_, k) => html`<i class=${k <= i ? 'on' : ''}></i>`)}</div>
    <div class=${cx('gstep', back && 'back')} key=${i}>
      ${s.img ? html`<figure class=${cx('gshot', s.img)}><img src=${`/guide/${s.img}.webp`} alt=${s.t} /></figure>` : html`<figure class="gshot none"><${Round} n=${s.icon ?? 'link'} s=${92} /></figure>`}
      <h2>${s.t}</h2><p>${s.d}</p>
      ${s.word && html`<button class="gword" onClick=${() => copy(s.word, L('انتسخت الكلمة'))}><b dir="ltr">${s.word}</b><span><${Icon} n="copy" s=${18} />${L('نسخ')}</span></button>`}
      ${s.link && html`<${Btn} cls="soft" icon="copy" onClick=${() => copy(Cloud.steps, L('انتسخ الرابط'))}>${L('انسخ رابطك')}<//><p class="mute s">${L('الرابط سري مثل كلمة المرور، فلا ترسله ولا تصوره.')}</p>`}
      ${s.get && html`<a class="btn primary" href=${READY} target="_blank" rel="noopener"><${Icon} n="link" s=${20} /><span>${L('افتح الاختصار الجاهز')}</span></a><p class="mute s">${L('وش يسوي؟ يقرأ خطوات اليوم من صحتي، ويجمعها، وينسخ الرقم. ما يرسل شي لأي مكان، وتقدر تشوف أوامره قبل ما تضيفه.')}</p>`}
      ${s.open && html`<a class="btn soft" href="shortcuts://create-shortcut"><${Icon} n="link" s=${20} /><span>${L('افتح تطبيق الاختصارات')}</span></a>`}
    </div><//>`;
}

const Tip = ({ n, img, t, d }) => html`<div class="gtip"><div class="row"><span class="stepno">${n}</span><span class="grow"><b>${t}</b><span class="mute s">${d}</span></span></div>${img && html`<img src=${`/guide/${img}.webp`} alt="" loading="lazy" />`}</div>`;
const Fix = ({ q, a }) => html`<details class="gfix"><summary><span class="grow">${q}</span><${Icon} n="caret-down" s=${15} /></summary><p>${a}</p></details>`;

/** The iPhone's Shortcuts app is the one way a web page gets anything from Health: copied, or sent to the user's own server. */
export function HealthGuide({ nav }) {
  const linked = !!Cloud.link, id = linked ? 'sent' : 'ready', at = Prefs.get('guide.' + id) ?? 0, n = LISTS[id]().length;
  return html`<${Page} t=${L('الخطوات من صحتي')} nav=${nav}><${Form}>
    <div class="ghero"><img src="/guide/icons.webp" alt="" /><h2>${linked ? L('خطواتك توصل لحالها') : L('خطواتك من صحتي إلى لقمة')}</h2>
      <p>${linked ? L('اختصار يرسل خطوات اليوم لسيرفرك كل ما فتحت تطبيقًا تختاره.') : L('المتصفح ما يقدر يقرأ صحتي. فتضيف اختصارًا جاهزًا ينسخ خطواتك، ولقمة تلصقها.')}</p>
      <${Btn} onClick=${() => nav.page(ShortcutSteps, { id })}>${at > 0 ? L('كمّل من الخطوة %@', at + 1) : L('ابدأ التجهيز')}<//><p class="mute s">${L('مرة وحدة فقط، %@ خطوات بالصور', n)}</p>
      ${!linked && html`<button class="gown" onClick=${() => nav.page(ShortcutSteps, { id: 'pasted' })}>${L('أو سوّه بنفسك خطوة خطوة')}</button>`}</div>
    ${linked ? html`<${Section} t=${L('بعد التجهيز')}><${Line} a=${L('كل يوم')} sub=${L('ما تسوي شي. افتح لقمة ومعك إنترنت وتلقى خطواتك محدّثة.')} /><${Line} a=${L('متى تتحدث')} sub=${L('كل ما فتحت التطبيق اللي اخترته، مثل واتساب.')} /><//>`
      : html`<${Section} t=${L('كل ما تبي تحدّث خطواتك')} foot=${L('Paste إذن من الآيفون يطلع كل مرة، ولقمة ما تقدر تلغيه.')}>
        <${Tip} n="1" img="icons" t=${L('اضغط الاختصار')} d=${L('ينسخ عدد خطواتك لين هاللحظة.')} />
        <${Tip} n="2" t=${L('افتح لقمة واضغط تحديث')} d=${L('الزر في بطاقة الخطوات في صفحة اليوم، ويظهر بعد ما تخلص التجهيز.')} />
        <${Tip} n="3" img=${'paste-' + (Lang.en ? 'en' : 'ar')} t=${L('اضغط Paste')} d=${L('تطلع فقاعة صغيرة تحت الزر، وبعدها يتحدث الرقم.')} /><//>
      <${Section} t=${L('متى تحدّث؟')}>
        <${Line} a=${L('الرقم ما يتغير لحاله')} sub=${L('كل تحديث ياخذ خطواتك لين لحظة النسخ. مشيت بعدها؟ انسخ وحدّث مرة ثانية.')} />
        <${Line} a=${L('كرره براحتك')} sub=${L('التحديث يبدّل رقم اليوم، وما يجمع عليه.')} />
        <${Line} a=${L('أفضل وقت قبل النوم')} sub=${L('الاختصار يقرأ خطوات اليوم فقط، وبعد منتصف الليل يبدأ من الصفر.')} />
        <${Line} a=${L('نسيت يومًا؟')} sub=${L('افتح ذاك اليوم من صفحة اليوم، واكتب الرقم بيدك في بطاقة الخطوات.')} /><//>`}
    <${Section} t=${L('لو ما ضبط')}>
      <${Fix} q=${L('الرقم صفر أو ما طلع شي')} a=${L('افتح إعدادات الآيفون، ثم الخصوصية والأمن، ثم صحتي، ثم الاختصارات، وفعّل الخطوات.')} />
      <${Fix} q=${L('الرقم أكبر من خطواتي')} a=${L('تأكد إن Start Date على is today. وإذا تلبس ساعة، اضغط Add Filter واختر Source ثم ساعتك، عشان ما تنحسب الخطوات مرتين.')} />
      ${!linked && html`<${Fix} q=${L('لقمة تقول ما لقينا عدد خطوات')} a=${L('شغّل الاختصار أول، ثم ارجع واضغط تحديث على طول. إذا نسخت شي ثاني بعده يضيع الرقم.')} /><${Fix} q=${L('ما ضغطت Paste واختفت')} a=${L('اضغط تحديث مرة ثانية، أو اكتب الرقم بيدك في صفحة الخطوات.')} />`}
      <${Fix} q=${L('جوالي بالعربي')} a=${L('الصور من آيفون لغته الإنجليزية. تلقى نفس الأزرار في نفس الأماكن بأسمائها العربية، فابحث عن الكلمة بالعربي.')} /><//>
    ${!linked && html`<${Section} t=${L('تبيها بدون ولا ضغطة؟')} foot=${L('خيار متقدم: تسوي سيرفرك الخاص على Cloudflare، والاختصار يرسل له الخطوات لحاله.')}><${Go} a=${L('إعدادات متقدمة')} icon="link" on=${() => nav.sheet(AdvancedView)} /><//>`}<//><//>`;
}
