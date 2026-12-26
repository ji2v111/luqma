/// Picks the drawing for a food name. Returns nil when nothing fits, and the app shows a plain icon.
/// The web app reads the same table (see web/build.js), so keep one `kind: phrase|phrase` per line.
public enum DishArt {
    static let table = """
    banana: موز|بلانتين|banana
    apple: تفاح|تفاح احمر|apple
    greenapple: تفاح اخضر|green apple
    orange: برتقال|بوملي|جريب فروت|orange|grapefruit|pummelo
    mandarin: يوسفي|مندرين|كمكوات|mandarin|tangerine|clementine|kumquat
    lemon: ليمون|lemon
    lime: ليمون اخضر|لايم|lime
    grapes: عنب|grape
    strawberry: فراوله|strawberry
    watermelon: بطيخ|حبحب|رقي|watermelon
    melon: شمام|بابايا خضراء|melon|cantaloupe|honeydew|muskmelon
    mango: مانجو|مانجا|mango|mangoe
    pomegranate: رمان|pomegranate
    fig: تين|تين شوكي|فاكهه التنين|fig|prickly pear
    kiwi: كيوي|kiwi|kiwifruit
    pineapple: اناناس|pineapple
    peach: خوخ|نكتارين|دراق|peach|nectarine
    apricot: مشمش|بشمله|كاكا|apricot|loquat|persimmon
    plum: برقوق|بخاري فاكهه|مانجوستين|باشن فروت|plum
    pear: كمثري|سفرجل|pear|quince
    cherry: كرز|كشمش احمر|كشمش|ليتشي|لونجان|رمبوتان|cherry|litchi|currant
    blueberry: توت ازرق|blueberry
    raspberry: توت احمر|توت|raspberry
    blackberry: توت اسود|توت شامي|blackberry|mulberry
    coconut: جوز هند|جوز الهند|coconut|coconut meat|بول سامبول
    papaya: بابايا|papaya
    guava: جوافه|guava
    avocado: افوكادو|avocado|غواكامولي
    driedfruit: زبيب|قراصيا|تين مجفف|مشمش مجفف|توت بري مجفف|فواكه مجففه|raisin|prune|dried fruit
    fruit: فواكه|فاكهه|سلطه فواكه|جاك فروت|دوريان|فاكهه النجمه|fruit|berry|fruit salad|jackfruit|durian|carambola
    dates: تمر|رطب|بلح|معجون تمر|date
    tomato: طماطم|توماتيلو|بندوره|tomato|tomatoe|بيكو
    cucumber: خيار|cucumber
    carrot: جزر|carrot|أمك حورية
    lettuce: خس|ملفوف صيني|lettuce|romaine|pak choi|bok choy
    spinach: سبانخ|سلق|كيل|spinach|kale|chard|collard|هندبه|غومن|سوكوما ويكي|كالدو فيردي|شوربه خضراء
    greens: صوص بيستو|اعشاب نوري|اعشاب واكامي|براعم|براعم الماش|براعم الخيزران|عشبه الليمون|pesto|جرجير|بقدونس|كزبره|نعناع|كرفس|كراث|بصل اخضر|سبيرولينا|arugula|parsley|coriander|cilantro|mint|spearmint|basil|celery|leek|scallion|seaweed|بوك تشوي بالثوم|هندباء|رجله|بقله|شمر|ريحان|شبت|اكليل الجبل|حلبه خضراء
    cabbage: ملفوف|كرنب|cabbage|brussels sprout|زاوركراوت
    onion: بصل|onion|shallot
    garlic: ثوم|زنجبيل|garlic|ginger|ginger root
    potato: بطاطس|بطاطا|كاسافا|قلقاس|potato|potatoe|cassava|taro|yam|بطاطس مسلوقه|بطاطس مشويه|بطاطس بالكزبره|موفونغو|راكليت|روستي|باتاتاس|يانسون|كمبير|جاكيت بوتيتو
    mashed: بطاطس مهروسه|mashed potato|mashed potatoe|يام|فوفو كاسافا
    sweetpotato: بطاطا حلوه|sweet potato|sweet potatoe
    fries: بطاطس مقليه|بطاطس ودجز|حلقات بصل|french fry|fries|wedges|hash brown|هاش براون
    broccoli: بروكلي|broccoli
    cauliflower: قرنبيط|زهره|cauliflower|أرنبيط بالطحينة
    zucchini: كوسه|كوسا|zucchini|squash
    eggplant: باذنجان|eggplant|aubergine
    pepper: فلفل رومي|فلفل بارد|pepper|bell pepper|sweet pepper|بيمينتوس بادرون
    chili: فلفل حار|هالبينو|فلفل|chili|chilli|jalapeno|hot chili pepper
    corn: ذره|corn|sweet corn|كورن بريد|ايلوت|إلوتيه
    cornkernels: ذره معلبه|ذره حلوه|canned corn|بولينتا|كينكي
    mushroom: فطر|مشروم|mushroom
    olives: زيتون|كبر|olive|caper
    pickles: مخلل|طرشي|pickle|gherkin
    peas: بازلاء|بازليا|pea|green pea
    greenbeans: فاصوليا خضراء|لوبيا خضراء|green bean|snap bean|لوبيه بالزيت
    asparagus: هليون|asparagus
    beet: شمندر|بنجر|سلطه بنجر|beet|beetroot|بورشت
    pumpkin: قرع|يقطين|pumpkin
    radish: فجل|لفت|radish|turnip
    artichoke: خرشوف|ارضي شوكي|artichoke
    grilledveg: خضار مشويه|خضار سوتيه|خضار|grilled vegetable|vegetable
    boiledeggs: بيض|بيض مسلوق|egg|boiled egg
    eggs: بيض مقلي|بيض بالجبن|بيض بالسجق|بيض بينديكت|fried egg|فطور انجليزي|بيض علي
    eggwhite: بياض بيض|egg white
    omelet: اومليت|بيض اومليت|omelet|omelette|scrambled egg|كوكو سبزي|تشيبسي ماياي|اوموريس|تاماغو ياكي|طاجين تونسي|طاجين|تورتيلا اسبانيه|عجه
    shakshuka: شكشوكه|بيض بالطماطم|shakshuka|جلايه|عجه مرقاز|منمن|هويفوس|تشاكالاكا|ميرزا قاسمي|تكتوكه|زعلوك|كفتاجي|مخلمة
    chicken: دجاج|صدر دجاج|مسحب دجاج|دجاج ترياكي|ديك رومي|لحم ديك رومي|chicken|turkey|poultry
    roastchicken: دجاج كامل|دجاج علي الفحم|دجاج شوايه|دجاج مشوي|دجاج تندوري|فخذ دجاج|سمان|بط|بط مشوي|شوايه|roast chicken|quail|duck|goose
    wings: جناح دجاج|اجنحه دجاج|اجنحه|wing|جوانح بالثوم والليمون
    friedchicken: بروستد|بروستد دجاج|مسحب دجاج مقلي|ستربس|ستربس دجاج|اسكالوب دجاج|كوردون بلو|fried chicken|broasted chicken|chicken strip|escalope|schnitzel|ايام|كاراغي|دجاج كاتسو|دجاج كوري|ميلانيسا|دجاج ميلانيز|دجاج بارميزان|كييف|دجاج بارما|دجاج 65|دجاج مقلي|دجاج ووافل|دجاج جنرال
    nuggets: ناجت|ناجت دجاج|ناجت سمك|اصابع سمك|اصابع موزاريلا|nugget|fish stick|fish finger|الو باجي|ارانشيني|اكارا|باكورا|ميدو فادا|كيليويلي|تاكوياكي|باتاكونيس|كروكيتاس|بيتربالن|معقوده|تشيكن|كيك سلطعون|كيك الفجل|كيما نان محشي|شنيتزل فيينا
    skewer: شيش طاووق|شيش|تكه دجاج|اوصال|اوصال لحم|تكه لحم|مشاوي|مشاوي مشكله|شيش كباب|tawook|skewer|mixed grill|tikka|مشاكيك|ياكيتوري|خوروفاتس|غامباس|سوفلاكي|شاشليك|داكوتشي|ساتيه|اقاشي|سويا لحم|كفته مشويه|مالاي تيكا|بانير تيكا
    steak: ستيك|لحم بقري مشوي|steak|sirloin|tenderloin|ribeye|بيكانيا|اساادو|كارني اسادا|نياما تشوما|لحم مكعبات|براي لحم|شابو شابو|غالبي|تابسيلوغ|تيبس
    lamb: لحم|لحم غنم|ريش غنم|ريش|حنيذ|لحم حاشي|لحم تيس|كراعين|lamb|mutton|goat|veal|camel|beef|شواء|زرب|كليفتيكو|اوسوبوكو|سمسه لحم|شيه|بايا
    beefslices: روست بيف|بريسكت|بسطرمه|roast beef|brisket|pastrami|jerky|بولغوغي|لومو سالتادو|بولتونغ|غرافلاكس لحم|ميتلوف|سمسمه|ادوبو لحم|رولادن|لحم مونغولي|لحم مقرمش|لحم بالفلفل الاسود|تيبانياكي|بولد بيف|كارباتشيو|روست الأحد
    minced: لحم مفروم|لحم بقري مفروم|لحم بقري|عقده|ground beef|minced beef|mince|بوبوتي لحم|كاري لحم مفروم
    kebab: كباب|كفته|كباب لحم|kebab|kabob|kofta|meatball|كرات لحم|عروق عراقيه|كوفته|كارني|بليسكافيتسا|تشيفابتشيتشي|سلوبي جو|تشي كوفته|كنتاكي|تكة عراقية|باكسو
    liver: كبده|كبد|كلاوي|مقلقل|مقلقل لحم|liver|kidney
    salmon: سلمون|ساشيمي|سلمون مدخن|سلمون مشوي|salmon|sashimi|غرافلاكس
    fishgrilled: سمك|سمك مشوي|هامور|هامور مشوي|ماكريل|سردين|فيليه|fish|sardine|mackerel|tilapia|grouper|trout|snapper|cod|sea bass|herring|anchovy|halibut|سمكه حره|فسيخ|رنجه|هليشا|باكالاو|اكي وسمك|انشوجه|كنعد|شعري|زبيدي
    fishfried: سمك مقلي|سمك هامور مقلي|سمك صافي مقلي|فيش اند تشيبس|fried fish|fish and chips|حميسه تركيه|تشيبسي وسمك|وزف|تركين
    tuna: تونه|سلطه تونه|tuna|ساشيمي تونه
    shrimp: روبيان|جمبري|shrimp|prawn|اتشافي
    squid: بلح البحر|mussel|oyster|clam|scallop|اسكالوب بحري|كالاماري|حبار|calamari|squid|octopus|اخطبوط|بلح بحر
    crab: سلطعون|لوبستر|استاكوزا|crab|lobster|crustacean|crayfish
    hotdog: هوت دوق|hot dog|hotdog|كورن دوغ كوري|كورن دوغ
    sausage: نقانق|سجق|sausage|frankfurter|salami|sucuk|bratwurst|chorizo|توكبوكي|زاوركراوت لحم|بويرفورس|مقانق
    deli: مرتديلا|سلامي|لانشون|mortadella|bologna|luncheon meat|ham
    kabsa: كبسه|كبسه دجاج|مضغوط|مضغوط دجاج|مجبوس|مجبوس دجاج|مدفون دجاج|kabsa|machboos|زرشك بولو|بلوف|قابلي بلاو|تييبوديين|مثلوثه|قبولي|تهشين|كوم تام|جامبالايا|جولوف رايس بالدجاج
    kabsameat: كبسه لحم|كبسه حاشي|كبسه كفته|مجبوس لحم|مدفون لحم|منسف|قوزي|رز كابلي|عيش ابو لحم|mansaf|باقلا بولو|قابلي|تاماليس|مليحيه|قبولي لحم|دونبوري|فيجوادا|اوياكودون
    mandi: مندي|مندي دجاج|مظبي|مظبي دجاج|نفر مندي دجاج|mandi|قدره خليليه|كاتشي
    mandimeat: مندي لحم|مندي حاشي|مظبي لحم|حنيذ لحم|زربيان|زربيان لحم|نفر مندي لحم|بشبرمك
    biryani: برياني|biryani|دجاج بيرياني
    bukhari: بخاري|رز بخاري|bukhari|أوزي سوري
    maqluba: مقلوبه|maqluba
    shrimprice: كبسه روبيان|مجبوس روبيان|برياني روبيان|باييلا|paella
    fishrice: كبسه سمك|مجبوس سمك|صياديه|sayadieh|بالك|سيادية لبنانية
    rice: رز|ارز|rice|risotto|ريزوتو|فوفو|اوغالي|دجاج هاينان|كاوسا|تمن أحمر
    brownrice: رز بني|رز بالخلطه|مجدره|رز بري|brown rice|wild rice
    yellowrice: رز اصفر|رز مقلي|رز كبسه|fried rice|yellow rice|بوها|لامبريه|ناسي|بهونا خيشوري|بيلاو|واكي|محمر بحريني|جولوف رايس
    jareesh: جريش|jareesh
    harees: هريس|عصيده|عصيد|harees|porridge|يريش|مدروبه|رقاق باللحم|كتفو|هريش باللحم
    saleeg: سليق|ساقو|saleeg|كيشري|كونجي|باب
    qursan: قرصان|ثريد|فته|مبشور|شفوت|qursan
    margoog: مرقوق|margoog|مرسة|مثوم|كمونية
    matazeez: مطازيز|matazeez|قبوط|مغربيه|شبيتزله|لينغويني بالماكولات
    hneini: حنيني|مفتوت|قشد|رنقينه|حيسه تمر|عفوسه|hneini|مشغوثه|بازين|سلو|بثيث
    masoub: معصوب|masoub|خنينة|مرتة
    areeka: عريكه|خبيصه|areeka|خبيص|مثروده|قراصه|اوبما|مقشوش|مراصيع|قرص عقيلي|سخانة
    mutabbaq: مطبق|مطبق لحم|بوريك|بيدا|حواوشي|كيش|mutabbaq|quiche|مسمن|حرشه|حواوشي اسكندراني|سباناكوبيتا|تيروبيتا|باجون|بان سيو|تورتانغ|اوكونومياكي|دوبلز
    bananamutabbaq: مطبق موز
    samosa: سمبوسه|فطاير سبانخ|فطاير|سمبوسك|samosa|sambosa|كبيبه جداويه|درابيل|بريوات|بوراك|بريك|سامبوسا|امبانادا|كورنيش باستي|كوشينيا|تشيبوركي|تورتيليني|عرايس|سمسه|فرموزا|يغمش|برك باللبن
    springroll: سبرنق رول|spring roll|egg roll|مسخن رول|توران|لومبيا|نيم|رولات
    foul: فول|قلابه|فول مدمس|ful|fava bean|broadbean|باقلاء|بصاره|بيصاره|باجيلا
    tamees: تميس|خبز ملوح|خبز نان|خبز مفرود|خبز براتا|فطير|tamees|naan|paratha|flatbread|كيما نان
    hummus: حمص بالطحينه|مسبحه|فته حمص|hummus|لبلابي|دوباره|كشك باذنجان|فاروفا
    mutabbal: متبل|بابا غنوج|baba ghanoush|غواكامولي مدخن|راهب
    labneh: لبنه|labneh
    garlicsauce: صلصه ثوميه|ثوميه|توميه|garlic sauce
    tahini: طحينه|صوص طحينه|tahini
    peanutbutter: زبده فول سوداني|زبده لوز|peanut butter|almond butter|nut butter
    nutella: نوتيلا|شوكولاته قابله للدهن|nutella|hazelnut spread|chocolate spread
    honey: عسل|شراب القيقب|دبس|شراب ذره|دبس تمر|دبس قصب|كراميل|honey|syrup|molasses|caramel
    jam: مربي|شراب جرينادين|jam|jelly|marmalade|preserve
    ketchup: كاتشب|صلصه طماطم|معجون طماطم|صوص باربكيو|دبس رمان|ketchup|catsup|tomato sauce|tomato paste|tomato product|barbecue sauce|سالسا حمراء
    chilisauce: دقوس|شطه|سحاوق|هريسه حاره|صوص سويت تشيلي|صوص سريراتشا|صوص بافلو|محمره|سلطه حاره|salsa|hot sauce|sriracha|harissa
    mustard: خردل|عمبه|mustard
    mayo: مايونيز|صوص رانش|صلصه سلطه رانش|صوص سيزر|صوص الجبن|mayonnaise|mayo|salad dressing|ranch dressing|dressing
    soysauce: صوص صويا|صوص محار|صوص هويسن|صوص ورشستر|صوص ترياكي|صوص سمك|soy sauce|teriyaki sauce|worcestershire
    oil: زيت|سمن|خل|صلصه خل وزيت|oil|ghee|vinegar
    butter: زبده|مارجرين|butter|margarine
    taboula: تبوله|tabbouleh|taboula
    fattoush: فتوش|fattoush
    salad: سلطه|سلطه خضراء|سلطه يونانيه|سلطه جرجير|salad|غادو غادو|بودا بول|بيكو دي غايو|سلطه جانبيه|سوم تام
    caesar: سلطه سيزر|caesar salad
    yogurtcucumber: سلطه زبادي بالخيار|سلطه روب|tzatziki|جاجيك|تاراتور|ماست وخيار|رايتا|تزاتزيكي
    coleslaw: كول سلو|سلطه كول سلو|سلطه بطاطس|كيمتشي|coleslaw|kimchi|زاوركراوت مخلل
    grapeleaves: ورق عنب|كبيبه حائل|ممبار|grape leaves|grape leaf|دولمه|يبرق|يالنجي|دولماديس|دولما
    stuffedzucchini: محشي|محشي كوسا|كوسا باللبن|مبطن
    stuffedpepper: محشي فلفل|محشي مشكل|stuffed pepper|مكدوس
    molokhia: ملوخيه|سبانخ باللحم|بالاك بانير|molokhia|قورمه سبزي|تيكل غومن|كادو
    okra: باميه|okra|ملاح|بيندي
    vegstew: ايدام خضار|ايدام|مشكل خضار باللحم|فاصوليا خضراء باللحم|قرع باللحم|بازلاء باللحم|كاري خضار|vegetable stew
    chickenstew: ايدام دجاج|طاجن دجاج|دجاج كونغ باو|دجاج حامض حلو|chicken stew|طاجين الزيتون|طاجين دجاج|دجاج كاتشياتوري|بابريكاش|ادوبو
    meatstew: سلته|فحسه|طاجن لحم|بطاطس باللحم|كرشه|نهاري|كراهي|كراهي لحم|طنجيه|لحم بالصوص البني|بيف ستروجانوف|كفته بالبطاطس|كفته داوود باشا|كاري لحم|تشيلي كون كارني|لحم بالبروكلي|stew|goulash|تشريب|عروق|سماقيه|طاجن عكاوي|طاجن ورقه|مغش|كادهاي|داك غالبي|زاوربراتن|ساتسيفي|تشاخوخبيلي|دورو وات|زيغني|روبا فييخا|غولاش|كاري كاري|كوك او فان|بيف بورغينيون|كالديريتا|مينودو|اخي دي غايينا|رومازافا|بوبوتي|كيما مطر|كيما|مافيه|تمن وقيمة|يخنة إيرلندية|كاربوناد فلامند بدون كحول
    curry: كاري|كاري دجاج|كورما|كورما دجاج|دال|دال عدس|curry|فسنجان|خورشت|كاري مطر|تشانا|راجما|الو غوبي|الو ماتار|بينغان بهارتا|شيرو|مسير|بيايناتو|لحم روغان|لحم فيندالو|دجاج فيندالو|قورمه|قورمه لحم|دجاج كوركما|دجاج تشيتيناد|دجاج كراهي|رندانغ|لحم الحلو|دجاج مولي|ياسا
    butterchicken: دجاج بالزبده|دجاج تكا ماسالا|butter chicken|tikka masala|مطر بانير|كادهاي بانير|ساتسيفي بالجوز|بانير بالزبدة
    moussaka: مسقعه|باذنجان مقلي|محشي باذنجان|moussaka|امام بايلدي|كارني ياريك|هنكار بغندي|راتاتوي|باستيتسيو|موساكا
    koshari: كشري|koshari
    bechamel: مكرونه بشاميل|مكرونه بالبشاميل|ماك اند تشيز|بطاطس بالفرن|macaroni and cheese|mac and cheese|casserole|فطيرة الراعي|فطيرة الكوخ
    lasagna: لازانيا|lasagna|lasagne
    spaghetti: سباغيتي|سباغيتي بولونيز|مكرونه باللحم|spaghetti|bolognese|باستو صومالي
    alfredo: مكرونه الفريدو|مكرونه وايت صوص|مكرونه بيستو|مكرونه بالجبن|alfredo|fettuccine|كاتشو|لينغويني|فيتوتشيني ألفريدو|باستا بالكمأة
    redpasta: مكرونه بالصلصه|مكرونه بينك صوص|مكرونه ارابياتا|رافيولي|نوكي|ravioli|gnocchi|رشته|بيني|مقرونة تونسية بالدجاج|باستا بوتانيسكا|باستا نورما
    pasta: معكرونه|مكرونه|سلطه معكرونه|pasta|macaroni|penne|noodle pasta|باستا بريمافيرا
    noodles: نودلز|اندومي|رامن|شعيريه|تشاو مين|باد تاي|noodle|ramen|vermicelli|لاغمان|خاو سوي|سوبا|جابتشاي|رابوكي|نينغميون|اسام لاكسا|كاري لاكسا|شار كواي|بانسيت|باد سي|اودون|رشته ايرانيه|باد كرا|لو مين|تشاو فون|جاجانغميون|فو|ياكيسوبا|مي قورينق|بون
    falafel: فلافل|طعميه|falafel
    falafelwrap: ساندويتش فلافل|راب فلافل|falafel wrap
    wrap: شاورما|راب|بوريتو|تورتيلا دجاج|صاروخ|كباب اسكندر|shawarma|wrap|burrito|gyro|دونر|جيروس|تشيميتشانغا|انتشيلادا|تانتوني
    shawarmaplate: شاورما عربي|شاورما دجاج صحن|شاورما لحم صحن|shawarma plate
    kibbeh: كبه|كبه مقليه|بطاطس كروكيت|kibbeh|croquette|مانتي|تورتيني|منتو افغاني|خنكالي|بيروغي|منتو|مومو|باو|دمبلينغ|غيوزا|شو ماي|شياو لونغ|ماندو|هار غاو|بيلميني|شيش برك|اشك|فارينيكي|سكوتش إيغ باللحم
    zaatarbread: مناقيش|مناقيش زعتر|زعتر|زعتر بالزيت|كمون|zaatar|كراويه|قرنفل|حلبه|جوزه الطيب|اوريغانو|بابريكا
    cheesebread: مناقيش جبن|مناقيش لبنه|فطاير جبن|فطير بالجبن|فطاير لحم|مناقيش لحم|كالزوني|cheese bread|خاتشابوري|بيروغي جبن|لانغوش|نان بالجبن
    toast: خبز ابيض|توست|توست محمص|فرنش توست|شابوره|خبز البريوش|خبز بيض|toast|white bread|rusk|بروسكيتا|بانيني
    browntoast: خبز اسمر|خبز الجاودار|خبز شوفان|خبز نخاله|خبز ذره|brown bread|rye bread|whole wheat bread|كروص
    pita: خبز|خبز عربي|خبز تورتيلا|خبز شباتي|خبز رقاق|خبز صاج|لحوح|pita|tortilla|chapati|بوري|حلوه بوري|اريبا|نان بالثوم|براتا بالبطاطس|براتا بالبانير
    brownpita: خبز بر|خبز عربي بر|خبز الشعير|خبز قرصان|كسره سودانيه|بولينتا فطيره
    samoli: خبز صامولي|صامولي|خبز فرنسي|خبز ايطالي|baguette|french bread|roll|صمون|كسكروت|بانديسال|بالك اكمك|بطاطس محشي بالخبز
    croissant: كرواسون|croissant|كاهي|بان او شوكولا|كرونات|كانيليه
    bagel: بيقل|كعك بالسمسم|bagel|كعكه جبنه بالسمسم|سيميت|كعك القدس|بيغل بالسلمون والجبن الكريمي
    bun: خبز البرجر|خمير|خبز محلي|مافن انجليزي|bun|english muffin|biscuit bread|بوغاتشا|اتشما|بريوش|باو دي كيجو|كونتشا|انسايمادا|سكونز|باني تشاو|كروك|كاتلامه|بانيتوني|هوتوك|ميلون بان
    burger: برجر|برجر لحم|burger|hamburger|cheeseburger|باف باجي|فادا باف
    chickenburger: برجر دجاج|برجر سمك|برجر نباتي|chicken burger|fish burger|chicken sandwich
    sandwich: ساندويتش|كلوب ساندويتش|افوكادو توست|sandwich|sub|بان مي|كاتسو ساندو|سموربرود|لوبستر رول|فريكاسي|كوكوريتش
    pizza: بيتزا|pizza|صفيحه|لحم بعجين|توشكا
    pepperoni: بيتزا بيبروني|بيتزا ببروني|pepperoni pizza|pepperoni
    taco: تاكو|taco|تاميه
    sushi: سوشي|كيمباب|sushi|تشيراشي|بوكي|تيماكي|اونيغيري
    stirfry: فاهيتا|سجق اسكندراني|كبده اسكندراني|stir fry|fajita|chow mein|بيبيمباب|كانغ باو|بيغوس|سوغار|تشوب سوي
    quesadilla: كيساديا|مسخن|بسطيله|quesadilla|جلاش|رقاق باللحم المفروم|غوزلمه|محاجب|روتي|مرتبق|كاتمر|دبلز|بولاني|توستادا|غاليت
    nachos: ناتشوز|تورتيلا شيبس|nacho|tortilla chip|corn chip|تشيلاكيليس
    sweet: كنافه|حلا|حلوي|بلاليط|knafeh|kunafa|dessert|مدلوقه|كعكه جبنه|هيطليه|قطايف عصافيري|كيليويلي حلو|نابلسية
    basbousa: بسبوسه|هريسه حلو|نموره|basbousa
    baklava: بقلاوه|وربات|baklava|جلاش حلو|غالاكتوبوريكو|ميل فوي|بقلاوه نابلسيه
    luqaimat: لقيمات|عوامه|بلح الشام|مشبك|خنفروش|زلابيه|dumpling dessert|لقمه القاضي|لزاقيات|رموش الست|صوابع زينب|بمبالوني|لوكوماديس|جولاب جامن|جاليبي|بيسانغ|ماندازي|بف بف|كوكسيستر|داطلي|لونغوش|كرات السمسم
    maamoul: معمول|غريبه|كعك العيد|مقرود|بيتي فور|maamoul|shortbread|كحك|مقروط|مقروض|كعب الغزال|الفاخوريس|لامينغتون|بريغاديرو
    kleija: كليجا|قطايف|كعك|kleija|كليجه
    umali: ام علي|حلاوه الجبن|عاشوراء|umm ali|bread pudding|موي موي
    pudding: مهلبيه|كاسترد|سحلب|بودينج|بودينج شيا|pudding|custard|مديده|كازان ديبي|سوتلاتش|فرني|كير هندي|شله زرد|ميشتي دوي|راسمالاي|كريم بروليه|كريما كتالانا|ترايفل|دولسي دي ليتشي|اتشما حليب|بنانا بودينغ
    ricepudding: رز بحليب|rice pudding|مغلي
    flan: كريم كراميل|creme caramel|flan
    chocolatecake: كيك شوكولاته|مولتن كيك|كب كيك|chocolate cake|fudge cake
    cheesecake: تشيز كيك|سان سباستيان|cheesecake
    datecake: كيك تمر|كيك انجليزي|تيراميسو|كيكه لوتس|كيكه الجزر|كيكه العسل|tiramisu|carrot cake|fruitcake|gingerbread|كعكه القمر|زاخر|مالفا
    cake: كيك|كيكه|ريد فيلفت|cake|بافلوفا|زاخر تورته|كيك التوفي|بنت الصحن|كعكة تريس ليتشيس|ستيكي توفي بودينغ|ميداوفيك|صفوف|بنانا بريد
    donut: دونات|سينابون|كيك بوبس|donut|doughnut|cinnamon roll|sweet roll|شباكيه|تشوروس|باني بوري|بروفيترول|لفايف قرفه
    icecream: ايس كريم|جيلاتو|فروزن يوغرت|سوربيه|موتشي|ساندويتش ايس كريم|ice cream|gelato|frozen yogurt|sorbet|sherbet|بوظه|دوندورما|بينغسو|هالو هالو|كولفي|افوغاتو|تشيندول|بستني|بارفيه|هوكي بوكي
    chocolate: شوكولاته|شوكولاته بالحليب|بروتين بار|شوكولاته بالبندق|chocolate|chocolate bar|protein bar|candy bar|milk chocolate
    darkchocolate: شوكولاته داكنه|كاكاو|ترافل شوكولاته|dark chocolate|cocoa|cocoa powder|truffle
    cookies: كوكيز|cookie|بلوندي|باركي|رايس كريسبي
    biscuits: بسكويت|اصابع الست|ويفر|برازق|biscuit|wafer|graham cracker|تاياكي|بيسكوتي|مادلين|ماكرون|انزاك|تايياكي
    crackers: كراكرز|كعك رز|cracker|rice cake|crispbread
    brownie: براونيز|brownie|حلي قهوه
    pancakes: بان كيك|تشباب|pancake|بغرير|بليني|بوفرتيس|كاك انجيرو|انجيرا|هوبرز|اوتابام|ادلي|كايزرشمارن|دوراياكي|مارتاباك حلو|بروتين بان كيك
    crepe: كريب|crepe|ماسالا دوسا|دوسا|بريك بالبيض|كسرة
    waffle: وافل|waffle
    muffin: مافن|كب كيك فانيلا|muffin|cupcake|يوركشاير بودينغ
    pie: فطيره تفاح|تارت|pie|tart|strudel|pastry|باستيل دي ناتا|سماقيه حلوه|كانولي|ميلوف|فطيره لحم|فطيره ستيك|فطيره دجاج|بيف ويلينغتون|باتي|سوسج رول|بانوفي باي|أبفلشترودل|عجينه مورقه
    popcorn: فشار|popcorn
    chips: شيبس|بطاطس شيبس|رقايق الذره بالجبن|chip|crisp|potato chip|puff|بيل بوري|فوشكا
    pretzel: برتزل|pretzel|بريتزل ألماني
    marshmallow: مارشميلو|marshmallow|سمورز
    candy: حلوي صلبه|جيلي بين|علكه|راحه الحلقوم|candy|candies|gum|gummy|jellybean|من السما|گز|تشورتشخيلا|دورين|كرات طاقة بالتمر
    jello: جيلي|جيلاتين|gelatin|gelatin dessert
    halawa: حلاوه طحينيه|حلاوه|halva|halavah|halawa|راحه|برفي|لادو|بولتونغ حلو
    cheeseslices: جبن شرايح|جبن شيدر|جبن مثلثات|cheese|cheese slice|processed cheese|cheddar|حلومي مشوي
    hardcheese: جبن|جبن سويسري|جبن جودا|جبن بارميزان|جبن قشقوان|parmesan|swiss cheese|gouda|emmental|خاتشابوري جبن
    feta: جبن فيتا|جبن حلومي|جبن نابلسي|جبن عكاوي|جبن ماعز|feta|halloumi|goat cheese
    mozzarella: جبن موزاريلا|موزاريلا|mozzarella|كابريزي
    cottage: جبن قريش|جبن ريكوتا|cottage cheese|ricotta|جمي|مش
    creamcheese: جبن كريمي|قشطه|كريمه حامضه|كريمه|cream cheese|cream|sour cream|whipped cream|قيمر|بانا كوتا|شاهي بانير|فالوده
    yogurt: زبادي|روب|yogurt|yoghurt|راسغولا
    milk: حليب|حليب نوق|milk
    chocomilk: حليب شوكولاته|ميلك شيك شوكولاته|ميلك شيك|موكا|chocolate milk|milkshake|shake|mocha
    laban: لبن|لبن عيران|كفير|شاكريه|كبه لبنيه|ششبرك|laban|buttermilk|kefir|ayran|لاسي مالح|ملاح روب|عيران تركي
    nutmilk: سوبيا|حليب لوز|حليب صويا|حليب شوفان|حليب جوز الهند|حليب مكثف|almond milk|soymilk|soy milk|oat milk|coconut milk|rice milk|اورتشاتا
    almonds: لوز|almond
    walnuts: جوز|جوز عين الجمل|عين جمل|بيكان|walnut|pecan
    cashews: كاجو|cashew
    pistachios: فستق|pistachio
    peanuts: فول سوداني|صنوبر|peanut|pine nut
    hazelnuts: بندق|مكاديميا|كستناء|جوز برازيلي|hazelnut|macadamia|macadamia nut|chestnut|brazilnut
    mixednuts: مكسرات|خلطه مكسرات|mixed nut|nut|trail mix
    seeds: بذور دوار الشمس|بذور قرع|بذور|بذر|فصفص|sunflower seed|pumpkin seed|seed
    chia: بذور شيا|فلفل اسود|chia|chia seed|poppy seed
    sesame: سمسم|بذور كتان|نخاله|هيل|sesame seed|flaxseed|wheat bran|oat bran
    sugar: سكر|لؤلؤ التابيوكا|لولو التابيوكا|ملح|طحين|دقيق|كرياتين|كازين|حليب بودره|sugar|salt|flour|sweetener|baking powder|نشا|بيكنج باودر|خميره
    brownsugar: سكر بني|قرفه|كركم|زعفران|ماس جينر|brown sugar|cinnamon|turmeric|spice
    oats: شوفان|اوفرنايت اوتس|بارفيه جرانولا|اساي بول|زبادي بالعسل|oat|oatmeal|overnight oat|acai bowl
    cornflakes: كورن فليكس|رقايق ارز|corn flake|cornflake|cereal|flake
    granola: جرانولا|موسلي|granola|muesli|granola bar
    quinoa: كينوا|سلطه كينوا|quinoa
    bulgur: برغل|حنطه سوداء|تيف|فريك|bulgur|freekeh|كيسير|تهديك|قمح مجروش|سميد|فريكه
    couscous: كسكس|couscous|مفتول|اتييكيه|شخشوخه|رفيسه|كسكسي تونسي بالسمك|كسكسي تونسي بالعلوش|كسكسي ليبي بالبصلة
    barley: شعير|barley|farro|wheat|قمح حب|دخن
    lentils: عدس|عدس بحامض|lentil|قيمه نجفيه|حراق اصبعه|مسير وات|دال بهات|لوبيه بالبقوليات|ماش
    chickpeas: حمص|حمص حب|بليله|ترمس|chickpea|garbanzo bean|lupin|نخي
    kidneybeans: فاصوليا حمراء|فاصوليا|kidney bean|بابيون كريويو|باندييخا|تشيلي لحم
    whitebeans: فاصوليا بيضاء|لوبيا|فول صويا|white bean|navy bean|cowpea|soybean|ناتو|لوبيو|غيغانتس|فاصوليا علي|بياز
    blackbeans: فاصوليا سوداء|black bean
    edamame: ادامامي|فول اخضر|edamame
    tofu: توفو|تمبيه|ميسو|tofu|tempeh|تيمبي مقلي
    lentilsoup: شوربه عدس|شوربه قرع|lentil soup|سامبار|شيرو وات|شوربه يقطين|اش رشته
    oatsoup: شوربه شوفان|شوربه حب|حريره|شوربه سمك|شوربه كوارع|oat soup
    tomatosoup: شوربه طماطم|tomato soup|رمانيه|شربه|بورش|غازباتشو|ثوكبا|توم يوم|رسام|راسام|شوربه مينستروني|ريبوليتا|كيمتشي جيغاي|سوندوبو|دوينجانغ|جامبونغ|هوت بوت|سينيغانغ|غامبو|مينستروني
    chickensoup: شوربه دجاج|شوربه خضار|شوربه ذره|مرق|مرق دجاج|شوربه بصل|chicken soup|chicken noodle soup|broth|stock|bouillon|ابگوشت|سوتو ايام|سامغيتانغ|سيولونغتانغ|بويابيس|بولالو|سانكوتشو|دجاج تينولا|كلام تشاودر|لامبريه حساء|توم كا|بوزوليه|حليم
    mushroomsoup: شوربه فطر|شوربه بروكلي|mushroom soup|cream soup
    coffee: قهوه|امريكانو|قهوه سوداء|كولد برو|قهوه بارده|coffee|americano|cold brew|سلغم حار|في 60
    espresso: اسبريسو|قهوه تركيه|espresso|turkish coffee
    arabiccoffee: قهوه عربيه|arabic coffee
    latte: لاتيه|فلات وايت|كورتادو|سبانش لاتيه|قهوه نسكافيه|نسكافيه|latte|flat white|cortado
    cappuccino: كابتشينو|كراميل ماكياتو|cappuccino|macchiato
    icedlatte: ايس لاتيه|ايس امريكانو|فرابتشينو|iced latte|iced coffee|frappe|frappuccino|فرابيه يوناني
    karak: شاي بالحليب|كرك|شاي عدني|karak|milk tea|chai|تيه تاريك|ماسالا شاي
    tea: شاي|شاي مثلج|كركديه|بابونج|tea|iced tea|black tea
    greentea: شاي اخضر|شاي ماتشا|ماتشا|green tea|matcha|أتاي بالنعناع
    orangejuice: عصير برتقال|orange juice
    mangojuice: عصير مانجو|قمر الدين|عصير كوكتيل|mango juice|nectar
    lemonade: ليمون بالنعناع|عصير ليمون|عصير ليمونادة|ماء بالليمون|lemonade|lemon juice|lime juice|موهيتو
    applejuice: عصير تفاح|عصير اناناس|عصير قصب|عصير|apple juice|pineapple juice|juice
    berryjuice: فيمتو|عصير رمان|عصير توت|عصير فراوله|عصير بطيخ|جلاب|cranberry juice|pomegranate juice|berry juice|juice cocktail|fruit punch|punch|سلغم|كفاس|سموذي توت بري|شربت
    grapejuice: عصير عنب|grape juice
    carrotjuice: عصير جزر|carrot juice
    tomatojuice: عصير طماطم|tomato juice|vegetable juice
    cola: كولا|كولا دايت|بيبسي|تمر هندي|عرقسوس|cola|coke|pepsi|root beer|روت بير فلوت
    soda: سفن اب|سبرايت|مياه غازيه|soda|lemon lime soda|tonic water|sparkling water|sprite|7up
    energy: مشروب طاقه|مشروب رياضي|ميرندا|شراب شعير|energy drink|sports drink|orange soda|malt beverage
    water: ماء|مياه|water
    coconutwater: ماء جوز الهند|coconut water
    smoothie: سموذي|ميلك شيك فراوله|عصير موز|عصير افوكادو|smoothie|بينا كولادا|سلاش
    protein: واي بروتين|بروتين|protein powder|whey|whey protein|protein shake
    soup: شوربه|حساء|soup|رشوف|أفغوليمونو
    bread: عيش|bread|فوكاتشيا
    beans: بقوليات|bean|pinto bean|legume
    drink: مشروب|شراب|drink|beverage|حلو مر
    hotchocolate: شوكولاته ساخنه|كاكاو بالحليب|hot chocolate|hot cocoa|cocoa mix
    """

