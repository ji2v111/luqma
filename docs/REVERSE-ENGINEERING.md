# الهندسة العكسية لتطبيق MyFitnessPal

**طريقة العمل:** بيانات App Store الرسمية (مقروءة مباشرة)، وكود أربع مكتبات مفتوحة تتصل بخوادمه (مقروء مباشرة، بدون نسخ)، ومقتطفات بحث من صفحات الدعم والوظائف ودراسات الحالة.

**حدودها:** ما فككنا ملف التطبيق نفسه، لأن مواقع التحميل محجوبة عن بيئة العمل وشروط الاستخدام تمنعه. وصفحات MyFitnessPal ما انفتحت مباشرة من البيئة، فالمعلومات منها جاية من نتائج البحث عنها. كل بند معلّم بدرجة ثقته.

## 1. بطاقة التطبيق (مؤكد، من App Store)

الإصدار 26.50.0 بتاريخ 15 ديسمبر 2026، المعرف `com.myfitnesspal.mfp`، يحتاج iOS 18، حجمه 369 م.ب، ويدعم 19 لغة **وما بينها العربية**.

## 2. التقنيات

| الطبقة | المستخدم | الثقة والمصدر |
|---|---|---|
| iOS | Objective-C ينتقل إلى Swift، وMVVM، وSwiftUI، وCombine/RxSwift | متوسطة: [وظيفة iOS](https://job-boards.greenhouse.io/myfitnesspal/jobs/6756143)، [وظيفة ثانية](https://careers.franciscopartners.com/companies/myfitnesspal/jobs/98510499-staff-software-engineer-ios-subscription-growth)، [Solvd](https://solvd.com/cases/web-and-mobile-development-for-fitness/) |
| الخوادم | Kotlin في الأغلب، مع Scala وRuby وJava وGo وNode وPython، وKafka | متوسطة: [وظيفة خوادم](https://builtin.com/job/software-engineer-iii-backend/3363433) |
| الاستضافة | AWS، وKubernetes مع Flux | متوسطة: [AWS](https://aws.amazon.com/solutions/case-studies/under-armour/)، Solvd |
| قاعدة البيانات | انتقلت من Amazon RDS إلى PlanetScale (Vitess/MySQL) | متوسطة: [PlanetScale](https://planetscale.com/case-studies/myfitnesspal) |
| تصوير الوجبة | Passio Nutrition-AI SDK | متوسطة: [Passio](https://www.passio.ai/case-studies/myfitnesspal) |
| التتبع (أندرويد) | 16 متتبعًا في 25.3.0، منها Amplitude وBranch وAdMob وFirebase | متوسطة: [Exodus](https://reports.exodus-privacy.eu.org/en/reports/555322) |

## 3. نموذج البيانات والواجهات البرمجية (مؤكد من كود المكتبات)

المكتبات: `python-myfitnesspal`، `savaki/myfitnesspal`، `jnelle/MyFitnesspal-API-Golang`، `Mason-Levyy/myfitnesspal-mcp`، `AdamWalt/myfitnesspal-mcp-python`.

- **الصنف:** `nutritional_contents` (الطاقة و16 عنصرًا)، و`serving_sizes[{unit, value, nutrition_multiplier}]`، و`verified` و`country_code`.
- **المعادلة الأساسية:** قيمة السجل = قيم الصنف × معامل الحصة × الكمية. طبقناها نفسها في `Portion.nutrients`.
- **المسارات:** `/v2/foods`، `/v2/diary`، `/v2/diary/fasting_entry`، `/v2/nutrient-goals` (هدف عام وهدف لكل يوم)، `/v2/recipes`، `/v2/measurements`، `/food/day_complete`، `/food/water`، `/food/note`.
- **الإضافة السريعة:** نوع مستقل `quick_add`، حدها 10000 سعرة.
- الواجهة الرسمية مقفلة لطلبات الانضمام الجديدة، فتطبيقنا ما يتصل بخوادمهم أبدًا.

## 4. منطق الحساب

| القاعدة | الثقة |
|---|---|
| معادلة Mifflin–St Jeor، والهدف "صافي" (الأكل ناقص الكارديو) | [صفحة الدعم](https://support.myfitnesspal.com/hc/en-us/articles/360032625391-How-does-MyFitnessPal-calculate-my-initial-goals) |
| تمارين المقاومة ما تزيد السعرات | [صافي السعرات](https://support.myfitnesspal.com/hc/en-us/articles/360032273692-What-are-Net-Calories) |
| الماكروز الافتراضية 50/30/20، والحد الأدنى 1200 للنساء و1500 للرجال | مقتطفات الدعم |
| عرض إعادة الحساب كل 10 أرطال | مقتطفات الدعم |
| توقع 5 أسابيع عند إكمال اليوم | [معادلة من المجتمع](https://community.myfitnesspal.com/en/discussion/640343)، مو رسمية |
| معاملات النشاط 1.25 / 1.4 / 1.6 / 1.8 | **افتراض منا**، ما لقينا مصدرًا رسميًا |

## 5. ترتيب الشاشات والوظائف

المصادر: [Today](https://support.myfitnesspal.com/hc/en-us/articles/39985611667341-Your-Today-tab)، [مراجعة التصميم الجديد](https://www.mycallie.app/en/blog/myfitnesspal-new-update-today-screen)، [Progress](https://support.myfitnesspal.com/hc/en-us/articles/45246617814669-Introducing-Progress-Overview-Your-Progress-Personalized)، [Coach](https://support.myfitnesspal.com/hc/en-us/articles/45212266254221-Introducing-Nutrition-Coach-Your-Nutrition-Assistant)، [تسجيل الأكل](https://support.myfitnesspal.com/hc/en-us/articles/360032274592-How-to-log-food-to-your-diary)، [الصوت](https://support.myfitnesspal.com/hc/en-us/articles/30332897072269-How-to-log-food-with-your-voice)، [Quick Log](https://support.myfitnesspal.com/hc/en-us/articles/360032622491-Getting-started-with-Quick-Log)، [الصيام](https://support.myfitnesspal.com/hc/en-us/articles/10983207647117-Intermittent-Fasting-FAQ)، [GLP-1](https://support.myfitnesspal.com/hc/en-us/articles/40936733058445-GLP-1-Support)، [التسجيل الأول](https://uxcam.com/blog/10-apps-with-great-user-onboarding/).

| # | MyFitnessPal | لقمة | الحالة |
|---|---|---|---|
| 1 | Onboarding: الاسم، الأهداف، العوائق، النشاط، البيانات، الوزن، الهدف الأسبوعي، الملخص | نفس الترتيب، بدون إنشاء حساب | موجود |
| 2 | Today: شريط الأسبوع، السلسلة، السعرات، الماكروز، الوجبات، العادات، الوزن آخر شي | اليوم | موجود |
| 3 | Diary عبر View All، نسخ، ملاحظات، Complete Diary | اليوميات | موجود |
| 4 | Food Search: All / My Meals / My Recipes / My Foods، وQuick Log | البحث بنفس التبويبات وزر + | موجود |
| 5 | Barcode (مدفوع عندهم) | باركود | موجود |
| 6 | Voice Log (مدفوع) | صوت، عربي وإنجليزي | موجود |
| 7 | Meal Scan (مدفوع) | نوع الأكل داخل الجوال؛ والكمية بمفتاح Claude | جزئي بدون المفتاح |
| 8 | Quick Add، إنشاء صنف ووجبة ووصفة، استيراد وصفة من رابط | نفسها | موجود |
| 9 | Exercise: كارديو، مقاومة، جداول | نفسها | موجود |
| 10 | Water وSteps | نفسها، والخطوات من حساس الآيفون | موجود |
| 11 | Plan: وصفات وخطة ومقاضي | 25 وصفة بدل +1500 | أصغر |
| 12 | Progress: السعرات الأسبوعية، الماكروز، القياسات، الصور، Weekly Digest | التقدم | موجود |
| 13 | Coach: تحليل الأسبوع والاقتراحات والمحادثة | التحليل داخل الجوال؛ المحادثة بمفتاح Claude | جزئي بدون المفتاح |
| 14 | Fasting وGLP-1 | نفسها | موجود |
| 15 | More: الأهداف لكل يوم ووجبة، صافي الكارب، التذكيرات، التصدير | المزيد | موجود |
| 16 | 20.5 مليون صنف | 132,870 صنف داخل الجوال، والبحث في Open Food Facts | أصغر |
| 17 | الأصدقاء والمجتمع، المزامنة بين الأجهزة، ربط +40 جهاز، توصيل المقاضي، الساعة، الودجت | — | **غير موجود** |

الصف 17 يحتاج خوادم أو اتفاقيات أو صلاحيات من Apple ما يعطيها الحساب المجاني.
