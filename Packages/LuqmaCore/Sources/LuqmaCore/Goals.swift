import Foundation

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
    public static func calories(_ p: Profile, weightKg: Double, now: Date = Date()) -> Double {
        let raw = maintenance(p, weightKg: weightKg, now: now) + p.weeklyKg * kcalPerKg / 7
        return max(minimum(p.sex), (raw / 10).rounded() * 10)
    }

    public static func macros(calories: Double, split: MacroSplit) -> Nutrients {
        Nutrients(calories: calories,
                  carbs: calories * Double(split.carbs) / 400,
                  fat: calories * Double(split.fat) / 900,
                  protein: calories * Double(split.protein) / 400)
    }

    public static func defaultMicros(sex: Sex, calories: Double) -> Nutrients {
        Nutrients([.fiber: sex == .male ? 38 : 25, .sugar: calories * 0.15 / 4, .saturatedFat: calories * 0.10 / 9,
                   .transFat: 0, .cholesterol: 300, .sodium: 2300, .potassium: 3500, .vitaminA: 900, .vitaminC: 90,
                   .calcium: 1000, .iron: sex == .male ? 8 : 18])
    }

    /// Weight five weeks from now if every day had this net energy balance.
    public static func projectedWeight(current: Double, maintenance: Double, netCalories: Double, days: Double = 35) -> Double {
        current + (netCalories - maintenance) * days / kcalPerKg
    }

    /// Calories for steps beyond those the activity level already assumes.
    public static func stepCalories(steps: Int, weightKg: Double, activity: Activity) -> Double {
        Double(max(0, steps - activity.baselineSteps)) * weightKg * 0.00057
    }

    public static func exerciseCalories(met: Double, weightKg: Double, minutes: Double) -> Double {
        met * weightKg * minutes / 60
    }
}