    private static let byPhrase: [String: String] = {
        var d: [String: String] = [:]
        for line in table.split(separator: "\n") {
            guard let c = line.firstIndex(of: ":") else { continue }
            let kind = line[..<c].trimmingCharacters(in: " ")
            for p in line[line.index(after: c)...].split(separator: "|") {
                let k = words(String(p)).joined(separator: " ")
                if !k.isEmpty, d[k] == nil { d[k] = kind }
            }
        }
        return d
    }()

    public static var kinds: [String] { table.split(separator: "\n").compactMap { $0.split(separator: ":").first?.trimmingCharacters(in: " ") } }

    /// Longest phrase wins. Arabic puts the dish first ("شوربة دجاج" is a soup); English puts it last
    /// ("chicken soup"), and USDA names put it before the first comma ("Soup, chicken").
    public static func kind(_ name: String) -> String? {
        let arabic = name.unicodeScalars.contains { (0x600...0x6FF).contains($0.value) }
        for part in name.split(whereSeparator: { ",،(-–".contains($0) }) {
            var w = words(String(part))
            if arabic {
                for i in w.indices {
                    for n in stride(from: min(4, w.count - i), through: 1, by: -1) {
                        if let k = find(w[i..<i + n]) { return k }
                    }
                }
            } else {
                if let i = w.firstIndex(where: { ["with", "in", "from", "without"].contains($0) }), i > 0 { w = Array(w[..<i]) }
                for end in stride(from: w.count, to: 0, by: -1) {
                    for n in stride(from: min(3, end), through: 1, by: -1) {
                        if let k = find(w[end - n..<end]) { return k }
                    }
                }
            }
        }
        return nil
    }

