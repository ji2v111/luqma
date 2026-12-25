<div dir="rtl">

# <img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="44" align="center" alt=""> لقمة

يوميات أكل وماء وتمارين ووزن بالعربي والإنجليزي. نسختان بنفس التصميم والوظائف: **تطبيق آيفون** بـ Swift وSwiftUI، و**تطبيق ويب** يتثبت على أي جهاز ويشتغل كاملًا بدون إنترنت. بياناتك في جهازك، والتسجيل ما يحتاج حساب.

![اليوم والعادات والبحث وتفاصيل الصنف](docs/images/app-main.jpg)

> **حالة المشروع:** نسخة الويب جاهزة ومختبرة في متصفح Chromium. تطبيق الآيفون ينبني على ماك، وتشغيله على محاكي iOS جزء من اختبارات كل رفع. ما تجرب بعد على جوال فعلي. الصور هنا لقطات حقيقية من نسخة الويب ببيانات تجريبية.

## المحتويات

[الصور](#الصور) · [الوظائف](#الوظائف) · [التشغيل والتركيب](#التشغيل-والتركيب) · [الأوفلاين والمزامنة](#الأوفلاين-والمزامنة) · [الخصوصية](#الخصوصية) · [البنية](#البنية) · [البناء والاختبار](#البناء-والاختبار) · [مصادر البيانات والرخص](#مصادر-البيانات-والرخص)

## الصور

### التقدم والمدرب والماء والكونيكتور
![التقدم والمدرب والماء والإعدادات المتقدمة](docs/images/app-more.jpg)

### الوضع الداكن
![الوضع الداكن](docs/images/app-dark.jpg)

### الإنجليزية
![الواجهة الإنجليزية](docs/images/app-english.jpg)

## الوظائف

| القسم | وش فيه |
|---|---|
| **تسجيل الأكل** | بحث في 133 ألف صنف داخل الجهاز (منها 922 صنفًا وطبقًا بأسماء عربية محددة)، باركود، كتابة أو صوت ("بيضتين و100 جرام رز")، تصوير الوجبة أو ملصق المنتج، إضافة سريعة |
| **اليوميات** | 4 إلى 6 وجبات، نسخ بين الأيام، حفظ كوجبة، ملاحظات، إكمال اليوم مع توقع الوزن |
| **الأهداف** | حساب السعرات من بياناتك، ماكروز، هدف لكل يوم ولكل وجبة، 16 عنصرًا غذائيًا |
| **الوصفات والخطة** | وصفاتك، استيراد وصفة، خطة 7 أيام على هدفك، قائمة مقاضي |
| **العادات** | ماء، خطوات، كارديو ومقاومة وجداول، صيام متقطع، متابعة GLP-1 |
| **التقدم** | وزن وقياسات وصور، رسوم وتقرير أسبوعي، تصدير CSV ونسخة احتياطية تنفتح في النسختين |
| **المدرب** | تحليل أسبوعك واقتراح وجبة بدون إنترنت، وسؤال حر بمفتاح Claude (اختياري) |
| **كونيكتور Claude** | Claude يقرأ يومك ويسجل لك ويقرأ صور المنتجات ويرجع الكميات. من الإعدادات ← إعدادات متقدمة |

| الفرق | آيفون | ويب |
|---|---|---|
| الخطوات | من الجوال تلقائيًا | تكتبها |
| تقدير وجبة من صورة | داخل الجوال، أو Claude أدق | يحتاج ربط Claude |
| التذكيرات | إشعارات | تنضاف لتقويمك |
| استيراد وصفة من رابط | نعم | أغلب المواقع تمنعه، فتلصق المكونات |

ترتيب الوظائف مبني على [دراسة لتطبيق MyFitnessPal](docs/REVERSE-ENGINEERING.md)، وفيها المصادر ودرجة الثقة في كل معلومة. ما نقلنا منه كودًا ولا تصميمًا ولا بيانات.

**اللي مو موجود:** المجتمع والأصدقاء، ربط الأجهزة والساعات، توصيل المقاضي، وتطبيق الساعة والودجت.

## التشغيل والتركيب

- **نسخة الويب والكونيكتور:** [النشر على Cloudflare](docs/DEPLOY-CLOUDFLARE.md) من المتصفح بدون أوامر.
- **تطبيق الآيفون من ويندوز:** [خطوات AltStore](docs/INSTALL-WINDOWS.md). مع حساب Apple المجاني يحتاج تجديدًا كل 7 أيام، والحساب المدفوع (99 دولار في السنة) مدته سنة.

## الأوفلاين والمزامنة

```mermaid
flowchart LR
  A[تسجيل في التطبيق] --> B[(بيانات جهازك)]
  B --> C[قائمة انتظار]
  C -->|لما يتوفر إنترنت| D[سيرفرك: آخر 7 أيام]
  D --> E[كونيكتور Claude]
  E -->|تسجيل جديد| D
  D --> B
```

- كل شاشة تقرأ من الجوال مباشرة، وما تنتظر الشبكة.
- إذا تعدّل نفس السجل في الجوال وعلى السيرفر، نسخة الجوال هي اللي تبقى.
- نسخة الويب تنزّل كل ملفاتها (18 ميجا) أول مرة، وبعدها تفتح وتبحث وتقرأ الباركود المحفوظ بدون إنترنت.
- اللي يحتاج إنترنت: المزامنة، البحث في Open Food Facts، استيراد وصفة من رابط، والمزايا اللي تستخدم Claude. وتحويل الصوت إلى نص قد يمر على خوادم Apple أو صانع المتصفح.

## الخصوصية

- ما فيه إعلانات ولا أدوات تتبع.
- السيرفر اختياري ولك أنت. الصور تنحذف منه أول ما تنقرا أو بعد 24 ساعة، والباقي بعد 7 أيام. [التفاصيل](docs/DEPLOY-CLOUDFLARE.md#وش-يتخزن-في-السيرفر-وكم-يبقى)
- مفتاح Claude (إذا أضفته) ينحفظ في Keychain على الآيفون وفي المتصفح على الويب، وما ينرسل إلا إلى Anthropic.
- على الآيفون صورة الوجبة تتحلل في الجوال. ما تنرسل لـ Claude إلا لما تطلب.
- صور التقدم تبقى في الجوال وما تدخل في النسخة الاحتياطية.

## البنية

| المجلد | المحتوى |
|---|---|
| `Packages/LuqmaCore` | المنطق كله: الحسابات، التخزين، المزامنة، البحث، فهم الجمل، المخطط، المدرب |
| `App` | واجهة SwiftUI، الخط، النصوص الإنجليزية، وقاعدة الأغذية |
| `web` | تطبيق الويب: `src` الكود، `build.js` البناء، `test` اختبارات المتصفح |
| `server` | المزامنة وكونيكتور Claude على Cloudflare Workers وD1 |
| `UITests` | اختبارات تفتح الشاشات وتصورها |
| `Tools` | سكربت بناء قاعدة الأغذية وقيم الأطباق |
| `design` | التصميم المعتمد: `node design/shoot.js` يعيد رسم اللوحات (يحتاج Playwright) |
| `docs` | الدراسة وطريقة التركيب والصور |

التقنيات: Swift، SwiftUI، Swift Charts، Vision، Speech، Core Motion، وSQLite مع بحث نصي FTS5، بدون مكتبات خارجية. الويب: JavaScript بدون أداة تجميع، Preact وhtm، ZXing لقراءة الباركود، IndexedDB وService Worker.

## البناء والاختبار

كل رفع على `main` يشغّل [GitHub Actions](.github/workflows/build.yml): اختبارات السيرفر والويب، ثم على ماك اختبارات المنطق، بناء `Luqma.ipa` بدون توقيع، ثم اختبارات الواجهة مع لقطات الشاشات.

الويب والسيرفر (Node 22 أو أحدث):

```sh
npm ci
npm run dev
npm test
```

تطبيق الآيفون على ماك مع Xcode:

```sh
brew install xcodegen
xcodegen generate
open Luqma.xcodeproj
```

اختبارات المنطق على ماك أو لينكس (لينكس يحتاج `libsqlite3-dev`):

```sh
swift test --package-path Packages/LuqmaCore
```

## مصادر البيانات والرخص

- [USDA FoodData Central](https://fdc.nal.usda.gov): ملكية عامة.
- [Open Food Facts](https://openfoodfacts.org): رخصة [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). قاعدة `foods.sqlite` مشتقة منها ومتاحة بنفس الرخصة.
- أطباق `Tools/dishes_estimated.tsv` قيمها **تقديرية** من وصفات شائعة، مو قياسات مختبر.
- مكتبات الويب: [Preact](https://preactjs.com) (MIT)، [htm](https://github.com/developit/htm) (Apache-2.0)، [zxing-wasm](https://github.com/Sec-ant/zxing-wasm) (MIT). [النصوص الكاملة](web/public/licenses.txt).
- خط [Alexandria](https://fonts.google.com/specimen/Alexandria): رخصة [OFL](App/Resources/Fonts/OFL.txt).
- أيقونات التصميم من [Phosphor](https://phosphoricons.com): رخصة [MIT](design/PHOSPHOR-LICENSE.txt).

الأرقام للمتابعة العامة وليست نصيحة طبية. لقمة مشروع شخصي مستقل، وما له علاقة بشركة MyFitnessPal.

</div>

---

**English:** Luqma is an offline-first food diary in Arabic and English: a native SwiftUI iPhone app, and an installable web app with the same design that works fully offline. An optional Cloudflare Worker connects it to Claude over MCP; it keeps records for 7 days and photos for 24 hours at most. The images are the running web app with sample data. The iPhone app builds in CI and is exercised on the simulator on every push; it has not been tried on a physical device yet. See [deploying on Cloudflare](docs/DEPLOY-CLOUDFLARE.md) and [installing from Windows](docs/INSTALL-WINDOWS.md) (Arabic).
