import Foundation

public func newID() -> String { UUID().uuidString }

// MARK: Food

public enum FoodSource: String, Codable, Sendable {
    case usda, dish, off, custom, recipe, ai
    public var label: String {
        switch self {
        case .usda: "USDA"
        case .dish: L("تقديري")
        case .off: "Open Food Facts"
        case .custom: L("من إضافتك")
        case .recipe: L("وصفة")
        case .ai: L("تقدير الذكاء الاصطناعي")
        }
    }
}

public struct Serving: Codable, Hashable, Sendable {
    public var label: String
    /// Multiplies the food's base nutrients.
    public var multiplier: Double
    public init(label: String, multiplier: Double) { self.label = label; self.multiplier = multiplier }
}

/// Entry value = nutrients × serving.multiplier × quantity.
public struct Food: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var nameEn: String?
    public var brand: String?
    public var barcode: String?
    public var nutrients: Nutrients
    public var servings: [Serving]
    public var source: FoodSource

    public init(id: String = newID(), name: String, nameEn: String? = nil, brand: String? = nil, barcode: String? = nil,
                nutrients: Nutrients, servings: [Serving], source: FoodSource) {
        self.id = id; self.name = name; self.nameEn = nameEn; self.brand = brand; self.barcode = barcode
        self.nutrients = nutrients; self.source = source
        self.servings = servings.isEmpty ? [Serving(label: "حصة", multiplier: 1)] : servings
    }

    /// Builds a food whose base is 100 g.
    public static func per100g(id: String, name: String, nameEn: String? = nil, brand: String? = nil, barcode: String? = nil,
                               nutrients: Nutrients, serving: String?, grams: Double?, source: FoodSource) -> Food {
        var s: [Serving] = []
        if let g = grams, g > 0 { s.append(Serving(label: "\(serving ?? "حصة") (\(Fmt.num(g)) غ)", multiplier: g / 100)) }
        s.append(Serving(label: "100 غ", multiplier: 1))
        s.append(Serving(label: "غرام", multiplier: 0.01))
        return Food(id: id, name: name, nameEn: nameEn, brand: brand, barcode: barcode, nutrients: nutrients, servings: s, source: source)
    }

    /// Only foods with a gram serving can be measured by weight.
    public var gramServingIndex: Int? { servings.firstIndex { $0.label == "غرام" } }

    public func nutrients(serving i: Int, quantity: Double) -> Nutrients {
        nutrients * ((servings.indices.contains(i) ? servings[i].multiplier : 1) * quantity)
    }
}

/// A food with an amount: used in the diary, saved meals and recipes.
public struct Portion: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var food: Food
    public var servingIndex: Int
    public var quantity: Double
    public init(id: String = newID(), food: Food, servingIndex: Int = 0, quantity: Double = 1) {
        self.id = id; self.food = food; self.servingIndex = servingIndex; self.quantity = quantity
    }
    /// An estimated weight is opened in grams, so it can be corrected gram by gram.
    public static func weighed(_ f: Food) -> Portion {
        guard let g = f.gramServingIndex else { return Portion(food: f) }
        return Portion(food: f, servingIndex: g, quantity: (f.servings[0].multiplier / f.servings[g].multiplier).rounded())
    }
    public var nutrients: Nutrients { food.nutrients(serving: servingIndex, quantity: quantity) }
    public var amountText: String {
        let s = food.servings.indices.contains(servingIndex) ? food.servings[servingIndex] : Serving(label: "حصة", multiplier: 1)
        if s.label == "غرام" { return L("\(Fmt.num(quantity)) غ") }
        if quantity == 1 { return s.title }
        return s.label == "100 غ" ? L("\(Fmt.num(quantity * 100)) غ") : "\(Fmt.num(quantity, 2)) × \(s.title)"
    }
}

// MARK: Records kept in the store

public protocol Record: Codable, Identifiable, Sendable where ID == String {
    static var kind: String { get }
    var day: String? { get }
}
extension Record { public var day: String? { nil } }

public struct DiaryEntry: Record, Hashable {
    public static let kind = "entry"
    public var id: String
    public var date: String
    public var meal: Int
    public var portion: Portion?
    /// Quick Add: calories and macros without a food.
    public var quick: Nutrients?
    public var loggedAt: Date
    public var day: String? { date }

