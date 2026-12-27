import Foundation

public struct DayGoal: Sendable {
    /// Before exercise is added.
    public var base: Nutrients
    /// What the day's food is compared with.
    public var target: Nutrients
}

public struct DaySummary: Sendable {
    public var day: String
    public var goal: DayGoal
    public var entries: [DiaryEntry]
    public var exercises: [ExerciseEntry]
    public var log: DayLog
    public var stepCalories: Double
    public var food: Nutrients
    public var exerciseCalories: Double
    public init(day: String, goal: DayGoal, entries: [DiaryEntry], exercises: [ExerciseEntry], log: DayLog, stepCalories: Double, food: Nutrients, exerciseCalories: Double) {
        self.day = day; self.goal = goal; self.entries = entries; self.exercises = exercises; self.log = log
        self.stepCalories = stepCalories; self.food = food; self.exerciseCalories = exerciseCalories
    }
    public var remaining: Double { goal.target.calories - food.calories }
    public var netCalories: Double { food.calories - exerciseCalories }
    public func meal(_ i: Int) -> [DiaryEntry] { entries.filter { $0.meal == i } }
    public func mealTotal(_ i: Int) -> Nutrients { meal(i).map(\.nutrients).total() }
}

/// Everything the app does to the user's data, kept free of UI.
public final class Journal {
    public let store: Store
    public private(set) var profile: Profile
    public private(set) var settings: AppSettings
    public private(set) var isSetUp: Bool

    public init(store: Store) throws {
        self.store = store
        profile = try Self.load(Profile(), store) ?? Profile()
        settings = try Self.load(AppSettings(), store) ?? AppSettings()
        isSetUp = try store.rawJSON(Profile.kind, "me") != nil
    }
    public func reload() throws {
        profile = try Self.load(Profile(), store) ?? Profile()
        settings = try Self.load(AppSettings(), store) ?? AppSettings()
        isSetUp = try store.rawJSON(Profile.kind, "me") != nil
    }

