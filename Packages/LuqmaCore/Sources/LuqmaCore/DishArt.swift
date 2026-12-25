/// Picks the closest dish drawing for a food name. Returns nil when nothing fits, and the app shows a plain icon.
public enum DishArt {
    private static let rules: [(String, [String])] = [
        ("drink", ["قهوه", "شاي", "كابتشينو", "لاتيه", "نسكافيه", "coffee", "tea", "latte", "cappuccino", "espresso"]),
        ("sweet", ["كنافه", "بسبوسه", "بقلاوه", "معمول", "كيك", "لقيمات", "حلا", "kunafa", "cake", "dessert", "baklava"]),
        ("soup", ["شوربه", "حساء", "soup"]),
        ("salad", ["سلطه", "تبوله", "فتوش", "خيار", "خس", "salad", "tabbouleh", "lettuce", "cucumber"]),
        ("eggs", ["بيض", "شكشوكه", "اومليت", "egg", "omelet", "shakshuka"]),
        ("wrap", ["شاورما", "ساندويتش", "صاروخ", "برجر", "مطبق", "shawarma", "sandwich", "wrap", "burger", "burrito"]),
        ("skewer", ["شيش", "كباب", "اوصال", "تكه", "مشكل مشوي", "tawook", "kebab", "skewer"]),
        ("salmon", ["سلمون", "سمك", "تونه", "روبيان", "صياديه", "salmon", "fish", "tuna", "shrimp"]),
        ("kabsa", ["كبسه", "برياني", "مندي", "مظبي", "بخاري", "مقلوبه", "مجبوس", "kabsa", "biryani", "mandi", "machboos"]),
        ("chicken", ["دجاج", "لحم", "ستيك", "كفته", "chicken", "beef", "steak", "lamb", "turkey", "meat"]),
        ("oats", ["شوفان", "كورن فليكس", "جرانولا", "oat", "granola", "cereal", "muesli"]),
        ("beans", ["فول", "حمص", "عدس", "فاصوليا", "bean", "chickpea", "lentil", "hummus"]),
        ("yogurt", ["زبادي", "لبنه", "لبن", "حليب", "جبن", "yogurt", "yoghurt", "labneh", "milk", "cheese"]),
        ("bread", ["خبز", "تميس", "توست", "صامولي", "فطيره", "بيتزا", "bread", "toast", "pita", "pizza"]),
        ("rice", ["رز", "ارز", "جريش", "rice", "jareesh"]),
        ("dates", ["تمر", "رطب", "date", "dates"]),
        ("fruit", ["موز", "تفاح", "برتقال", "فراوله", "توت", "عنب", "بطيخ", "مانجو", "فواكه", "banana", "apple", "orange", "berries", "strawberry", "grape", "mango", "fruit"]),
    ]
    private static let folded = rules.map { k, w in (k, w.map(TextNorm.fold)) }

    /// The first word of a dish name matters most ("شوربة دجاج" is a soup), so the earliest match wins.
    public static func kind(_ name: String) -> String? {
        let words = TextNorm.fold(name).split { !$0.isLetter }.map(String.init)
        for (i, w) in words.enumerated() {
            let two = i + 1 < words.count ? w + " " + words[i + 1] : w
            for (k, keys) in folded where keys.contains(where: { $0.contains(" ") ? two == $0 : same(w, $0) }) { return k }
        }
        return nil
    }
    private static func same(_ w: String, _ k: String) -> Bool { w == k || w == "ال" + k || w == k + "s" || w == k + "ات" }
}
