[English](#luqma-brand)

<div dir="rtl">

# هوية لقمة

المرجع الرسمي لأي شي يحمل اسم لقمة. ابدأ من الدليل: **[دليل الهوية بالعربي (PDF)](guide/Luqma-Brand-Guide.ar.pdf)**

<img src="logo/png/lockup-ar-on-light.png" width="420" alt="شعار لقمة">

| أحتاج | الملف |
|---|---|
| الشعار على خلفية فاتحة | [`logo/lockup-ar-on-light.svg`](logo/lockup-ar-on-light.svg) |
| الشعار على خلفية خضراء أو داكنة | [`logo/lockup-ar-on-dark.svg`](logo/lockup-ar-on-dark.svg) |
| الشعار بلون واحد | [`ink`](logo/lockup-ar-ink.svg) أو [`white`](logo/lockup-ar-white.svg) |
| الرمز وحده | [`logo/symbol-on-light.svg`](logo/symbol-on-light.svg) |
| الشعار المتحرك | [`logo/symbol-moving.svg`](logo/symbol-moving.svg) |
| علامة التحميل | [`logo/symbol-loading.svg`](logo/symbol-loading.svg) |
| صور PNG شفافة | [`logo/png`](logo/png) |
| أيقونة التطبيق | [`icon/png`](icon/png) |
| صورة الحساب والغلاف ومعاينة الرابط | [`social`](social) |
| الألوان | [`tokens.json`](tokens.json) |

## القواعد المختصرة

1. استخدم الملفات كما هي. لا تدوّر الشعار، ولا تغيّر ألوانه، ولا تحذف العضة.
2. خل حوله فراغًا بقدر قلبه.
3. كل لون من `tokens.json`، ولون العنصر الغذائي يُستخدم لمعناه فقط.
4. الخط Alexandria، والأرقام 0123456789.

## كيف تبقى الهوية والتطبيق متطابقين

`tokens.json` هو المصدر. الفحص `python3 Tools/brand.py` يقارنه بألوان الآيفون والويب وملفات الشعار مع كل تغيير في الكود، ويوقف البناء إذا لقى لونًا مختلفًا.

لتغيير الهوية: عدّل `tokens.json` أو القياسات في `source/build.py`، وارفع رقم الإصدار، ثم شغّل:

</div>

```sh
pip install skia-pathops uharfbuzz fonttools   # once
python3 brand/source/build.py                  # logo and icon SVG files
node brand/source/raster.cjs                   # PNG files, and the icons of both apps
node web/build.js && node brand/source/guide.cjs   # the guide, in both languages
python3 Tools/brand.py
```

# Luqma brand

The official reference for anything that carries the Luqma name. Start with the guide: **[Brand guide in English (PDF)](guide/Luqma-Brand-Guide.en.pdf)**

<img src="logo/png/lockup-en-on-light.png" width="420" alt="Luqma logo">

| I need | File |
|---|---|
| The logo on a light background | [`logo/lockup-en-on-light.svg`](logo/lockup-en-on-light.svg) |
| The logo on green or dark | [`logo/lockup-en-on-dark.svg`](logo/lockup-en-on-dark.svg) |
| One color | [`ink`](logo/lockup-en-ink.svg) or [`white`](logo/lockup-en-white.svg) |
| Both names together | [`logo/stacked-on-light.svg`](logo/stacked-on-light.svg) |
| The symbol alone | [`logo/symbol-on-light.svg`](logo/symbol-on-light.svg) |
| The moving logo | [`logo/symbol-moving.svg`](logo/symbol-moving.svg) |
| The loading sign | [`logo/symbol-loading.svg`](logo/symbol-loading.svg) |
| Transparent PNG files | [`logo/png`](logo/png) |
| The app icon | [`icon/png`](icon/png) |
| Profile picture, banner, link preview | [`social`](social) |
| Colors | [`tokens.json`](tokens.json) |

## The rules in short

1. Use the files as they are. Do not rotate the logo, change its colors or remove the bite.
2. Leave space around it the size of its center.
3. Every color comes from `tokens.json`, and a nutrient color is used only for its meaning.
4. The typeface is Alexandria, and digits are 0123456789.

## How the brand and the app stay the same

`tokens.json` is the source. On every code change, `python3 Tools/brand.py` compares it with the colors of the iPhone app, the web app and the logo files, and stops the build when one differs.

To change the brand, edit `tokens.json` or the measures in `source/build.py`, raise the version, and run the commands above.