    public init(id: String = newID(), date: String, meal: Int, portion: Portion? = nil, quick: Nutrients? = nil, loggedAt: Date = Date()) {
        self.id = id; self.date = date; self.meal = meal; self.portion = portion; self.quick = quick; self.loggedAt = loggedAt
    }
    public var nutrients: Nutrients { portion?.nutrients ?? quick ?? Nutrients() }
    public var title: String { portion?.food.title ?? L("إضافة سريعة") }
    public var subtitle: String {
        guard let p = portion else { return L("سعرات مباشرة") }
        return [p.food.brand.map(tr), p.amountText].compactMap { $0 }.joined(separator: L("، "))
    }
}

public struct ExerciseEntry: Record, Hashable {
    public static let kind = "exercise"
    public var id: String
    public var date: String
    public var name: String
    public var isCardio: Bool
    public var minutes: Double
    public var calories: Double
    public var sets: Int
    public var reps: Int
    public var weightKg: Double
    public var day: String? { date }
    public init(id: String = newID(), date: String, name: String, isCardio: Bool, minutes: Double = 0, calories: Double = 0,
                sets: Int = 0, reps: Int = 0, weightKg: Double = 0) {
        self.id = id; self.date = date; self.name = name; self.isCardio = isCardio; self.minutes = minutes
        self.calories = calories; self.sets = sets; self.reps = reps; self.weightKg = weightKg
    }
}

public struct Routine: Record, Hashable {
    public static let kind = "routine"
    public var id: String
    public var name: String
    public var exercises: [ExerciseEntry]
    public init(id: String = newID(), name: String, exercises: [ExerciseEntry]) { self.id = id; self.name = name; self.exercises = exercises }
}

/// One per day (id == day).
public struct DayLog: Record, Hashable {
    public static let kind = "day"
    public var id: String
    public var waterMl: Double = 0
    public var steps: Int = 0
    public var foodNote: String = ""
    public var exerciseNote: String = ""
    public var isComplete: Bool = false
    public var day: String? { id }
    public init(day: String) { id = day }
}

public enum MeasureKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case weight, neck, waist, hips, bodyFat
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .weight: L("الوزن")
        case .neck: L("الرقبة")
        case .waist: L("الخصر")
        case .hips: L("الورك")
        case .bodyFat: L("نسبة الدهون")
        }
    }
    public var unit: String { self == .weight ? L("كغ") : self == .bodyFat ? "%" : L("سم") }
}

public struct BodyMeasure: Record, Hashable {
    public static let kind = "measure"
    public var id: String
    public var date: String
    public var type: MeasureKind
    public var value: Double
    /// File name inside the app's photo folder.
    public var photo: String?
    public var day: String? { date }
    public init(id: String = newID(), date: String, type: MeasureKind, value: Double, photo: String? = nil) {
        self.id = id; self.date = date; self.type = type; self.value = value; self.photo = photo
    }
}

public struct SavedMeal: Record, Hashable {
    public static let kind = "meal"
    public var id: String
    public var name: String
    public var items: [Portion]
    public init(id: String = newID(), name: String, items: [Portion]) { self.id = id; self.name = name; self.items = items }
    public var nutrients: Nutrients { items.map(\.nutrients).total() }
}

public struct Recipe: Record, Hashable {
    public static let kind = "recipe"
    public var id: String
    public var name: String
    public var servings: Double
    public var ingredients: [Portion]
    public var steps: [String]
    public var url: String?
    /// Filled in for a recipe that comes with them, such as one the coach wrote.
    public var about: String?, kitchen: String?, tags: [String]?, minutes: Int?, by: String?
    /// Where it came from when someone else had it first, and which recipe it replaces when it is added.
    public var from: String?, was: String?
    public init(id: String = newID(), name: String, servings: Double, ingredients: [Portion], steps: [String] = [], url: String? = nil) {
        self.id = id; self.name = name; self.servings = servings; self.ingredients = ingredients; self.steps = steps; self.url = url
    }
    public var perServing: Nutrients { ingredients.map(\.nutrients).total() * (1 / max(servings, 0.01)) }
    public var asFood: Food {
        Food(id: "recipe:" + id, name: name, nutrients: perServing, servings: [Serving(label: "حصة", multiplier: 1)], source: .recipe)
    }
}

