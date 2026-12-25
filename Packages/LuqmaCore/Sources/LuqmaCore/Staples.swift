/// The food people mean by a bare everyday word: "رز" is cooked white rice, not the brand or dish that happens to rank first.
/// Must stay in step with web/src/staples.js.
enum Staples {
    /// Exact food name = the words that mean it, folded.
    static let table = """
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
    """
    static let names: [String: String] = Dictionary(table.split(separator: "\n").flatMap { line -> [(String, String)] in
        let p = line.split(separator: "=")
        return p[1].split(separator: " ").map { (String($0), String(p[0])) }
    }, uniquingKeysWith: { a, _ in a })

    /// Also with the Arabic article, which `stem` leaves on short words such as "الرز".
    static func name(_ w: String) -> String? { names[w] ?? (w.hasPrefix("\u{0627}\u{0644}") ? names[String(w.dropFirst(2))] : nil) }

    /// "بصلة" → "بصل", "تمرات" → "تمر": one piece of something named in bulk.
    static func bulk(_ w: String) -> String {
        for end in ["\u{0627}\u{062A}", "\u{0647}"] where w.hasSuffix(end) && w.count - end.count >= 3 { return String(w.dropLast(end.count)) }
        return w
    }
}
