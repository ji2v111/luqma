import Foundation

public enum Nutrient: String, CaseIterable, Codable, Sendable, Identifiable {
    case calories, carbs, fat, protein, fiber, sugar, saturatedFat, polyFat, monoFat, transFat
    case cholesterol, sodium, potassium, vitaminA, vitaminC, calcium, iron

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .calories: L("السعرات")
        case .carbs: L("الكربوهيدرات")
        case .fat: L("الدهون")
        case .protein: L("البروتين")
        case .fiber: L("الألياف")
        case .sugar: L("السكر")
        case .saturatedFat: L("دهون مشبعة")
        case .polyFat: L("دهون متعددة غير مشبعة")
        case .monoFat: L("دهون أحادية غير مشبعة")
        case .transFat: L("دهون متحولة")
        case .cholesterol: L("الكوليسترول")
        case .sodium: L("الصوديوم")
        case .potassium: L("البوتاسيوم")
        case .vitaminA: L("فيتامين أ")
        case .vitaminC: L("فيتامين ج")
        case .calcium: L("الكالسيوم")
        case .iron: L("الحديد")
        }
    }

    public var unit: String {
        switch self {
        case .calories: L("سعرة")
        case .carbs, .fat, .protein, .fiber, .sugar, .saturatedFat, .polyFat, .monoFat, .transFat: L("غ")
        case .vitaminA: L("مكغ")
        default: L("ملغ")
        }
    }

    /// Nutrients where staying under the goal is the aim.
    public var isLimit: Bool {
        [.sugar, .saturatedFat, .transFat, .cholesterol, .sodium].contains(self)
    }
}

/// A sparse set of values. A missing key means "not reported", which is different from zero.
public struct Nutrients: Codable, Hashable, Sendable {
    public private(set) var values: [Nutrient: Double]

    public init(_ values: [Nutrient: Double] = [:]) { self.values = values }

    public init(calories: Double, carbs: Double = 0, fat: Double = 0, protein: Double = 0) {
        values = [.calories: calories, .carbs: carbs, .fat: fat, .protein: protein]
    }

    public subscript(_ n: Nutrient) -> Double { values[n] ?? 0 }
    public func reported(_ n: Nutrient) -> Double? { values[n] }
    public mutating func set(_ n: Nutrient, _ v: Double?) { values[n] = v }

    public var calories: Double { self[.calories] }
    public var carbs: Double { self[.carbs] }
    public var fat: Double { self[.fat] }
    public var protein: Double { self[.protein] }
    public var netCarbs: Double { max(0, carbs - self[.fiber]) }

    public static func + (a: Nutrients, b: Nutrients) -> Nutrients {
        Nutrients(a.values.merging(b.values, uniquingKeysWith: +))
    }
    public static func += (a: inout Nutrients, b: Nutrients) { a = a + b }
    public static func * (a: Nutrients, k: Double) -> Nutrients { Nutrients(a.values.mapValues { $0 * k }) }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode([String: Double].self)
        values = Dictionary(uniqueKeysWithValues: raw.compactMap { k, v in Nutrient(rawValue: k).map { ($0, v) } })
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) }))
    }
}

extension Sequence where Element == Nutrients {
    public func total() -> Nutrients { Nutrients(reduce(into: [:]) { $0.merge($1.values, uniquingKeysWith: +) }) }
}
