// The food people mean by a bare everyday word. Must stay in step with Packages/LuqmaCore/Sources/LuqmaCore/Staples.swift.
// Exact food name = the words that mean it, folded.
export const TABLE = `
بيض مسلوق=بيض بيضه بيضات egg eggs
رز أبيض مطبوخ=رز ارز rice
خبز عربي أبيض=خبز خبزه bread
خبز أبيض=توست toast
صدر دجاج مشوي=دجاج chicken
لحم بقري مشوي=لحم beef meat
سمك مشوي=سمك fish
حليب كامل الدسم=حليب milk
زبادي كامل الدسم=زبادي روب yogurt yoghurt
جبن شرائح=جبن جبنه cheese
شوفان جاف=شوفان oats oatmeal
فول مدمس=فول
عدس مطبوخ=عدس lentils
حمص بالطحينة=حمص hummus
تونة معلبة بالماء=تونه تونا tuna
سلطة خضراء=سلطه salad
قهوة سوداء=قهوه coffee
شاي بدون سكر=شاي tea
شوكولاتة بالحليب=شوكولاته شوكولا chocolate
زيت زيتون=زيت oil
زبدة=زبده butter
مكسرات مشكلة=مكسرات nuts
مكرونة بالصلصة=مكرونه معكرونه باستا pasta
كبسة دجاج=كبسه kabsa
شاورما دجاج=شاورما shawarma
برجر لحم=برجر همبرجر burger
بيتزا مارغريتا=بيتزا pizza
شوربة عدس=شوربه
عصير برتقال=عصير juice
كيك فانيلا=كيك كيكه cake
آيس كريم فانيلا=ايسكريم بوظه
بطاطس مسلوقة=بطاطس بطاط بطاطا potato potatoes
فراولة=فراوله strawberry strawberries
روبيان مطبوخ=روبيان جمبري shrimp
ستيك لحم=ستيك steak
موز=موز موزه banana bananas
تفاح=تفاح تفاحه apple apples
برتقال=برتقال برتقاله orange oranges
تمر=تمر تمره dates
لبن=لبن laban
ماء=ماء مويه water
`.trim();
export const STAPLES = new Map(TABLE.split('\n').flatMap(l => { const [name, w] = l.split('='); return w.split(' ').map(x => [x, name]); }));
/** "بصلة" → "بصل", "تمرات" → "تمر": one piece of something named in bulk. */
export const bulk = w => { for (const end of ['ات', 'ه']) if (w.endsWith(end) && w.length - end.length >= 3) return w.slice(0, -end.length); return w; };