    /// Fields added in later versions take their default instead of failing to decode.
    private static func load<T: Record>(_ fallback: T, _ store: Store) throws -> T? {
        guard let raw = try store.rawJSON(T.kind, fallback.id),
              let old = try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any],
              let base = try JSONSerialization.jsonObject(with: JSONEncoder().encode(fallback)) as? [String: Any] else { return nil }
        return try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: base.merging(old) { $1 }))
    }

    // MARK: Setup

    public func update(profile p: Profile) throws { try store.save(p); profile = p; isSetUp = true }
    public func update(settings s: AppSettings) throws { try store.save(s); settings = s }

    /// Finishes onboarding: stores the profile and the first weigh-in.
    public func setUp(_ p: Profile, today: String = Day.key()) throws {
        try update(profile: p)
        try logMeasure(.weight, p.startWeightKg, day: today)
        var s = settings
        s.recalcWeightKg = p.startWeightKg
        try update(settings: s)
        try retune(today: today)
    }

    // MARK: Goals

    public func weight(on day: String = Day.key()) throws -> Double {
        try measures(.weight).last { $0.date <= day }?.value ?? profile.startWeightKg
    }

    /// The calorie goal only moves when the user accepts a recalculation, so it is based on `recalcWeightKg`.
    public var suggestedCalories: Double { GoalMath.calories(profile, weightKg: settings.recalcWeightKg ?? profile.startWeightKg, tuned: settings.tunedCalories) }

    /// Once a week, compares what was eaten with how the weight moved over the last four weeks. Returns how far the calorie goal moved.
    @discardableResult public func retune(today: String = Day.key()) throws -> Double {
        let week = Day.add(today, 1 - Day.weekday(today))
        guard isSetUp, settings.tuning?.day != week else { return 0 }
        let old = suggestedCalories, first = Day.add(week, -28), last = Day.add(week, -1)
        let days = (0..<28).map { Day.add(first, $0) }
        let net = try summaries(days).filter { $0.food.calories >= 800 }.map(\.netCalories)
        let p = profile, seen = try measures(.weight).filter { $0.date >= first && $0.date <= last }
        let weights = seen.compactMap { m in days.firstIndex(of: m.date).map { (x: Double($0), kg: m.value) } }
        let lifts = try store.between(ExerciseEntry.self, first, today).filter { !$0.isCardio }.count
        var s = settings
        s.tuning = Tuning(day: week, kcal: GoalMath.correction(net: net, weights: weights) { GoalMath.maintenance(p, weightKg: $0) } ?? 0,
                          proteinG: lifts >= 2 || p.goals.contains(GoalMath.muscle) ? (try weight(on: today) * GoalMath.proteinPerKg).rounded() : nil)
        try update(settings: s)
        return settings.customCalories == nil ? suggestedCalories - old : 0
    }

    /// True after a 4.5 kg (10 lb) change since the goal was last worked out.
    public func needsRecalculation() throws -> Bool {
        guard settings.customCalories == nil else { return false }
        return abs(try weight() - (settings.recalcWeightKg ?? profile.startWeightKg)) >= 4.5
    }
    public func recalculate() throws {
        var s = settings
        s.recalcWeightKg = try weight()
        s.customCalories = nil
        s.tuning = nil   // it belongs to the old plan, so it is worked out again
        try update(settings: s)
        try retune()
    }

    public func goal(on day: String, exercise: Double = 0) -> DayGoal {
        let own = settings.weekdayGoals[Day.weekday(day)], protein = own == nil ? settings.tunedProtein ?? 0 : 0
        let d = own ?? DailyGoal(calories: settings.customCalories ?? suggestedCalories, split: settings.split)
        func full(_ kcal: Double) -> Nutrients {
            var n = GoalMath.defaultMicros(sex: profile.sex, calories: kcal) + GoalMath.macros(calories: kcal, split: d.split, proteinG: protein)
            for (k, v) in settings.nutrientGoals { if let key = Nutrient(rawValue: k) { n.set(key, v) } }
            return n
        }
        return DayGoal(base: full(d.calories), target: full(d.calories + (settings.addExerciseCalories ? exercise : 0)))
    }

    // MARK: Day

    public func log(_ day: String) throws -> DayLog { try store.get(DayLog.self, day) ?? DayLog(day: day) }
    public func updateLog(_ day: String, _ change: (inout DayLog) -> Void) throws {
        var l = try log(day)
        change(&l)
        try store.save(l)
    }

    public func summary(_ day: String) throws -> DaySummary {
        let entries = try store.on(DiaryEntry.self, day: day), ex = try store.on(ExerciseEntry.self, day: day), l = try log(day)
        let steps = settings.countStepCalories ? GoalMath.stepCalories(steps: l.steps, weightKg: try weight(on: day), activity: profile.activity) : 0
        let burned = ex.filter(\.isCardio).map(\.calories).reduce(0, +) + steps
        return DaySummary(day: day, goal: goal(on: day, exercise: burned), entries: entries, exercises: ex, log: l,
                          stepCalories: steps, food: entries.map(\.nutrients).total(), exerciseCalories: burned)
    }
    public func summaries(_ days: [String]) throws -> [DaySummary] { try days.map(summary) }

    /// Consecutive logged days ending today, or yesterday if today is still empty.
    public func streak(today: String = Day.key()) throws -> Int {
        let days = Set(try store.db.query("select distinct day from record where kind in ('entry','exercise') and day<=?", [today]) { $0.text(0) ?? "" })
        var d = days.contains(today) ? today : Day.add(today, -1), n = 0
        while days.contains(d) { n += 1; d = Day.add(d, -1) }
        return n
    }

    /// Completes the day and returns the five-week projection, or nil when intake is too low to project from.
    public func complete(_ day: String) throws -> Double? {
        try updateLog(day) { $0.isComplete = true }
        let s = try summary(day)
        guard s.food.calories >= 1000 else { return nil }
        let w = try weight(on: day)
        return GoalMath.projectedWeight(current: w, maintenance: GoalMath.maintenance(profile, weightKg: w) + settings.tunedCalories, netCalories: s.netCalories)
    }

    // MARK: Food

    public func add(_ portions: [Portion], day: String, meal: Int, at: Date = Date()) throws {
        try store.save(all: portions.map { DiaryEntry(date: day, meal: meal, portion: Portion(food: $0.food, servingIndex: $0.servingIndex, quantity: $0.quantity), loggedAt: at) })
    }
    public func copy(_ entries: [DiaryEntry], to day: String, meal: Int? = nil) throws {
        try store.save(all: entries.map { DiaryEntry(date: day, meal: meal ?? $0.meal, portion: $0.portion, quick: $0.quick) })
    }

    /// Puts entries in another meal of their day.
    public func move(_ entries: [DiaryEntry], to meal: Int) throws {
        try store.save(all: entries.filter { $0.meal != meal }.map { var e = $0; e.meal = meal; return e })
    }

    /// Plain foods people have at breakfast, lunch, dinner and in between, for a diary with no habits yet.
    static let mealIdeas = [["بيض مسلوق", "فول مدمس", "خبز عربي بر", "لبنة", "شكشوكة", "شوفان جاف", "تميس"], ["كبسة دجاج", "صدر دجاج مشوي", "رز بسمتي مطبوخ", "سلطة خضراء", "مندي دجاج", "لبن"], ["شوربة عدس", "شيش طاووق", "سلطة خضراء", "سلمون مطبوخ", "شاورما دجاج", "زبادي يوناني"], ["تمر", "تفاح", "موز", "لوز", "قهوة عربية", "زبادي يوناني"]]
    /// What to offer first for a meal: the user's own habits there, then common foods. `named` finds a food by its name.
    public func ideas(meal: Int, limit: Int = 5, named: (String) -> Food?) throws -> [Portion] {
        let own = try history(meal: meal, byFrequency: true, limit: limit - 1), have = Set(own.map(\.food.id))
        return Array((own + Self.mealIdeas[min(meal, 3)].compactMap(named).filter { !have.contains($0.id) }.map { Portion(food: $0) }).prefix(limit))
    }

    /// Foods from the last 90 days; each keeps the amount last used, as in the history list.
    public func history(meal: Int? = nil, byFrequency: Bool = false, limit: Int = 60) throws -> [Portion] {
        let since = Day.add(Day.key(), -90)
        var seen: [String: (p: Portion, n: Int, at: Date)] = [:]
        for e in try store.between(DiaryEntry.self, since, "9999") where meal == nil || e.meal == meal {
            guard let p = e.portion else { continue }
            let old = seen[p.food.id]
            seen[p.food.id] = (old.map { $0.at > e.loggedAt ? $0.p : p } ?? p, (old?.n ?? 0) + 1, max(old?.at ?? .distantPast, e.loggedAt))
        }
        return seen.values.sorted { byFrequency && $0.n != $1.n ? $0.n > $1.n : $0.at > $1.at }.prefix(limit).map(\.p)
    }

    /// Days in the range with food, as the basis for averages.
    public func averages(_ days: [String]) throws -> (average: Nutrients, logged: Int) {
        let s = try summaries(days).filter { !$0.entries.isEmpty }
        return (s.isEmpty ? Nutrients() : s.map(\.food).total() * (1 / Double(s.count)), s.count)
    }

    /// Foods that gave the most of one nutrient.
    public func topFoods(_ n: Nutrient, _ days: [String], limit: Int = 5) throws -> [(name: String, amount: Double)] {
        guard let a = days.first, let b = days.last else { return [] }
        var t: [String: Double] = [:]
        for e in try store.between(DiaryEntry.self, a, b) { t[e.title, default: 0] += e.nutrients[n] }
        return t.filter { $0.value > 0 }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(limit).map { ($0.key, $0.value) }
    }

    // MARK: Measurements

    public func measures(_ t: MeasureKind) throws -> [BodyMeasure] {
        try store.between(BodyMeasure.self, "0", "9999").filter { $0.type == t }
    }
    /// One value per kind per day; a second weigh-in replaces the first.
    public func logMeasure(_ t: MeasureKind, _ v: Double, day: String, photo: String? = nil) throws {
        let old = try store.get(BodyMeasure.self, "\(day):\(t.rawValue)")
        try store.save(BodyMeasure(id: "\(day):\(t.rawValue)", date: day, type: t, value: v, photo: photo ?? old?.photo))
    }

    // MARK: Fasting

    public func activeFast() throws -> Fast? { try store.all(Fast.self).last { $0.end == nil } }

    // MARK: Export

    public func csv(from a: String, to b: String) throws -> [(name: String, text: String)] {
        func cell(_ s: String) -> String {
            // A leading = + - @ would run as a formula in a spreadsheet.
            let safe = s.first.map { "=+-@".contains($0) } == true && Double(s) == nil ? "'" + s : s
            return safe.contains(where: { ",\"\n\r".contains($0) }) ? "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : safe
        }
        func file(_ rows: [[String]]) -> String { "\u{FEFF}" + rows.map { $0.map(cell).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n" }
        var food: [[String]] = [[L("التاريخ"), L("الوجبة"), L("الصنف"), L("الكمية")]]
        food[0] += Nutrient.allCases.map { "\($0.name) (\($0.unit))" }
        for e in try store.between(DiaryEntry.self, a, b) {
            let meal = settings.mealNames.indices.contains(e.meal) ? settings.mealNames[e.meal] : "\(e.meal + 1)"
            var row: [String] = [e.date, meal, e.title, e.portion?.amountText ?? ""]
            for n in Nutrient.allCases { row.append(e.nutrients.reported(n).map { Fmt.num($0, 2) } ?? "") }
            food.append(row)
        }
        var ex: [[String]] = [[L("التاريخ"), L("التمرين"), L("النوع"), L("الدقائق"), L("السعرات"), L("المجموعات"), L("التكرارات"), L("الوزن كغ")]]
        for e in try store.between(ExerciseEntry.self, a, b) {
            ex.append([e.date, e.name, e.isCardio ? L("كارديو") : L("مقاومة"), Fmt.num(e.minutes), Fmt.num(e.calories), String(e.sets), String(e.reps), Fmt.num(e.weightKg)])
        }
        var me: [[String]] = [[L("التاريخ"), L("القياس"), L("القيمة"), L("الوحدة")]]
        for m in try store.between(BodyMeasure.self, a, b) { me.append([m.date, m.type.name, Fmt.num(m.value, 2), m.type.unit]) }
        return [("food.csv", file(food)), ("exercise.csv", file(ex)), ("measurements.csv", file(me))]
    }
}

extension Store {
    func rawJSON(_ kind: String, _ id: String) throws -> String? {
        try db.query("select json from record where kind=? and id=?", [kind, id]) { $0.text(0) ?? "" }.first
    }
}
