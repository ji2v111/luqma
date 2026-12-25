import Foundation

public enum RecipeTag: String, CaseIterable, Sendable, Identifiable {
    case breakfast = "فطور", main = "وجبة رئيسية", snack = "سناك", highProtein = "بروتين عالي", vegetarian = "نباتي", quick = "سريعة"
    public var id: String { rawValue }
}

public struct CatalogRecipe: Identifiable, Sendable {
    public var recipe: Recipe
    public var tags: [RecipeTag]
    public var minutes: Int
    public init(recipe: Recipe, tags: [RecipeTag], minutes: Int) { self.recipe = recipe; self.tags = tags; self.minutes = minutes }
    public var id: String { recipe.id }
}

public enum Catalog {
    /// name | tags | minutes | servings | ingredient=grams; … | step; …   Nutrition is computed from the ingredients.
    static let source = """
    شوفان بالموز والعسل|فطور,نباتي,سريعة|10|1|شوفان جاف=50;حليب قليل الدسم=200;موز=100;عسل=10;لوز=10|اطبخ الشوفان مع الحليب 5 دقائق;أضف الموز والعسل واللوز
    أومليت الخضار|فطور,بروتين عالي,نباتي,سريعة|12|1|بيض مسلوق=100;بياض بيض=66;سبانخ=30;طماطم=60;جبن فيتا=20;زيت زيتون=5|اخفق البيض مع البياض;شوّح السبانخ والطماطم بالزيت;أضف البيض ثم الجبن واطوه
    شكشوكة خفيفة|فطور,نباتي|20|2|بيض مسلوق=200;طماطم=400;بصل=80;فلفل رومي=100;زيت زيتون=13|شوّح البصل والفلفل;أضف الطماطم حتى تتسبك;اكسر البيض فوقها وغطها 5 دقائق
    توست أفوكادو وبيض|فطور,نباتي,سريعة|10|1|خبز أسمر=56;أفوكادو=60;بيض مسلوق=100;ليمون=10|حمّص الخبز;اهرس الأفوكادو مع الليمون;ضع البيض فوقه
    زبادي يوناني بالفراولة|فطور,سناك,بروتين عالي,نباتي,سريعة|5|1|زبادي يوناني=200;فراولة=100;عسل=10;جوز عين الجمل=12|ضع الزبادي في صحن;أضف الباقي فوقه
    فول بزيت الزيتون|فطور,نباتي,سريعة|10|1|فول مدمس=220;زيت زيتون=5;طماطم=60;خبز عربي بر=64|سخن الفول;أضف الطماطم والزيت;قدمه مع الخبز
    لبنة وخيار بخبز البر|فطور,نباتي,سريعة|5|1|لبنة=50;خيار=100;خبز عربي بر=64;زيتون=15|افرد اللبنة على الخبز;أضف الخيار والزيتون
    كبسة دجاج خفيفة|وجبة رئيسية,بروتين عالي|50|4|صدر دجاج مشوي=600;رز بسمتي مطبوخ=700;طماطم=200;بصل=120;جزر=100;زيت زيتون=20|شوّح البصل والبهارات;أضف الدجاج والطماطم والماء حتى ينضج;أضف الرز واطبخه 20 دقيقة
    دجاج مشوي وبطاطا حلوة|وجبة رئيسية,بروتين عالي|35|2|صدر دجاج مشوي=320;بطاطا حلوة=360;بروكلي مطبوخ=250;زيت زيتون=14|تبّل الدجاج;اشوِ الدجاج والبطاطا 25 دقيقة على 200°;قدمه مع البروكلي
    سلمون بالليمون والكينوا|وجبة رئيسية,بروتين عالي|25|2|سلمون مطبوخ=280;كينوا مطبوخة=300;سبانخ=80;ليمون=30;زيت زيتون=7|اشوِ السلمون 12 دقيقة;اخلط الكينوا بالسبانخ والليمون;قدمهما معًا
    ستيك وبطاطس وسلطة|وجبة رئيسية,بروتين عالي|30|2|ستيك لحم=300;بطاطس مشوية=350;سلطة خضراء=240;زيت زيتون=10|اشوِ البطاطس;اشوِ الستيك 4 دقائق لكل جهة;قدمه مع السلطة
    معكرونة بالتونة|وجبة رئيسية,بروتين عالي,سريعة|20|2|معكرونة مطبوخة=320;تونة معلبة بالماء=200;طماطم=250;زيتون=30;زيت زيتون=14|اسلق المعكرونة;اطبخ الطماطم بالزيت;أضف التونة والزيتون والمعكرونة
    رز وروبيان بالخضار|وجبة رئيسية,بروتين عالي,سريعة|25|2|روبيان مطبوخ=300;رز بني مطبوخ=350;فلفل رومي=120;جزر=80;زيت نباتي=14|شوّح الخضار;أضف الروبيان 3 دقائق;أضف الرز وقلّب
    شوربة عدس وخبز|وجبة رئيسية,نباتي|30|3|عدس مطبوخ=500;جزر=100;بصل=100;زيت زيتون=14;خبز عربي بر=130|اطبخ الخضار والعدس بالماء;اخلطها;قدمها مع الخبز
    سلطة حمص وفيتا|وجبة رئيسية,نباتي,سريعة|10|2|حمص حب مطبوخ=330;خيار=150;طماطم=150;جبن فيتا=60;زيت زيتون=14|قطع الخضار;اخلط كل المكونات
    راب دجاج|وجبة رئيسية,بروتين عالي,سريعة|15|1|خبز تورتيلا=60;صدر دجاج مشوي=130;خس=30;طماطم=50;زبادي يوناني=40|قطع الدجاج;افرد الزبادي على الخبز;أضف الباقي ولفه
    كباب بيتي وبرغل|وجبة رئيسية,بروتين عالي|35|3|لحم بقري مفروم مطبوخ=330;برغل مطبوخ=450;سلطة زبادي بالخيار=300;بصل=60|اخلط اللحم بالبصل وشكّله;اشوه 12 دقيقة;قدمه مع البرغل والزبادي
    جريش باللحم|وجبة رئيسية|60|4|جريش=900;لحم غنم مطبوخ=240;بصل=100;سمن=13|اطبخ الجريش;أضف اللحم المطبوخ;زيّنه بالبصل المقلي بالسمن
    بول فاصوليا وأفوكادو|وجبة رئيسية,نباتي|20|2|فاصوليا حمراء=300;رز بني مطبوخ=300;أفوكادو=120;ذرة=120;طماطم=100|سخن الفاصوليا والذرة;رتب المكونات فوق الرز
    سمك مشوي ورز|وجبة رئيسية,بروتين عالي|30|2|سمك مشوي=340;رز أبيض مطبوخ=320;كوسة=250;زيت زيتون=14|تبّل السمك واشوه 15 دقيقة;شوّح الكوسة;قدمها مع الرز
    تفاح وزبدة فول سوداني|سناك,نباتي,سريعة|3|1|تفاح=180;زبدة فول سوداني=20|قطع التفاح;غمسه بالزبدة
    تمر ولوز|سناك,نباتي,سريعة|1|1|تمر=28;لوز=15|قدمها معًا
    سموذي بروتين|سناك,بروتين عالي,نباتي,سريعة|5|1|واي بروتين=30;موز=100;حليب قليل الدسم=250|اخلط كل المكونات
    جبن قريش وفواكه|سناك,بروتين عالي,نباتي,سريعة|3|1|جبن قريش=180;خوخ=120|قطع الخوخ;ضعه فوق الجبن
    حمص وجزر|سناك,نباتي,سريعة|3|1|حمص بالطحينة=60;جزر=120|قطع الجزر;غمسه بالحمص
    """