public struct CustomFood: Record, Hashable {
    public static let kind = "food"
    public var id: String
    public var food: Food
    public init(food: Food) { id = food.id; self.food = food }
}

public struct Favorite: Record, Hashable {
    public static let kind = "favorite"
    public var id: String
    public var food: Food
    public init(food: Food) { id = food.id; self.food = food }
}

public struct Fast: Record, Hashable {
    public static let kind = "fast"
    public var id: String
    public var start: Date
    public var end: Date?
    public var goalHours: Double
    public init(id: String = newID(), start: Date, end: Date? = nil, goalHours: Double) {
        self.id = id; self.start = start; self.end = end; self.goalHours = goalHours
    }
    public func hours(now: Date = Date()) -> Double { max(0, (end ?? now).timeIntervalSince(start) / 3600) }
    public func reached(now: Date = Date()) -> Bool { hours(now: now) >= goalHours }
}

public struct Dose: Record, Hashable {
    public static let kind = "dose"
    public var id: String
    public var at: Date
    public var medication: String
    public var amount: String
    public var site: String
    public init(id: String = newID(), at: Date, medication: String, amount: String, site: String) {
        self.id = id; self.at = at; self.medication = medication; self.amount = amount; self.site = site
    }
}

public struct Symptom: Record, Hashable {
    public static let kind = "symptom"
    public var id: String
    public var date: String
    public var name: String
    public var severity: Int
    public var day: String? { date }
    public init(id: String = newID(), date: String, name: String, severity: Int) {
        self.id = id; self.date = date; self.name = name; self.severity = severity
    }
}

public struct PlannedMeal: Record, Hashable {
    public static let kind = "plan"
    public var id: String
    public var date: String
    public var meal: Int
    public var recipe: Recipe
    public var servings: Double
    public var logged: Bool
    public var day: String? { date }
    public init(id: String = newID(), date: String, meal: Int, recipe: Recipe, servings: Double, logged: Bool = false) {
        self.id = id; self.date = date; self.meal = meal; self.recipe = recipe; self.servings = servings; self.logged = logged
    }
}

// MARK: Profile and settings (single records)

public enum Sex: String, Codable, CaseIterable, Sendable { case male, female }

public enum Activity: String, Codable, CaseIterable, Sendable, Identifiable {
    case sedentary, light, active, veryActive
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .sedentary: L("قليل الحركة")
        case .light: L("نشاط خفيف")
        case .active: L("نشيط")
        case .veryActive: L("نشيط جدًا")
        }
    }
    public var detail: String {
        switch self {
        case .sedentary: L("أغلب اليوم جالس، مثل العمل المكتبي")
        case .light: L("أغلب اليوم واقف، مثل التدريس والبيع")
        case .active: L("حركة بدنية معظم اليوم")
        case .veryActive: L("مجهود بدني شاق معظم اليوم")
        }
    }
    public var factor: Double {
        switch self { case .sedentary: 1.25; case .light: 1.4; case .active: 1.6; case .veryActive: 1.8 }
    }
    /// Steps already assumed by the activity level, so they are not counted twice.
    public var baselineSteps: Int {
        switch self { case .sedentary: 3000; case .light: 6000; case .active: 9000; case .veryActive: 12000 }
    }
}

public struct Profile: Record, Hashable {
    public static let kind = "profile"
    public var id = "me"
    public var name = ""
    public var goals: [String] = []
    public var barriers: [String] = []
    public var activity = Activity.sedentary
    public var sex = Sex.male
    public var birth = Date(timeIntervalSince1970: 946_684_800)
    public var heightCm = 170.0
    public var startWeightKg = 75.0
    public var goalWeightKg = 70.0
    /// Signed kg per week: negative loses weight.
    public var weeklyKg = -0.5
    public init() {}
}

public struct MacroSplit: Codable, Hashable, Sendable {
    public var carbs, protein, fat: Int
    public init(carbs: Int, protein: Int, fat: Int) { self.carbs = carbs; self.protein = protein; self.fat = fat }
    public var isValid: Bool { carbs + protein + fat == 100 && min(carbs, protein, fat) >= 0 }
    public static let standard = MacroSplit(carbs: 50, protein: 20, fat: 30)
}

public struct DailyGoal: Codable, Hashable, Sendable {
    public var calories: Double
    public var split: MacroSplit
    public init(calories: Double, split: MacroSplit) { self.calories = calories; self.split = split }
}