    /// The whole of a folded name is a kind of dish.
    static func isDish(_ t: String) -> Bool { find(words(t)[...]) != nil }
    private static func words(_ s: String) -> [String] { TextNorm.fold(s).split { !$0.isLetter && !$0.isNumber }.map(String.init) }

    private static func find(_ w: ArraySlice<String>) -> String? {
        if let k = byPhrase[w.joined(separator: " ")] { return k }
        guard let last = w.last, let first = w.first else { return nil }
        let head = w.dropLast()
        for (end, new) in [("ies", "y"), ("es", ""), ("s", ""), ("ات", "ه"), ("ات", "")] where last.count > end.count + 2 && last.hasSuffix(end) {
            if let k = byPhrase[(head + [String(last.dropLast(end.count)) + new]).joined(separator: " ")] { return k }
        }
        if first.hasPrefix("ال"), first.count > 4 {
            return byPhrase[w.map { $0.hasPrefix("ال") && $0.count > 4 ? String($0.dropFirst(2)) : $0 }.joined(separator: " ")]
        }
        return nil
    }
}

private extension StringProtocol {
    func trimmingCharacters(in c: Character) -> String {
        var s = Substring(self)
        while s.first == c { s = s.dropFirst() }
        while s.last == c { s = s.dropLast() }
        return String(s)
    }
}
