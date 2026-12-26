import Foundation

/// What the user wants for their weight: down, the same, or up. The sign is the sign of the weekly rate.
public enum WeightWay: Int, CaseIterable, Identifiable, Sendable {
    case lose = -1, keep = 0, gain = 1
    public var id: Int { rawValue }
    /// The text kept in `Profile.goals`.
    public var goal: String { switch self { case .lose: "أنزل وزني"; case .keep: "أثبت وزني"; case .gain: "أزيد وزني" } }
    public var rates: [Double] { switch self { case .lose: [-0.25, -0.5, -0.75, -1]; case .keep: [0]; case .gain: [0.25, 0.5] } }
    public var suggested: Double { switch self { case .lose: -0.5; case .keep: 0; case .gain: 0.25 } }
    public init(rate: Double) { self = rate < 0 ? .lose : rate > 0 ? .gain : .keep }
    /// Nil until one is chosen.
    public init?(goals: [String]) { guard let w = Self.allCases.first(where: { goals.contains($0.goal) }) else { return nil }; self = w }
    /// A goal weight has to lie on the side the user chose.
    public func fits(_ goal: Double, now: Double) -> Bool { self == .keep || (goal - now) * Double(rawValue) > 0.05 }
    public func target(from now: Double) -> Double { (now + Double(rawValue) * max(2, now * (self == .lose ? 0.07 : 0.05))).rounded() }
}

extension Profile {
    /// Makes goal weight and weekly rate agree with the chosen way.
    public mutating func aim(_ way: WeightWay, now: Double) {
        goals = [way.goal] + goals.filter { g in !WeightWay.allCases.contains { $0.goal == g } }
        goalWeightKg = way == .keep ? now : way.fits(goalWeightKg, now: now) ? goalWeightKg : way.target(from: now)
        if !way.rates.contains(weeklyKg) { weeklyKg = way.suggested }
    }
}

public enum GoalMath {
    public static let kcalPerKg = 7700.0

    public static func age(birth: Date, now: Date = Date()) -> Int {
        max(0, Day.calendar.dateComponents([.year], from: birth, to: now).year ?? 0)
    }

    /// Mifflin–St Jeor.
    public static func bmr(sex: Sex, weightKg: Double, heightCm: Double, age: Int) -> Double {
        10 * weightKg + 6.25 * heightCm - 5 * Double(age) + (sex == .male ? 5 : -161)
    }

    public static func minimum(_ sex: Sex) -> Double { sex == .male ? 1500 : 1200 }

    public static func maintenance(_ p: Profile, weightKg: Double, now: Date = Date()) -> Double {
        bmr(sex: p.sex, weightKg: weightKg, heightCm: p.heightCm, age: age(birth: p.birth, now: now)) * p.activity.factor
    }

    /// Net-calorie goal, rounded to 10 and never below the floor for the user's sex.
    /// `tuned` is what the user's own diary says the formula misses.
    public static func calories(_ p: Profile, weightKg: Double, tuned: Double = 0, now: Date = Date()) -> Double {
        let raw = maintenance(p, weightKg: weightKg, now: now) + tuned + p.weeklyKg * kcalPerKg / 7
        return max(minimum(p.sex), (raw / 10).rounded() * 10)
    }

    public static func macros(calories: Double, split: MacroSplit) -> Nutrients {
        Nutrients(calories: calories,
                  carbs: calories * Double(split.carbs) / 400,
                  fat: calories * Double(split.fat) / 900,
                  protein: calories * Double(split.protein) / 400)
    }

    /// At least this much protein, but no more than 35% of the calories; carbs and fat share the rest as before.
    public static func macros(calories: Double, split: MacroSplit, proteinG: Double) -> Nutrients {
        var n = macros(calories: calories, split: split)
        let g = min(proteinG, calories * 0.35 / 4)
        guard g > n[.protein], split.carbs + split.fat > 0 else { return n }
        let left = (calories - g * 4) / (calories - n[.protein] * 4)
        n.set(.carbs, n[.carbs] * left); n.set(.fat, n[.fat] * left); n.set(.protein, g)
        return n
    }

