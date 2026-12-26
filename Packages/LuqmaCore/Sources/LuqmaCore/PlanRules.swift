import Foundation

/// What a person can leave out of the plan, and how the kitchens are grouped. The website reads both tables from this file.
public enum PlanRules {
    /// id | name | words that mark an ingredient; a word after "-" keeps an ingredient in. Ordered by how often people leave it out.
    static let foods = """
    red|لحوم حمراء|لحم ستيك كبدة كلاوي سجق مرقاز بسطرمة مقانق كوارع كرشة لسان ضلوع سلامي باسترامي مورتديلا -دجاج -ديك -سلطعون
    bird|دجاج وطيور|دجاج ديك بط سمان حمام فرخة
    fish|سمك|سمك تونة سلمون هامور سردين أنشوفة ماكريل ميد رنجة بلطي قاروص بونيتو كافيار
    sea|مأكولات بحرية|روبيان كالاماري سلطعون محار حبار أخطبوط اسكالوب لوبستر كركند بحرية
    egg|بيض|بيض بيضة مايونيز
    milk|حليب وأجبان|حليب جبن جبنة زبادي لبن لبنة قشطة زبدة سمن كريمة كشك أقط قيمر حلوم موزاريلا بارميزان ريكوتا بانير دلسي كاسترد بروتين -هند -الهند -لوز -صويا -سوداني -شوفان -نباتية -كاكاو
    gluten|قمح وجلوتين|خبز طحين دقيق معكرونة برغل كسكس جريش بر سميد شعيرية كرواسون بسكويت توست فريكة نودلز تورتيلا شعير كيك عجينة فيلو بقسماط كعك جاودار الجاودار قمح رقاق لازانيا نوكي أودون سوبا رامن صويا غرانولا كورن -ذرة -رز -أرز -حمص -لوز -تابيوكا -حليب -فول
    nuts|مكسرات|لوز جوز فستق كاجو بندق صنوبر مكسرات بيكان برالين -هند -الهند -طيب -الطيب
    peanut|فول سوداني|سوداني
    onion|بصل|بصل كراث شالوت
    garlic|ثوم|ثوم
    chili|فلفل حار|حار حارة سريراتشا هريسة شطة هالبينو غوتشوجانغ غوتشوغارو تشيبوتلي كيمتشي بربري سحاوق
    mushroom|فطر|فطر شيتاكي
    eggplant|باذنجان|باذنجان
    tomato|طماطم|طماطم كاتشب
    cilantro|كزبرة|كزبرة
    beans|بقوليات|عدس حمص فاصوليا فول بازلاء لوبيا ماش ترمس إدامامي -سوداني -خضراء
    sesame|سمسم|سمسم طحينة زعتر حمص بالطحينة دقة -مطبوخ
    soy|صويا|صويا توفو ميسو إدامامي تمبيه ترياكي هويسين
    sugar|سكر وعسل|سكر عسل دبس شراب قيقب مربى حلاوة شوكولاتة كراميل
    """
    /// The first four together are "all meat".
    public static let meats = ["red", "bird", "fish", "sea"]

    /// group > smaller group > its kitchens
    static let kitchens = """
    عربي>خليجي ويمني>سعودي,يمني,كويتي وبحريني وقطري,إماراتي,عماني
    عربي>شامي وعراقي>سوري,لبناني,فلسطيني وأردني,عراقي
    عربي>مصري وسوداني>مصري,سوداني
    عربي>مغاربي>مغربي,جزائري وتونسي وليبي
    آسيوي>غرب ووسط آسيا>تركي,إيراني,أفغاني,وسط آسيا والقوقاز
    آسيوي>جنوب آسيا>هندي,باكستاني وبنغالي,سريلانكي ونيبالي
    آسيوي>شرق آسيا>صيني,ياباني,كوري
    آسيوي>جنوب شرق آسيا>تايلندي,فيتنامي,إندونيسي وماليزي وسنغافوري,فلبيني
    أوروبي>البحر المتوسط>إيطالي,يوناني,إسباني وبرتغالي,فرنسي
    أوروبي>وسط وشمال أوروبا>بريطاني وإيرلندي,ألماني ونمساوي وسويسري,إسكندنافي وهولندي وبلجيكي,شرق أوروبي
    أمريكي وأسترالي>الأمريكتان>أمريكي,مكسيكي,لاتيني وكاريبي
    أمريكي وأسترالي>أوقيانوسيا>أسترالي ونيوزيلندي
    أفريقي>شرق وغرب أفريقيا>إثيوبي وإريتري,غرب أفريقي,شرق وجنوب أفريقي
    عام>بدون بلد محدد>صحي ونباتي,مشروبات وحلويات مقاهي
    """