    public static func load(_ db: FoodDatabase) -> [CatalogRecipe] {
        source.split(separator: "\n").compactMap { line in
            let p = line.trimmingCharacters(in: .whitespaces).components(separatedBy: "|")
            guard p.count == 6, let min = Int(p[2]), let servings = Double(p[3]) else { return nil }
            let ing = p[4].components(separatedBy: ";").compactMap { s -> Portion? in
                let kv = s.components(separatedBy: "=")
                guard kv.count == 2, let g = Double(kv[1]), let f = db.named(kv[0]), let i = f.gramServingIndex else { return nil }
                return Portion(id: kv[0], food: f, servingIndex: i, quantity: g)
            }
            guard ing.count == p[4].components(separatedBy: ";").count else { return nil }
            return CatalogRecipe(recipe: Recipe(id: "cat:" + p[0], name: p[0], servings: servings, ingredients: ing, steps: p[5].components(separatedBy: ";")),
                                 tags: p[1].components(separatedBy: ",").compactMap(RecipeTag.init(rawValue:)), minutes: min)
        }
    }
}

public struct PlanOptions: Sendable {
    public var vegetarian = false, quickOnly = false
    public init() {}
}

public enum Planner {
    /// Breakfast, lunch, dinner and a snack per day. Tries combinations and keeps the one closest to
    /// the calorie and protein goals, with a penalty for recipes already used that week.
    public static func plan(days: [String], goal: (String) -> Nutrients, catalog: [CatalogRecipe], options: PlanOptions, seed: UInt64) -> [PlannedMeal] {
        var rng = SplitMix(state: seed)
        let ok = catalog.filter { (!options.vegetarian || $0.tags.contains(.vegetarian)) && (!options.quickOnly || $0.tags.contains(.quick)) }
        let b = ok.filter { $0.tags.contains(.breakfast) }, m = ok.filter { $0.tags.contains(.main) }, s = ok.filter { $0.tags.contains(.snack) }
        guard !b.isEmpty, !m.isEmpty, !s.isEmpty else { return [] }
        let sizes = [0.75, 1, 1.25, 1.5, 2]
        var used: [String: Int] = [:], out: [PlannedMeal] = []
        for day in days {
            let g = goal(day)
            var best: (Double, [(Recipe, Double)])?
            for _ in 0..<600 {
                let pick = [b, m, m, s].map { $0.randomElement(using: &rng)!.recipe }
                if m.count > 1 && pick[1].id == pick[2].id { continue }
                let q = pick.map { _ in sizes.randomElement(using: &rng)! }
                let t = zip(pick, q).map { $0.perServing * $1 }.total()
                let score = abs(t.calories - g.calories) / g.calories * 3 + max(0, g.protein - t.protein) / max(g.protein, 1)
                    + pick.map { Double(used[$0.id] ?? 0) * 0.08 }.reduce(0, +) + q.map { abs($0 - 1) * 0.03 }.reduce(0, +)
                if best == nil || score < best!.0 { best = (score, Array(zip(pick, q))) }
            }
            for (i, r) in (best?.1 ?? []).enumerated() {
                used[r.0.id, default: 0] += 1
                out.append(PlannedMeal(date: day, meal: i, recipe: r.0, servings: r.1))
            }
        }
        return out
    }

    /// Ingredients of the given meals added up in grams.
    public static func groceries(_ meals: [PlannedMeal]) -> [(name: String, grams: Double)] {
        var t: [String: Double] = [:]
        for m in meals {
            for p in m.recipe.ingredients {
                let mult = p.food.servings.indices.contains(p.servingIndex) ? p.food.servings[p.servingIndex].multiplier : 1
                t[p.food.name, default: 0] += p.quantity * mult * 100 * m.servings / max(m.recipe.servings, 0.01)
            }
        }
        return t.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// Recipes that fit what is left of the day, best protein match first.
    public static func suggestions(_ catalog: [CatalogRecipe], remaining: Nutrients, limit: Int = 4) -> [CatalogRecipe] {
        guard remaining.calories > 80 else { return [] }
        return catalog.filter { $0.recipe.perServing.calories <= remaining.calories * 1.05 }
            .sorted { score($0, remaining) < score($1, remaining) }.prefix(limit).map { $0 }
    }
    private static func score(_ c: CatalogRecipe, _ r: Nutrients) -> Double {
        let n = c.recipe.perServing
        let aim = min(r.calories, 650)
        return abs(aim - n.calories) / aim + max(0, min(r.protein, 45) - n.protein) / 45
    }
}

struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