    public static func defaultMicros(sex: Sex, calories: Double) -> Nutrients {
        Nutrients([.fiber: sex == .male ? 38 : 25, .sugar: calories * 0.15 / 4, .saturatedFat: calories * 0.10 / 9,
                   .transFat: 0, .cholesterol: 300, .sodium: 2300, .potassium: 3500, .vitaminA: 900, .vitaminC: 90,
                   .calcium: 1000, .iron: sex == .male ? 8 : 18])
    }

    /// The body burns less as it gets lighter: about 100 kJ a day for each kilogram (Hall et al., Lancet 2011; the NIH model).
    public static let slowdown = 23.9

    /// Weight five weeks from now if every day had this net energy balance. Change slows down with time instead of going on in a line.
    public static func projectedWeight(current: Double, maintenance: Double, netCalories: Double, days: Double = 35) -> Double {
        current + (netCalories - maintenance) / slowdown * (1 - exp(-slowdown * days / kcalPerKg))
    }
    /// Days until the goal weight when the calorie goal is kept and recalculated every 4.5 kg, as the app offers. Nil when it is over five years away.
    public static func daysToGoal(_ p: Profile, from kg: Double, tuned: Double = 0, now: Date = Date()) -> Int? {
        let way = p.goalWeightKg - kg
        guard way * p.weeklyKg > 0 else { return nil }
        let burn = maintenance(p, weightKg: kg, now: now) + tuned
        var w = kg, base = kg, eat = calories(p, weightKg: kg, tuned: tuned, now: now)
        for d in 1...1825 {
            w += (eat - burn - slowdown * (w - kg)) / kcalPerKg
            if (p.goalWeightKg - w) * way <= 0 { return d }
            if abs(w - base) >= 4.5 { base = w; eat = calories(p, weightKg: w, tuned: tuned, now: now) }
        }
        return nil
    }

    /// Protein for someone who trains with weights: gains level off near 1.6 g per kilogram a day (Morton et al., 2018).
    public static let proteinPerKg = 1.6
    /// The onboarding goal that asks for it.
    public static let muscle = "أبني عضل"

    /// What the diary shows the formula misses, in kcal a day. `net` holds the well-logged days, `weights` the weigh-ins as (day number, kg).
    /// A weigh-in trend is noisy, so the less certain it is the less it counts. Nil without enough data.
    public static func correction(net: [Double], weights: [(x: Double, kg: Double)], maintenance: (Double) -> Double) -> Double? {
        let xs = weights.map(\.x), ys = weights.map(\.kg), n = Double(weights.count)
        guard net.count >= 14, weights.count >= 4, let a = xs.min(), let b = xs.max(), b - a >= 14 else { return nil }
        func sum(_ v: [Double]) -> Double { v.reduce(0, +) }
        let mx = sum(xs) / n, my = sum(ys) / n
        var sxx = 0.0, sxy = 0.0, sse = 0.0
        for (x, y) in zip(xs, ys) { sxx += (x - mx) * (x - mx); sxy += (x - mx) * (y - my) }
        let slope = sxy / sxx
        for (x, y) in zip(xs, ys) { let e = y - my - slope * (x - mx); sse += e * e }
        let noise = kcalPerKg * kcalPerKg * max(sse / (n - 2), 0.09) / sxx + 10_000, spread = 62_500.0
        let raw = sum(net) / Double(net.count) - slope * kcalPerKg - maintenance(my)
        return (min(400, max(-400, raw * spread / (spread + noise))) / 10).rounded() * 10
    }

    /// Calories for steps beyond those the activity level already assumes.
    public static func stepCalories(steps: Int, weightKg: Double, activity: Activity) -> Double {
        Double(max(0, steps - activity.baselineSteps)) * weightKg * 0.00057
    }

    public static func exerciseCalories(met: Double, weightKg: Double, minutes: Double) -> Double {
        met * weightKg * minutes / 60
    }
}