    public struct FoodGroup: Identifiable, Sendable { public var id: String, name: String; var on: [[String]], off: Set<String> }
    public struct KitchenGroup: Identifiable, Sendable { public var id: String { name }; public var name: String, parts: [(name: String, kitchens: [String])]; public var kitchens: [String] { parts.flatMap(\.kitchens) } }

    public static let foodGroups: [FoodGroup] = foods.split(separator: "\n").map { line in
        let p = line.trimmingCharacters(in: .whitespaces).components(separatedBy: "|"), w = p[2].components(separatedBy: " ")
        return FoodGroup(id: p[0], name: p[1], on: w.filter { !$0.hasPrefix("-") }.map { [stem(TextNorm.fold($0))] }, off: Set(w.filter { $0.hasPrefix("-") }.map { stem(TextNorm.fold(String($0.dropFirst()))) }))
    }
    public static let kitchenGroups: [KitchenGroup] = kitchens.split(separator: "\n").reduce(into: []) { out, line in
        let p = line.trimmingCharacters(in: .whitespaces).components(separatedBy: ">"), part = (name: p[1], kitchens: p[2].components(separatedBy: ","))
        if out.last?.name == p[0] { out[out.count - 1].parts.append(part) } else { out.append(KitchenGroup(name: p[0], parts: [part])) }
    }
    /// The smaller group of each kitchen, so that a soup goes with its own table.
    static let region: [String: String] = Dictionary(uniqueKeysWithValues: kitchenGroups.flatMap { g in g.parts.flatMap { p in p.kitchens.map { ($0, p.name) } } })

    private static func stem(_ w: String) -> String { w.count > 4 && w.hasPrefix("ال") ? String(w.dropFirst(2)) : w }
    private static func words(_ s: String) -> [String] { TextNorm.fold(s).split(separator: " ").map { stem(String($0)) } }
    public static func groups(of ingredient: String) -> [String] {
        let w = Set(words(ingredient))
        return foodGroups.filter { g in w.isDisjoint(with: g.off) && g.on.contains { w.contains($0[0]) } }.map(\.id)
    }
    /// The ingredients of the catalog that `out` rules out. `out` holds group ids and ingredient names.
    public static func banned(_ out: [String], in names: Set<String>) -> Set<String> {
        guard !out.isEmpty else { return [] }
        let o = Set(out)
        return names.filter { n in o.contains(n) || groups(of: n).contains { o.contains($0) } }
    }
}

public struct PlanOptions: Codable, Hashable, Sendable {
    /// Diary meals that get a dish: 0 breakfast, 1 lunch, 2 dinner.
    public var meals = [0, 1, 2]
    public var snacks = 1
    /// Smaller or larger than usual, by meal.
    public var sizes: [Int: Double] = [:]
    public var days = 7
    /// Longest cooking time in minutes; 0 for any.
    public var minutes = 0
    /// Food groups and ingredients left out.
    public var out: [String] = []
    /// Empty for every kitchen.
    public var kitchens: [String] = []
    /// Kinds left out, by tag.
    public var skip: [String] = []
    public var moreProtein = false, cookTwice = false
    public init() {}

    public struct Slot: Hashable, Sendable { public var meal: Int, share: Double, times: Double }
    static let usual: [Int: Double] = [0: 0.25, 1: 0.35, 2: 0.30, 3: 0.10]
    /// How the day is divided. A meal that is left out is shared among the others by their usual size, so breakfast never grows to the size of lunch.
    public var slots: [Slot] {
        let list = meals.sorted().map { ($0, Self.usual[$0]! * (sizes[$0] ?? 1)) } + (0..<max(0, snacks)).map { _ in (3, Self.usual[3]!) }
        let sum = list.reduce(0) { $0 + $1.1 }
        return sum > 0 ? list.map { Slot(meal: $0.0, share: $0.1 / sum, times: $0.1 / sum / Self.usual[$0.0]!) } : []
    }
}