public struct Reminder: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var hour: Int
    public var minute: Int
    /// 1 = Sunday … 7 = Saturday; nil repeats daily.
    public var weekday: Int?
    public var enabled: Bool
    public init(id: String = newID(), title: String, hour: Int, minute: Int, weekday: Int? = nil, enabled: Bool = true) {
        self.id = id; self.title = title; self.hour = hour; self.minute = minute; self.weekday = weekday; self.enabled = enabled
    }
}

/// Worked out once a week from the user's own diary, and kept in the settings so every device and the server agree.
public struct Tuning: Codable, Hashable, Sendable {
    /// First day of the week it was worked out in.
    public var day: String
    /// Added to the formula's daily burn.
    public var kcal: Double
    /// Set for someone who trains with weights.
    public var proteinG: Double?
}

public struct AppSettings: Record, Hashable {
    public static let kind = "settings"
    public var id = "me"
    public var mealNames = ["الفطور", "الغداء", "العشاء", "وجبات خفيفة"]
    public var customCalories: Double?
    public var split = MacroSplit.standard
    /// Overrides by weekday, 1 = Sunday.
    public var weekdayGoals: [Int: DailyGoal] = [:]
    /// Percent of the day's calories per meal; empty turns it off.
    public var mealPercents: [Int] = []
    public var nutrientGoals: [String: Double] = [:]
    public var addExerciseCalories = true
    public var countStepCalories = true
    public var netCarbs = false
    public var waterGoalMl = 2000.0
    public var cupMl = 250.0
    public var stepGoal = 8000
    public var fastingHours = 16.0
    public var showFasting = false
    public var showGLP1 = false
    public var usePounds = false
    public var useKilojoules = false
    public var showTimestamps = true
    public var reminders: [Reminder] = []
    public var recalcWeightKg: Double?
    public var tuning: Tuning?
    public var useTuning = true
    /// Nil until the user decides: on while the macros are the app's own.
    public var proteinByWeight: Bool?
    public init() {}
    public var tunedCalories: Double { useTuning ? tuning?.kcal ?? 0 : 0 }
    public var tunedProtein: Double? { proteinByWeight ?? (split == .standard) ? tuning?.proteinG : nil }
}

// MARK: Days and number formatting

public enum Day {
    public static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 1
        return c
    }()
    public static func key(_ d: Date = Date()) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    public static func date(_ key: String) -> Date {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return Date() }
        // Noon, so daylight-saving changes never move a key to another day.
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? Date()
    }
    public static func add(_ key: String, _ n: Int) -> String {
        Self.key(calendar.date(byAdding: .day, value: n, to: date(key)) ?? date(key))
    }
    public static func weekday(_ key: String) -> Int { calendar.component(.weekday, from: date(key)) }
    /// The 7 days of the Sunday-first week containing `key`.
    public static func week(of key: String) -> [String] {
        let start = add(key, 1 - weekday(key))
        return (0..<7).map { add(start, $0) }
    }
    public static func last(_ n: Int, ending key: String = Day.key()) -> [String] {
        (0..<max(n, 0)).map { add(key, $0 - n + 1) }
    }
}

public enum Fmt {
    /// Western digits, at most `places` decimals, no trailing zeros.
    public static func num(_ v: Double, _ places: Int = 1) -> String {
        guard v.isFinite else { return "0" }
        var s = String(format: "%.\(places)f", v)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s == "-0" ? "0" : s
    }
    public static func int(_ v: Double) -> String { num(v, 0) }
    /// Whole number with thousands separators: 1,980.
    public static func big(_ v: Double) -> String {
        let s = num(abs(v), 0), neg = v <= -0.5
        var out = ""
        for (i, c) in s.enumerated() { if i > 0, (s.count - i) % 3 == 0 { out += "," }; out.append(c) }
        return (neg ? "-" : "") + out
    }

    /// Accepts Arabic digits and the Arabic decimal separator.
    public static func parse(_ s: String) -> Double? {
        var out = ""
        for ch in s.trimmingCharacters(in: .whitespaces) {
            if let d = ch.wholeNumberValue, d < 10 { out += String(d) }
            else if ch == "." || ch == "٫" || ch == "," { out += "." }
            else if ch == "-" && out.isEmpty { out += "-" }
            else { return nil }
        }
        return Double(out)
    }
}
