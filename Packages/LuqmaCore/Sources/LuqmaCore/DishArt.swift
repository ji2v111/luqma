/// Picks the drawing for a food name. Returns nil when nothing fits, and the app shows a plain icon.
/// The web app reads the same table (see web/build.js), so keep one `kind: phrase|phrase` per line.
public enum DishArt {
    static let table = """
    banana: موز|banana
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
    coconut: جوز هند|جوز الهند|coconut|coconut meat
    papaya: بابايا|papaya
    guava: جوافه|guava
    avocado: افوكادو|avocado
    driedfruit: زبيب|قراصيا|تين مجفف|مشمش مجفف|توت بري مجفف|فواكه مجففه|raisin|prune|dried fruit
    fruit: فواكه|فاكهه|سلطه فواكه|جاك فروت|دوريان|فاكهه النجمه|fruit|berry|fruit salad|jackfruit|durian|carambola
    dates: تمر|رطب|بلح|معجون تمر|date
    tomato: طماطم|بندوره|tomato|tomatoe
    cucumber: خيار|cucumber
    carrot: جزر|carrot
    lettuce: خس|ملفوف صيني|lettuce|romaine|pak choi|bok choy
    spinach: سبانخ|سلق|كيل|spinach|kale|chard|collard
    greens: صوص بيستو|pesto|جرجير|بقدونس|كزبره|نعناع|كرفس|كراث|بصل اخضر|سبيرولينا|arugula|parsley|coriander|cilantro|mint|spearmint|basil|celery|leek|scallion|seaweed
    cabbage: ملفوف|كرنب|cabbage|brussels sprout
    onion: بصل|onion|shallot
    garlic: ثوم|زنجبيل|garlic|ginger|ginger root
    potato: بطاطس|بطاطا|كاسافا|قلقاس|potato|potatoe|cassava|taro|yam|بطاطس مسلوقه|بطاطس مشويه|بطاطس بالكزبره
    mashed: بطاطس مهروسه|mashed potato|mashed potatoe
    sweetpotato: بطاطا حلوه|sweet potato|sweet potatoe
    fries: بطاطس مقليه|بطاطس ودجز|حلقات بصل|french fry|fries|wedges|hash brown
    broccoli: بروكلي|broccoli
    cauliflower: قرنبيط|زهره|cauliflower
    zucchini: كوسه|كوسا|zucchini|squash
    eggplant: باذنجان|eggplant|aubergine
    pepper: فلفل رومي|فلفل بارد|pepper|bell pepper|sweet pepper
    chili: فلفل حار|فلفل|chili|chilli|jalapeno|hot chili pepper
    corn: ذره|corn|sweet corn
    cornkernels: ذره معلبه|ذره حلوه|canned corn
    mushroom: فطر|مشروم|mushroom
    olives: زيتون|كبر|olive|caper
    pickles: مخلل|طرشي|pickle|gherkin
    peas: بازلاء|بازليا|pea|green pea
    greenbeans: فاصوليا خضراء|لوبيا خضراء|green bean|snap bean
    asparagus: هليون|asparagus
    beet: شمندر|بنجر|سلطه بنجر|beet|beetroot
    pumpkin: قرع|يقطين|pumpkin
    radish: فجل|لفت|radish|turnip
    artichoke: خرشوف|ارضي شوكي|artichoke
    grilledveg: خضار مشويه|خضار سوتيه|خضار|grilled vegetable|vegetable
    boiledeggs: بيض|بيض مسلوق|egg|boiled egg
    eggs: بيض مقلي|بيض بالجبن|بيض بالسجق|بيض بينديكت|fried egg
    eggwhite: بياض بيض|egg white
    omelet: اومليت|بيض اومليت|omelet|omelette|scrambled egg
    shakshuka: شكشوكه|بيض بالطماطم|shakshuka
    chicken: دجاج|صدر دجاج|مسحب دجاج|دجاج ترياكي|ديك رومي|لحم ديك رومي|chicken|turkey|poultry
    roastchicken: دجاج كامل|دجاج علي الفحم|دجاج شوايه|دجاج مشوي|دجاج تندوري|فخذ دجاج|سمان|بط|بط مشوي|شوايه|roast chicken|quail|duck|goose
    wings: جناح دجاج|اجنحه دجاج|اجنحه|wing
    friedchicken: بروستد|بروستد دجاج|مسحب دجاج مقلي|ستربس|ستربس دجاج|اسكالوب دجاج|كوردون بلو|fried chicken|broasted chicken|chicken strip|escalope|schnitzel
    nuggets: ناجت|ناجت دجاج|ناجت سمك|اصابع سمك|اصابع موزاريلا|nugget|fish stick|fish finger
    skewer: شيش طاووق|شيش|تكه دجاج|اوصال|اوصال لحم|تكه لحم|مشاوي|مشاوي مشكله|شيش كباب|tawook|skewer|mixed grill|tikka
    steak: ستيك|لحم بقري مشوي|steak|sirloin|tenderloin|ribeye
    lamb: لحم|لحم غنم|ريش غنم|ريش|حنيذ|لحم حاشي|لحم تيس|كراعين|lamb|mutton|goat|veal|camel|beef
    beefslices: روست بيف|بريسكت|بسطرمه|roast beef|brisket|pastrami|jerky
    minced: لحم مفروم|لحم بقري مفروم|لحم بقري|عقده|ground beef|minced beef|mince
    kebab: كباب|كفته|كباب لحم|kebab|kabob|kofta|meatball|كرات لحم
    liver: كبده|كبد|كلاوي|مقلقل|مقلقل لحم|liver|kidney
    salmon: سلمون|ساشيمي|سلمون مدخن|سلمون مشوي|salmon|sashimi
    fishgrilled: سمك|سمك مشوي|هامور|هامور مشوي|ماكريل|سردين|فيليه|fish|sardine|mackerel|tilapia|grouper|trout|snapper|cod|sea bass|herring|anchovy|halibut
    fishfried: سمك مقلي|سمك هامور مقلي|سمك صافي مقلي|فيش اند تشيبس|fried fish|fish and chips
    tuna: تونه|سلطه تونه|tuna
    shrimp: روبيان|جمبري|shrimp|prawn
    squid: بلح البحر|mussel|oyster|clam|scallop|اسكالوب بحري|كالاماري|حبار|calamari|squid|octopus|اخطبوط
    crab: سلطعون|لوبستر|استاكوزا|crab|lobster|crustacean|crayfish
    hotdog: هوت دوق|hot dog|hotdog
    sausage: نقانق|سجق|sausage|frankfurter|salami|sucuk|bratwurst|chorizo
    deli: مرتديلا|لانشون|mortadella|bologna|luncheon meat|ham
    kabsa: كبسه|كبسه دجاج|مضغوط|مضغوط دجاج|مجبوس|مجبوس دجاج|مدفون دجاج|kabsa|machboos
    kabsameat: كبسه لحم|كبسه حاشي|كبسه كفته|مجبوس لحم|مدفون لحم|منسف|قوزي|رز كابلي|عيش ابو لحم|mansaf
    mandi: مندي|مندي دجاج|مظبي|مظبي دجاج|نفر مندي دجاج|mandi
    mandimeat: مندي لحم|مندي حاشي|مظبي لحم|حنيذ لحم|زربيان|زربيان لحم|نفر مندي لحم
    biryani: برياني|biryani
    bukhari: بخاري|رز بخاري|bukhari
    maqluba: مقلوبه|maqluba
    shrimprice: كبسه روبيان|مجبوس روبيان|برياني روبيان|باييلا|paella
    fishrice: كبسه سمك|مجبوس سمك|صياديه|sayadieh
    rice: رز|ارز|rice|risotto|ريزوتو
    brownrice: رز بني|رز بالخلطه|مجدره|رز بري|brown rice|wild rice
    yellowrice: رز اصفر|رز مقلي|رز كبسه|fried rice|yellow rice
    jareesh: جريش|jareesh
    harees: هريس|عصيده|عصيد|harees|porridge
    saleeg: سليق|ساقو|saleeg
    qursan: قرصان|ثريد|فته|مبشور|شفوت|qursan
    margoog: مرقوق|margoog
    matazeez: مطازيز|matazeez
    hneini: حنيني|مفتوت|قشد|رنقينه|حيسه تمر|عفوسه|hneini
    masoub: معصوب|masoub
    areeka: عريكه|خبيصه|areeka
    mutabbaq: مطبق|مطبق لحم|بوريك|بيدا|حواوشي|كيش|mutabbaq|quiche
    bananamutabbaq: مطبق موز
    samosa: سمبوسه|فطاير سبانخ|فطاير|سمبوسك|samosa|sambosa
    springroll: سبرنق رول|spring roll|egg roll|مسخن رول
    foul: فول|قلابه|فول مدمس|ful|fava bean|broadbean
    tamees: تميس|خبز ملوح|خبز نان|خبز مفرود|خبز براتا|فطير|tamees|naan|paratha|flatbread
    hummus: حمص بالطحينه|مسبحه|فته حمص|hummus
    mutabbal: متبل|بابا غنوج|baba ghanoush
    labneh: لبنه|labneh
    garlicsauce: صلصه ثوميه|ثوميه|توميه|garlic sauce
    tahini: طحينه|صوص طحينه|tahini
    peanutbutter: زبده فول سوداني|زبده لوز|peanut butter|almond butter|nut butter
    nutella: نوتيلا|شوكولاته قابله للدهن|nutella|hazelnut spread|chocolate spread
    honey: عسل|شراب القيقب|دبس|شراب ذره|دبس تمر|دبس قصب|كراميل|honey|syrup|molasses|caramel
    jam: مربي|شراب جرينادين|jam|jelly|marmalade|preserve
    ketchup: كاتشب|صلصه طماطم|معجون طماطم|صوص باربكيو|دبس رمان|ketchup|catsup|tomato sauce|tomato paste|tomato product|barbecue sauce
    chilisauce: دقوس|شطه|سحاوق|هريسه حاره|صوص سويت تشيلي|صوص سريراتشا|صوص بافلو|محمره|سلطه حاره|salsa|hot sauce|sriracha|harissa
    mustard: خردل|عمبه|mustard
    mayo: مايونيز|صوص رانش|صلصه سلطه رانش|صوص سيزر|صوص الجبن|mayonnaise|mayo|salad dressing|ranch dressing|dressing
    soysauce: صوص صويا|صوص ترياكي|صوص سمك|soy sauce|teriyaki sauce|worcestershire
    oil: زيت|سمن|خل|صلصه خل وزيت|oil|ghee|vinegar
    butter: زبده|مارجرين|butter|margarine
    taboula: تبوله|tabbouleh|taboula
    fattoush: فتوش|fattoush
    salad: سلطه|سلطه خضراء|سلطه يونانيه|سلطه جرجير|salad
    caesar: سلطه سيزر|caesar salad
    yogurtcucumber: سلطه زبادي بالخيار|سلطه روب|tzatziki
    coleslaw: كول سلو|سلطه كول سلو|سلطه بطاطس|كيمتشي|coleslaw|kimchi
    grapeleaves: ورق عنب|كبيبه حائل|ممبار|grape leaves|grape leaf
    stuffedzucchini: محشي|محشي كوسا|كوسا باللبن
    stuffedpepper: محشي فلفل|محشي مشكل|stuffed pepper
    molokhia: ملوخيه|سبانخ باللحم|بالاك بانير|molokhia
    okra: باميه|okra
    vegstew: ايدام خضار|ايدام|مشكل خضار باللحم|فاصوليا خضراء باللحم|قرع باللحم|بازلاء باللحم|كاري خضار|vegetable stew
    chickenstew: ايدام دجاج|طاجن دجاج|دجاج كونغ باو|دجاج حامض حلو|chicken stew
    meatstew: سلته|فحسه|طاجن لحم|بطاطس باللحم|كرشه|نهاري|كراهي|كراهي لحم|طنجيه|لحم بالصوص البني|بيف ستروجانوف|كفته بالبطاطس|كفته داوود باشا|كاري لحم|تشيلي كون كارني|لحم بالبروكلي|stew|goulash
    curry: كاري|كاري دجاج|كورما|كورما دجاج|دال|دال عدس|curry
    butterchicken: دجاج بالزبده|دجاج تكا ماسالا|butter chicken|tikka masala
    moussaka: مسقعه|باذنجان مقلي|محشي باذنجان|moussaka
    koshari: كشري|koshari
    bechamel: مكرونه بشاميل|مكرونه بالبشاميل|ماك اند تشيز|بطاطس بالفرن|macaroni and cheese|mac and cheese|casserole
    lasagna: لازانيا|lasagna|lasagne
    spaghetti: سباغيتي|سباغيتي بولونيز|مكرونه باللحم|spaghetti|bolognese
    alfredo: مكرونه الفريدو|مكرونه وايت صوص|مكرونه بيستو|مكرونه بالجبن|alfredo|fettuccine
    redpasta: مكرونه بالصلصه|مكرونه بينك صوص|مكرونه ارابياتا|رافيولي|نوكي|ravioli|gnocchi
    pasta: معكرونه|مكرونه|سلطه معكرونه|pasta|macaroni|penne|noodle pasta
    noodles: نودلز|اندومي|رامن|شعيريه|تشاو مين|باد تاي|noodle|ramen|vermicelli
    falafel: فلافل|طعميه|falafel
    falafelwrap: ساندويتش فلافل|راب فلافل|falafel wrap
    wrap: شاورما|راب|بوريتو|تورتيلا دجاج|صاروخ|كباب اسكندر|shawarma|wrap|burrito|gyro
    shawarmaplate: شاورما عربي|شاورما دجاج صحن|شاورما لحم صحن|shawarma plate
    kibbeh: كبه|كبه مقليه|بطاطس كروكيت|kibbeh|croquette
    zaatarbread: مناقيش|مناقيش زعتر|زعتر|زعتر بالزيت|كمون|zaatar
    cheesebread: مناقيش جبن|مناقيش لبنه|فطاير جبن|فطير بالجبن|فطاير لحم|مناقيش لحم|كالزوني|cheese bread
    toast: خبز ابيض|توست|توست محمص|فرنش توست|شابوره|خبز البريوش|خبز بيض|toast|white bread|rusk
    browntoast: خبز اسمر|خبز الجاودار|خبز شوفان|خبز نخاله|خبز ذره|brown bread|rye bread|whole wheat bread
    pita: خبز|خبز عربي|خبز تورتيلا|خبز شباتي|خبز رقاق|خبز صاج|لحوح|pita|tortilla|chapati
    brownpita: خبز بر|خبز عربي بر|خبز الشعير|خبز قرصان
    samoli: خبز صامولي|صامولي|خبز فرنسي|خبز ايطالي|baguette|french bread|roll
    croissant: كرواسون|croissant
    bagel: بيقل|كعك بالسمسم|bagel
    bun: خبز البرجر|خمير|خبز محلي|مافن انجليزي|bun|english muffin|biscuit bread
    burger: برجر|برجر لحم|burger|hamburger|cheeseburger
    chickenburger: برجر دجاج|برجر سمك|برجر نباتي|chicken burger|fish burger|chicken sandwich
    sandwich: ساندويتش|كلوب ساندويتش|افوكادو توست|sandwich|sub
    pizza: بيتزا|pizza
    pepperoni: بيتزا بيبروني|بيتزا ببروني|pepperoni pizza|pepperoni
    taco: تاكو|taco
    sushi: سوشي|كيمباب|sushi
    stirfry: فاهيتا|سجق اسكندراني|كبده اسكندراني|stir fry|fajita|chow mein
    quesadilla: كيساديا|مسخن|بسطيله|quesadilla
    nachos: ناتشوز|تورتيلا شيبس|nacho|tortilla chip|corn chip
    sweet: كنافه|حلا|حلوي|بلاليط|knafeh|kunafa|dessert
    basbousa: بسبوسه|هريسه حلو|نموره|basbousa
    baklava: بقلاوه|وربات|baklava
    luqaimat: لقيمات|عوامه|بلح الشام|مشبك|خنفروش|زلابيه|dumpling dessert
    maamoul: معمول|غريبه|كعك العيد|مقرود|بيتي فور|maamoul|shortbread
    kleija: كليجا|قطايف|كعك|kleija
    umali: ام علي|حلاوه الجبن|عاشوراء|umm ali|bread pudding
    pudding: مهلبيه|كاسترد|سحلب|بودينج|بودينج شيا|pudding|custard
    ricepudding: رز بحليب|rice pudding
    flan: كريم كراميل|creme caramel|flan
    chocolatecake: كيك شوكولاته|مولتن كيك|كب كيك|chocolate cake|fudge cake
    cheesecake: تشيز كيك|سان سباستيان|cheesecake
    datecake: كيك تمر|كيك انجليزي|تيراميسو|كيكه لوتس|كيكه الجزر|كيكه العسل|tiramisu|carrot cake|fruitcake|gingerbread
    cake: كيك|كيكه|ريد فيلفت|cake
    donut: دونات|سينابون|كيك بوبس|donut|doughnut|cinnamon roll|sweet roll
    icecream: ايس كريم|جيلاتو|فروزن يوغرت|سوربيه|موتشي|ساندويتش ايس كريم|ice cream|gelato|frozen yogurt|sorbet|sherbet
    chocolate: شوكولاته|شوكولاته بالحليب|بروتين بار|شوكولاته بالبندق|chocolate|chocolate bar|protein bar|candy bar|milk chocolate
    darkchocolate: شوكولاته داكنه|كاكاو|ترافل شوكولاته|dark chocolate|cocoa|cocoa powder|truffle
    cookies: كوكيز|cookie
    biscuits: بسكويت|ويفر|برازق|biscuit|wafer|graham cracker
    crackers: كراكرز|كعك رز|cracker|rice cake|crispbread
    brownie: براونيز|brownie
    pancakes: بان كيك|تشباب|pancake
    crepe: كريب|crepe
    waffle: وافل|waffle
    muffin: مافن|كب كيك فانيلا|muffin|cupcake
    pie: فطيره تفاح|تارت|pie|tart|strudel|pastry
    popcorn: فشار|popcorn
    chips: شيبس|بطاطس شيبس|رقايق الذره بالجبن|chip|crisp|potato chip|puff
    pretzel: برتزل|pretzel
    marshmallow: مارشميلو|marshmallow
    candy: حلوي صلبه|جيلي بين|علكه|راحه الحلقوم|candy|candies|gum|gummy|jellybean
    jello: جيلي|gelatin|gelatin dessert
    halawa: حلاوه طحينيه|حلاوه|halva|halavah|halawa
    cheeseslices: جبن شرايح|جبن شيدر|جبن مثلثات|cheese|cheese slice|processed cheese|cheddar
    hardcheese: جبن|جبن سويسري|جبن جودا|جبن بارميزان|جبن قشقوان|parmesan|swiss cheese|gouda|emmental
    feta: جبن فيتا|جبن حلومي|جبن نابلسي|جبن عكاوي|جبن ماعز|feta|halloumi|goat cheese
    mozzarella: جبن موزاريلا|موزاريلا|mozzarella
    cottage: جبن قريش|جبن ريكوتا|cottage cheese|ricotta
    creamcheese: جبن كريمي|قشطه|كريمه حامضه|كريمه|cream cheese|cream|sour cream|whipped cream
    yogurt: زبادي|روب|yogurt|yoghurt
    milk: حليب|حليب نوق|milk
    chocomilk: حليب شوكولاته|ميلك شيك شوكولاته|ميلك شيك|موكا|chocolate milk|milkshake|shake|mocha
    laban: لبن|لبن عيران|كفير|شاكريه|كبه لبنيه|ششبرك|laban|buttermilk|kefir|ayran
    nutmilk: سوبيا|حليب لوز|حليب صويا|حليب شوفان|حليب جوز الهند|حليب مكثف|almond milk|soymilk|soy milk|oat milk|coconut milk|rice milk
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
    sugar: سكر|ملح|طحين|دقيق|كرياتين|كازين|حليب بودره|sugar|salt|flour|sweetener|baking powder
    brownsugar: سكر بني|قرفه|كركم|زعفران|ماس جينر|brown sugar|cinnamon|turmeric|spice
    oats: شوفان|اوفرنايت اوتس|بارفيه جرانولا|اساي بول|زبادي بالعسل|oat|oatmeal|overnight oat|acai bowl
    cornflakes: كورن فليكس|رقايق ارز|corn flake|cornflake|cereal|flake
    granola: جرانولا|موسلي|granola|muesli|granola bar
    quinoa: كينوا|سلطه كينوا|quinoa
    bulgur: برغل|فريك|bulgur|freekeh
    couscous: كسكس|couscous
    barley: شعير|barley|farro|wheat
    lentils: عدس|عدس بحامض|lentil
    chickpeas: حمص|حمص حب|بليله|ترمس|chickpea|garbanzo bean|lupin
    kidneybeans: فاصوليا حمراء|فاصوليا|kidney bean
    whitebeans: فاصوليا بيضاء|لوبيا|فول صويا|white bean|navy bean|cowpea|soybean
    blackbeans: فاصوليا سوداء|black bean
    edamame: ادامامي|فول اخضر|edamame
    tofu: توفو|تمبيه|ميسو|tofu|tempeh
    lentilsoup: شوربه عدس|شوربه قرع|lentil soup
    oatsoup: شوربه شوفان|شوربه حب|حريره|شوربه سمك|شوربه كوارع|oat soup
    tomatosoup: شوربه طماطم|tomato soup
    chickensoup: شوربه دجاج|شوربه خضار|شوربه ذره|مرق|مرق دجاج|شوربه بصل|chicken soup|chicken noodle soup|broth|stock|bouillon
    mushroomsoup: شوربه فطر|شوربه بروكلي|mushroom soup|cream soup
    coffee: قهوه|امريكانو|قهوه سوداء|كولد برو|قهوه بارده|coffee|americano|cold brew
    espresso: اسبريسو|قهوه تركيه|espresso|turkish coffee
    arabiccoffee: قهوه عربيه|arabic coffee
    latte: لاتيه|فلات وايت|كورتادو|سبانش لاتيه|قهوه نسكافيه|نسكافيه|latte|flat white|cortado
    cappuccino: كابتشينو|كراميل ماكياتو|cappuccino|macchiato
    icedlatte: ايس لاتيه|ايس امريكانو|فرابتشينو|iced latte|iced coffee|frappe|frappuccino
    karak: شاي بالحليب|كرك|شاي عدني|karak|milk tea|chai
    tea: شاي|شاي مثلج|كركديه|بابونج|tea|iced tea|black tea
    greentea: شاي اخضر|شاي ماتشا|ماتشا|green tea|matcha
    orangejuice: عصير برتقال|orange juice
    mangojuice: عصير مانجو|قمر الدين|عصير كوكتيل|mango juice|nectar
    lemonade: ليمون بالنعناع|عصير ليمون|عصير ليمونادة|ماء بالليمون|lemonade|lemon juice|lime juice
    applejuice: عصير تفاح|عصير اناناس|عصير قصب|عصير|apple juice|pineapple juice|juice
    berryjuice: فيمتو|عصير رمان|عصير توت|عصير فراوله|عصير بطيخ|جلاب|cranberry juice|pomegranate juice|berry juice|juice cocktail|fruit punch|punch
    grapejuice: عصير عنب|grape juice
    carrotjuice: عصير جزر|carrot juice
    tomatojuice: عصير طماطم|tomato juice|vegetable juice
    cola: كولا|كولا دايت|بيبسي|تمر هندي|عرقسوس|cola|coke|pepsi|root beer
    soda: سفن اب|سبرايت|مياه غازيه|soda|lemon lime soda|tonic water|sparkling water|sprite|7up
    energy: مشروب طاقه|مشروب رياضي|ميرندا|شراب شعير|energy drink|sports drink|orange soda|malt beverage
    water: ماء|مياه|water
    coconutwater: ماء جوز الهند|coconut water
    smoothie: سموذي|ميلك شيك فراوله|عصير موز|عصير افوكادو|smoothie
    protein: واي بروتين|بروتين|protein powder|whey|whey protein|protein shake
    soup: شوربه|حساء|soup
    bread: عيش|bread
    beans: بقوليات|bean|pinto bean|legume
    drink: مشروب|شراب|drink|beverage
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
