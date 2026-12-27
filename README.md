<a id="arabic"></a>

**العربية** · [English](#english)

<div dir="rtl">

# <img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="44" align="center" alt=""> لقمة

يوميات أكل وماء وتمارين ووزن بالعربي والإنجليزي. نسختان بنفس التصميم والوظائف: **تطبيق آيفون** بـ Swift وSwiftUI، و**تطبيق ويب** يتثبت على أي جهاز ويشتغل كاملًا بدون إنترنت. يومياتك في جهازك، والتسجيل ما يحتاج حساب

**[افتح لقمة الآن](https://luqma-71e.pages.dev)** · [اسأل المدرب](docs/COACH.md) · [ثبّتها على جهازك](docs/INSTALL-WINDOWS.md) · [خطواتك من صحتي](docs/STEPS-SHORTCUT.md) · [اربطها مع Claude](docs/DEPLOY-CLOUDFLARE.md)

![اليوم وإضافة الفطور والبحث وتفاصيل الصنف](docs/images/ar-log.jpg)

> **حالة المشروع:** نسخة الويب جاهزة ومختبرة في متصفح Chromium. تطبيق الآيفون ينبني على ماك، وتشغيله على محاكي iOS جزء من اختبارات كل رفع. ما تجرب بعد على جوال فعلي. الصور هنا لقطات حقيقية من نسخة الويب ببيانات تجريبية

## المحتويات

[الصور](#الصور) · [الوظائف](#الوظائف) · [التشغيل والتركيب](#التشغيل-والتركيب) · [الأوفلاين والمزامنة](#الأوفلاين-والمزامنة) · [الخصوصية](#الخصوصية) · [الهوية](#الهوية) · [البنية](#البنية) · [البناء والاختبار](#البناء-والاختبار) · [مصادر البيانات والرخص](#مصادر-البيانات-والرخص)

## الصور

### اسأل المدرب
اكتب له بكلامك: يسجل لك، ويختار عشاك من الباقي في يومك، ويكتب لك وصفة كاملة تراجعها وتضيفها. [وش تقول له وكيف يشتغل](docs/COACH.md)

![أمثلة على محادثات مع المدرب](docs/images/ar-chat.jpg)

### الوصفات: الخطة، الوصفة المختصرة، والوصفة بالتفصيل
![الوصفات](docs/images/ar-recipes.jpg)

### المتابعة: الوجبات والعادات، التقدم، المدرب، والأهداف
![المتابعة](docs/images/ar-follow.jpg)

### الوضع الداكن
![الوضع الداكن](docs/images/ar-dark.jpg)

## الوظائف

| القسم | وش فيه |
|---|---|
| **تسجيل الأكل** | بحث في 133 ألف صنف داخل الجهاز (منها 1795 طبقًا وصنفًا بأسماء عربية محددة من 44 مطبخًا)، باركود، كتابة أو صوت ("بيضتين و100 جرام رز") مع تصحيح أسماء الأكل («كبسه دجاد» تنفهم كبسة دجاج)، اقتراحات تناسب الوجبة، تصوير الوجبة أو ملصق المنتج، لصق الصور ورقم الباركود مع رد فوري إنها مقبولة أو لا وليه وكيف تصلحها، إضافة سريعة |
| **اليوميات** | 4 إلى 6 وجبات، نقل الأصناف بين الوجبات ونسخها بين الأيام وحفظها كوجبة، تراجع عن الحذف، ملاحظات، إكمال اليوم مع توقع الوزن |
| **الأهداف** | حساب السعرات من بياناتك ثم تصحيحها كل أسبوع من سجلك ووزنك، بروتين حسب الوزن مع تمارين المقاومة، توقع وزن يراعي بطء النزول، ماكروز، هدف لكل يوم ولكل وجبة، 16 عنصرًا غذائيًا |
| **الوصفات والخطة** | صفحة مفضلة فوق الوصفات، أكثر من 3,150 وصفة بوصف مختصر وصفحة تفصيلية ووضع طبخ خطوة خطوة، المقادير لشخص واحد وتكبّرها، وتحدد كم أكلت منها. وصفاتك واستيراد وصفة، ووصفات يكتبها لك المدرب وتوصلك من ناس غيرك. **خطة على اختياراتك:** أي وجبات تاكل وكم سناك وحجم كل وجبة، وش تشيل من أكلك (كل اللحوم، البصل، المكسرات أو أي مكوّن)، من أي مطابخ، وقت الطبخ، وعدد الأيام من يوم إلى 14، والسعرات والبروتين تتوزع على وجباتك بنسبة معتادة. تبدّل أي وصفة أو تضيف غيرها، وتنسخ المقاضي بضغطة |
| **العادات** | ماء، خطوات، كارديو ومقاومة، جداول تمارين تعدلها وترتبها وتسجلها بضغطة، صيام متقطع، متابعة GLP-1 |
| **التقدم** | وزن وقياسات وصور، رسوم وتقرير أسبوعي، تصدير CSV ونسخة احتياطية تنفتح في النسختين، وحذف نهائي لبياناتك من الجهاز |
| **[المدرب](docs/COACH.md)** | شات يسجل لك أكلك وماءك ووزنك من كلامك ويجاوب عن السعرات بدون إنترنت، ويحلل أسبوعك. ومع مفتاحك من أي مزود ذكاء اصطناعي (Claude وChatGPT وGemini وغيرها، اختياري) يجاوب على أي سؤال ويكتب وصفات تراجعها قبل ما تنضاف |
| **موصل Claude** | Claude يقرأ يومك ويسجل لك ويقرأ صور المنتجات ويرجع الكميات. من الإعدادات ← إعدادات متقدمة |

| الفرق | آيفون | ويب |
|---|---|---|
| الخطوات | من الجوال تلقائيًا، وخطوات الساعة من «صحتي» باختصار iOS يشتغل عند فتح لقمة | اختصار iOS ينسخها من «صحتي» وتحدّثها بضغطة، أو توصل لحالها إذا ربطت سيرفرك |
| تقدير وجبة من صورة | داخل الجوال، أو مزود ذكاء اصطناعي أدق | يحتاج مزود ذكاء اصطناعي أو ربط Claude |
| التذكيرات | إشعارات | تنضاف لتقويمك |
| استيراد وصفة من رابط | نعم | أغلب المواقع تمنعه، فتلصق المكونات |

**اللي مو موجود:** الأصدقاء والمنشورات، ربط الأجهزة والساعات، توصيل المقاضي، وتطبيق الساعة والودجت

## التشغيل والتركيب

- **نسخة الويب:** افتح [لقمة](https://luqma-71e.pages.dev) و[أضفها لشاشتك الرئيسية](docs/INSTALL-WINDOWS.md#1-نسخة-الويب). بدون حساب ولا سيرفر
- **الخطوات من «صحتي»:** [اختصار جاهز](docs/STEPS-SHORTCUT.md) تضيفه مرة وحدة، والشرح بالصور
- **موصل Claude (اختياري):** [سو سيرفرك الخاص على Cloudflare](docs/DEPLOY-CLOUDFLARE.md)، خطوات بالصور وبدون أوامر
- **تطبيق الآيفون من ويندوز:** [خطوات AltStore](docs/INSTALL-WINDOWS.md#2-تطبيق-الآيفون-من-ويندوز-عن-طريق-altstore). مع حساب Apple المجاني يحتاج تجديدًا كل 7 أيام، والحساب المدفوع (99 دولار في السنة) مدته سنة

## الأوفلاين والمزامنة

```mermaid
flowchart LR
  A[تسجيل في التطبيق] --> B[(بيانات جهازك)]
  B --> C[قائمة انتظار]
  C -->|لما يتوفر إنترنت| D[سيرفرك: آخر 7 أيام]
  D --> E[موصل Claude]
  E -->|تسجيل جديد| D
  D --> B
```

- كل شاشة تقرأ من الجوال مباشرة، وما تنتظر الشبكة
- إذا تعدّل نفس السجل في الجوال وعلى السيرفر، نسخة الجوال هي اللي تبقى
- نسخة الويب تنزّل كل ملفاتها (18 ميجا) أول مرة، وبعدها تفتح وتبحث وتقرأ الباركود المحفوظ بدون إنترنت
- اللي يحتاج إنترنت: المزامنة، البحث في Open Food Facts، استيراد وصفة من رابط، والمزايا اللي تستخدم الذكاء الاصطناعي. وتحويل الصوت إلى نص يصير داخل الآيفون إذا كان يدعمه، وفي الويب قد يمر على خوادم صانع المتصفح

## الخصوصية

- ما فيه إعلانات ولا أدوات تتبع
- السيرفر اختياري، وكل شخص يسوي سيرفره بنفسه. الصور تنحذف منه أول ما تنقرا أو بعد 24 ساعة، والباقي بعد 7 أيام. [التفاصيل](docs/DEPLOY-CLOUDFLARE.md#وش-يتخزن-في-السيرفر-وكم-يبقى)
- مفاتيح الذكاء الاصطناعي (إذا أضفتها) تنحفظ في Keychain على الآيفون وفي المتصفح على الويب، وكل مفتاح ما ينرسل إلا لمزوده، وما يدخل في النسخة الاحتياطية
- على الآيفون صورة الوجبة تتحلل في الجوال. ما تنرسل لمزود أو لـ Claude إلا لما تطلب
- صور التقدم تبقى في جهازك، وتدخل في ملف النسخة الاحتياطية اللي تحفظه أنت

- **وصفات الناس:** الوصفة اللي يكتبها المدرب وتراجعها وتضيفها تنرسل لحالها لغيرك: اسمها ومقاديرها وخطواتها فقط. ما ينرسل اسمك ولا أي شي من يومياتك، والوصفات اللي تكتبها بنفسك ما تنرسل. للحد اليومي يُحفظ رمز مشفّر من عنوان الشبكة ومعرّف عشوائي، وينحذف اليوم اللي بعده. توقف المشاركة من الإعدادات ← وصفات الناس

## الهوية

![شعار لقمة](brand/social/link-preview.jpg)

الشعار والألوان والخط والحركة وطريقة الكتابة موثقة في **[دليل الهوية (PDF)](brand/guide/Luqma-Brand-Guide.ar.pdf)**، والملفات الجاهزة في [مجلد `brand`](brand/README.md). ألوان الآيفون والويب والشعار مصدرها ملف واحد، [`brand/tokens.json`](brand/tokens.json)، ومع كل تغيير في الكود يتأكد فحص آلي أنها متطابقة

## البنية

| المجلد | المحتوى |
|---|---|
| `Packages/LuqmaCore` | المنطق كله: الحسابات، التخزين، المزامنة، البحث، فهم الجمل، المخطط، المدرب |
| `App` | واجهة SwiftUI، الخط، النصوص الإنجليزية، وقاعدة الأغذية |
| `web` | تطبيق الويب: `src` الكود، `build.js` البناء، `test` اختبارات المتصفح |
| `server` | المزامنة وموصل Claude على Cloudflare Workers وD1 |
| `UITests` | اختبارات تفتح الشاشات وتصورها |
| `Tools` | سكربت بناء قاعدة الأغذية وقيم الأطباق |
| `brand` | الهوية: الدليل والشعار والأيقونات والألوان |
| `design` | التصميم المعتمد: `node design/shoot.js` يعيد رسم اللوحات (يحتاج Playwright) |
| `docs` | طريقة التركيب والنشر والصور |

التقنيات: Swift، SwiftUI، Swift Charts، Vision، Speech، Core Motion، وSQLite مع بحث نصي FTS5، بدون مكتبات خارجية. الويب: JavaScript بدون أداة تجميع، Preact وhtm، ZXing لقراءة الباركود، IndexedDB وService Worker

## البناء والاختبار

كل رفع على `main` يشغّل [GitHub Actions](.github/workflows/build.yml): اختبارات السيرفر والويب، ثم على ماك اختبارات المنطق، بناء `Luqma.ipa` بدون توقيع، ثم اختبارات الواجهة مع لقطات الشاشات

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

- [USDA FoodData Central](https://fdc.nal.usda.gov): ملكية عامة
- [Open Food Facts](https://openfoodfacts.org): رخصة [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). قاعدة `foods.sqlite` مشتقة منها ومتاحة بنفس الرخصة
- أطباق `Tools/dishes_estimated.tsv` و`Tools/dishes_world.tsv` قيمها **تقديرية** من وصفات شائعة، مو قياسات مختبر
- مكتبات الويب: [Preact](https://preactjs.com) (MIT)، [htm](https://github.com/developit/htm) (Apache-2.0)، [zxing-wasm](https://github.com/Sec-ant/zxing-wasm) (MIT). [النصوص الكاملة](web/public/licenses.txt)
- خط [Alexandria](https://fonts.google.com/specimen/Alexandria): رخصة [OFL](App/Resources/Fonts/OFL.txt)
- أيقونات التصميم من [Phosphor](https://phosphoricons.com): رخصة [MIT](design/PHOSPHOR-LICENSE.txt)

الأرقام للمتابعة العامة وليست نصيحة طبية. لقمة مشروع شخصي مستقل

</div>

---

<a id="english"></a>

[العربية](#arabic) · **English**

# <img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="44" align="center" alt=""> Luqma

A diary for food, water, exercise and weight, in Arabic and English. There are two versions with the same design and features: an **iPhone app** in Swift and SwiftUI, and a **web app** that installs on any device and works fully offline. Your diary stays on your device, and logging needs no account

**[Open Luqma now](https://luqma-71e.pages.dev)** · [Ask the coach](docs/COACH.en.md) · [Install it](docs/INSTALL-WINDOWS.en.md) · [Steps from Health](docs/STEPS-SHORTCUT.en.md) · [Connect it to Claude](docs/DEPLOY-CLOUDFLARE.en.md)

![Today, adding breakfast, search and food details](docs/images/en-log.jpg)

> **Project status:** the web app is ready and tested in Chromium. The iPhone app is built on a Mac, and every push runs it on the iOS simulator. It has not been tried on a physical iPhone yet. The images are real captures of the web app with sample data

## Contents

[Screenshots](#screenshots) · [Features](#features) · [Running and installing](#running-and-installing) · [Offline and sync](#offline-and-sync) · [Privacy](#privacy) · [Brand](#brand) · [Structure](#structure) · [Building and testing](#building-and-testing) · [Data sources and licences](#data-sources-and-licences)

## Screenshots

### Ask the coach
Write the way you talk: it logs for you, picks a dinner that fits the rest of your day, and writes full recipes that you check and add. [What to say and how it works](docs/COACH.en.md)

![Example chats with the coach](docs/images/en-chat.jpg)

### Recipes: plan, short recipe and full recipe
![Recipes](docs/images/en-recipes.jpg)

### Following up: meals and habits, progress, coach and goals
![Following up](docs/images/en-follow.jpg)

### Dark mode
![Dark mode](docs/images/en-dark.jpg)

## Features

| Area | What it does |
|---|---|
| **Logging food** | Search 133,000 foods on the device (1,795 of them dishes and foods with specific Arabic names, from 44 cuisines), barcodes, typing or voice ("two eggs and 100 g rice") with food names corrected when misheard or misspelt, suggestions that suit the meal, photos of a meal or a product label, pasting pictures and barcode numbers with an instant answer: accepted or not, why, and how to fix it, quick add |
| **Diary** | 4 to 6 meals, move foods between meals, copy them between days or save them as a meal, undo a deletion, notes, complete the day with a weight forecast |
| **Goals** | Calories worked out from your details, then corrected every week from your diary and weight; protein by body weight with resistance training; a forecast that allows for weight loss slowing down; macros; goals per day and per meal; 16 nutrients |
| **Recipes and plan** | A favourites page above the recipes. More than 3,150 recipes, each with a short description, a detailed page and a step-by-step cooking mode. Amounts start at one person and scale up, and you say how much of it you ate. Your own recipes and recipe import, recipes the coach writes for you, and ones it wrote for other people. **A plan built on your choices:** which meals you eat, how many snacks and how big each meal is, what to leave out (all meat, onion, nuts or any ingredient), which kitchens, cooking time, and 1 to 14 days, with calories and protein divided over your meals in the usual proportion. Swap or add any recipe, and copy the groceries in one tap |
| **Habits** | Water, steps, cardio and strength, routines you can edit, reorder and log with one tap, intermittent fasting, GLP-1 tracking |
| **Progress** | Weight, measurements and photos, charts and a weekly report, CSV export, a backup that opens in both versions, and permanent deletion of your data from the device |
| **[Coach](docs/COACH.en.md)** | A chat that logs food, water and weight from your own words, answers calorie questions offline and reads your week. With your own key from an AI provider (Claude, ChatGPT, Gemini and others, optional) it answers any question and writes recipes that you check before they are added |
| **Claude connector** | Claude reads your day, logs for you, reads product photos and returns the amounts. In Settings → Advanced settings |

| Difference | iPhone | Web |
|---|---|---|
| Steps | Read from the phone automatically; watch steps come from Health through an iOS shortcut that runs when Luqma opens | An iOS shortcut copies them from Health and one tap updates them, or they arrive by themselves if you linked your own server |
| Estimating a meal from a photo | On the phone, or with a more accurate AI provider | Needs an AI provider or the Claude connector |
| Reminders | Notifications | Added to your calendar |
| Importing a recipe from a link | Yes | Most sites block it, so you paste the ingredients |

**Not included:** friends and posts, linking devices and watches, grocery delivery, a watch app and widgets

## Running and installing

- **Web app:** open [Luqma](https://luqma-71e.pages.dev) and [add it to your home screen](docs/INSTALL-WINDOWS.en.md#1-the-web-app). No account and no server
- **Steps from Health:** [a ready-made shortcut](docs/STEPS-SHORTCUT.en.md) you add once, explained with pictures
- **Claude connector (optional):** [create your own server on Cloudflare](docs/DEPLOY-CLOUDFLARE.en.md), with pictures and no commands
- **iPhone app from Windows:** [AltStore steps](docs/INSTALL-WINDOWS.en.md#2-the-iphone-app-from-windows-through-altstore). A free Apple account needs renewing every 7 days; a paid one ($99 a year) lasts a year

## Offline and sync

```mermaid
flowchart LR
  A[Log in the app] --> B[(Data on your device)]
  B --> C[Queue]
  C -->|when online| D[Your server: last 7 days]
  D --> E[Claude connector]
  E -->|new entry| D
  D --> B
```

- Every screen reads from the device and never waits for the network
- If the same record changes on the device and on the server, the device's copy wins
- The web app downloads all its files (18 MB) the first time. After that it opens, searches and reads saved barcodes offline
- These need the internet: sync, searching Open Food Facts, importing a recipe from a link, and the AI features. Speech becomes text on the iPhone itself where it supports that; on the web it may pass through the browser maker's servers

## Privacy

- No ads and no trackers
- The server is optional, and each person runs their own. Photos are deleted from it once read or after 24 hours, and everything else after 7 days. [Details](docs/DEPLOY-CLOUDFLARE.en.md#what-the-server-keeps-and-for-how-long)
- AI keys, if you add any, are kept in the Keychain on iPhone and in the browser on the web. Each key is sent only to its own provider and is left out of backups
- On iPhone, a meal photo is analysed on the phone. It goes to a provider or to Claude only when you ask
- Progress photos stay on your device, and are included in the backup file you save yourself

- **Shared recipes:** a recipe the coach writes, once you have read and added it, is sent on its own for others to use: only its name, amounts and steps. Your name and your diary are never sent, and neither are recipes you write yourself. For the daily limit, a scrambled code made from the network address and a random identifier is kept, then deleted the next day. Turn sharing off in Settings → Recipes from people

## Brand

![Luqma logo](brand/social/link-preview.jpg)

The logo, colors, type, motion and writing style are documented in the **[brand guide (PDF)](brand/guide/Luqma-Brand-Guide.en.pdf)**, and the ready files are in the [`brand` folder](brand/README.md). The iPhone app, the web app and the logo take their colors from one file, [`brand/tokens.json`](brand/tokens.json), and an automatic check confirms they match on every code change

## Structure

| Folder | Contents |
|---|---|
| `Packages/LuqmaCore` | All the logic: calculations, storage, sync, search, phrase parsing, planner, coach |
| `App` | The SwiftUI interface, font, English texts and food database |
| `web` | The web app: `src` code, `build.js` build, `test` browser tests |
| `server` | Sync and the Claude connector on Cloudflare Workers and D1 |
| `UITests` | Tests that open the screens and photograph them |
| `Tools` | Scripts for the food database and dish values |
| `brand` | The brand: guide, logo, icons and colors |
| `design` | The approved design: `node design/shoot.js` redraws the boards (needs Playwright) |
| `docs` | Installation, deployment and images |

Built with Swift, SwiftUI, Swift Charts, Vision, Speech, Core Motion and SQLite with FTS5 text search, with no third-party libraries. The web app is JavaScript without a bundler, with Preact and htm, ZXing for barcodes, IndexedDB and a service worker

## Building and testing

Every push to `main` runs [GitHub Actions](.github/workflows/build.yml): the server and web tests, then on a Mac the logic tests, an unsigned `Luqma.ipa` build, and the interface tests with screenshots

Web and server (Node 22 or later):

```sh
npm ci
npm run dev
npm test
```

iPhone app on a Mac with Xcode:

```sh
brew install xcodegen
xcodegen generate
open Luqma.xcodeproj
```

Logic tests on macOS or Linux (Linux needs `libsqlite3-dev`):

```sh
swift test --package-path Packages/LuqmaCore
```

## Data sources and licences

- [USDA FoodData Central](https://fdc.nal.usda.gov): public domain
- [Open Food Facts](https://openfoodfacts.org): [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). `foods.sqlite` is derived from it and available under the same licence
- The dishes in `Tools/dishes_estimated.tsv` and `Tools/dishes_world.tsv` have **estimated** values from common recipes, not laboratory measurements
- Web libraries: [Preact](https://preactjs.com) (MIT), [htm](https://github.com/developit/htm) (Apache-2.0), [zxing-wasm](https://github.com/Sec-ant/zxing-wasm) (MIT). [Full texts](web/public/licenses.txt)
- [Alexandria](https://fonts.google.com/specimen/Alexandria) font: [OFL](App/Resources/Fonts/OFL.txt)
- Icons from [Phosphor](https://phosphoricons.com): [MIT](design/PHOSPHOR-LICENSE.txt)

Figures are for general tracking and are not medical advice. Luqma is an independent personal project
