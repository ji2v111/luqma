import Foundation

public enum MeasureUnit: String, Sendable {
    case gram, kilogram, ml, liter, cup, tablespoon, teaspoon, piece, slice, plate, can

    /// Rough grams, used only when the food has no serving in this unit.
    var grams: Double? {
        switch self {
        case .gram, .ml: 1
        case .kilogram, .liter: 1000
        case .cup: 200
        case .tablespoon: 15
        case .teaspoon: 5
        case .slice: 28
        case .plate: 300
        case .can: 330
        case .piece: nil
        }
    }
    var labelHint: String? {
        switch self {
        case .cup: "كوب"
        case .tablespoon: "ملعقة كبيرة"
        case .teaspoon: "ملعقة صغيرة"
        case .slice: "شريحة"
        case .plate: "صحن"
        case .can: "علبة"
        default: nil
        }
    }
}

public struct ParsedItem: Equatable, Sendable {
    public var quantity: Double
    public var unit: MeasureUnit?
    public var query: String
    public init(quantity: Double, unit: MeasureUnit?, query: String) { self.quantity = quantity; self.unit = unit; self.query = query }
}

/// Turns "بيضتين وكوب حليب و100 جرام رز" or "2 eggs and a cup of milk" into items.
/// Used for voice logging and for recipe ingredient lines.
public struct PhraseParser {
    let isFood: (String) -> Bool
    public init(isFood: @escaping (String) -> Bool = { _ in false }) { self.isFood = isFood }

    static let numbers: [String: Double] = [
        "نص": 0.5, "نصف": 0.5, "ربع": 0.25, "ثلث": 1.0 / 3, "واحد": 1, "واحده": 1, "اثنين": 2, "ثنتين": 2, "اثنان": 2,
        "ثلاث": 3, "ثلاثه": 3, "اربع": 4, "اربعه": 4, "خمس": 5, "خمسه": 5, "ست": 6, "سته": 6, "سبع": 7, "سبعه": 7,
        "ثمان": 8, "ثمانيه": 8, "تسع": 9, "تسعه": 9, "عشر": 10, "عشره": 10, "ميه": 100, "مئه": 100, "ميتين": 200,
        "عشرين": 20, "ثلاثين": 30, "خمسين": 50,
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "half": 0.5, "quarter": 0.25,
    ]
    static let units: [String: MeasureUnit] = [
        "غرام": .gram, "جرام": .gram, "جم": .gram, "غ": .gram, "غم": .gram, "g": .gram, "gram": .gram, "grams": .gram, "gr": .gram,
        "كيلو": .kilogram, "كغ": .kilogram, "كجم": .kilogram, "kg": .kilogram,
        "مل": .ml, "ml": .ml, "لتر": .liter, "l": .liter,
        "كوب": .cup, "اكواب": .cup, "كاس": .cup, "كاسه": .cup, "cup": .cup, "cups": .cup, "glass": .cup,
        "tablespoon": .tablespoon, "tablespoons": .tablespoon, "tbsp": .tablespoon, "teaspoon": .teaspoon, "teaspoons": .teaspoon, "tsp": .teaspoon,
        "ملعقه": .tablespoon, "ملاعق": .tablespoon,
        "حبه": .piece, "حبات": .piece, "حبوب": .piece, "قطعه": .piece, "قطع": .piece, "piece": .piece, "pieces": .piece, "رغيف": .piece, "فص": .piece, "فصوص": .piece,
        "شريحه": .slice, "شرايح": .slice, "slice": .slice, "slices": .slice,
        "صحن": .plate, "طبق": .plate, "plate": .plate, "علبه": .can, "can": .can,
    ]
    static let duals: [String: MeasureUnit] = [
        "كوبين": .cup, "كاسين": .cup, "ملعقتين": .tablespoon, "حبتين": .piece, "قطعتين": .piece, "شريحتين": .slice, "صحنين": .plate, "علبتين": .can, "رغيفين": .piece,
    ]
    static let noise: Set<String> = ["من", "of", "اكلت", "شربت", "كلت", "تناولت", "ate", "had", "i", "the", "some", "انا", "اليوم", "مع", "with", "and",
        "تقريبا", "حوالي", "على", "بعد", "فطرت", "تغديت", "تعشيت", "الفطور", "الغداء", "الغدا", "العشاء", "العشا", "about"]
    static let fractions: [Character: Double] = ["½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1.0 / 3, "⅔": 2.0 / 3, "⅛": 0.125]

    public func parse(_ text: String) -> [ParsedItem] {
        var t = text
        for s in ["،", ",", "\n", "+", ";", "؛"] { t = t.replacingOccurrences(of: s, with: " | ") }
        var parts: [[String]] = [[]]
        for raw in Self.expand(t) {
            if raw == "|" || raw == "و" || raw == "and" || raw == "with" || raw == "مع" { parts.append([]); continue }
            if raw.count > 1, raw.hasPrefix("و") {
                let rest = String(raw.dropFirst())
                let countable = Double(rest) != nil || Self.numbers[rest] != nil || Self.units[rest] != nil || Self.duals[rest] != nil
                if countable && !(rest == "نص" || rest == "نصف" || rest == "ربع") {
                    parts.append([rest]); continue
                }
                if Self.numbers[rest] != nil, !(parts.last ?? []).isEmpty {      // "كوب ونص"
                    // A fraction before any food name adds to the amount; otherwise it starts a new item.
                    let last = parts[parts.count - 1]
                    let onlyAmount = last.allSatisfy { Double($0) != nil || Self.numbers[$0] != nil || Self.units[$0] != nil || Self.duals[$0] != nil }
                    if onlyAmount { parts[parts.count - 1].append("+" + rest) } else { parts.append([rest]) }
                    continue
                }
                if !(parts.last ?? []).isEmpty, !isFood(raw), rest.count > 1 { parts.append([rest]); continue }
            }
            parts[parts.count - 1].append(raw)
        }
        return parts.compactMap(item)
    }

    /// One ingredient line, never split.
    public func line(_ text: String) -> ParsedItem? {
        var cut = text
        for sep in ["(", ",", "،"] { if let r = cut.range(of: sep), r.lowerBound > cut.startIndex { cut = String(cut[..<r.lowerBound]) } }
        return item(Self.expand(cut))
    }

    private static func expand(_ s: String) -> [String] {
        var t = ""
        var prev: Character = " "
        for ch in s {
            if let f = fractions[ch] { t += " \(f) "; prev = " "; continue }
            // Split "100g" and "100جرام".
            if (prev.isNumber && ch.isLetter) || (prev.isLetter && prev != "و" && ch.isNumber) { t += " " }
            t.append(ch); prev = ch
        }
        return t.split(whereSeparator: \.isWhitespace).flatMap { tok -> [String] in
            let s = String(tok)
            if s == "|" { return [s] }
            if let slash = s.firstIndex(of: "/"), let a = Fmt.parse(String(s[..<slash])), let b = Fmt.parse(String(s[s.index(after: slash)...])), b > 0 {
                return [String(a / b)]
            }
            if let v = Fmt.parse(s) { return [String(v)] }
            return TextNorm.fold(s).split(separator: " ").map(String.init)
        }
    }

    private func item(_ words: [String]) -> ParsedItem? {
        var qty: Double?, unit: MeasureUnit?, rest: [String] = []
        for (i, w) in words.enumerated() {
            if rest.isEmpty || i == words.count - 1 || unit == nil {
                if w.hasPrefix("+"), let f = Self.numbers[String(w.dropFirst())] { qty = (qty ?? 1) + f; continue }
                if let v = Double(w) { qty = qty.map { $0 < 1 || v >= 1 ? $0 * v : $0 + v } ?? v; continue }
                if let v = Self.numbers[w] { qty = (qty ?? 1) * v; continue }
                if let u = Self.duals[w] { qty = (qty ?? 1) * 2; unit = u; continue }
                if let u = Self.units[w], unit == nil { unit = u; continue }
            }
            if w == "صغيره" && unit == .tablespoon { unit = .teaspoon; continue }
            if w == "كبيره" && unit == .tablespoon { continue }
            if Self.noise.contains(w) { continue }
            // Dual foods: بيضتين → 2 × بيض
            if rest.isEmpty, qty == nil, w.count > 5, w.hasSuffix("تين") { qty = 2; rest.append(String(w.dropLast(3))); continue }
            rest.append(w)
        }
        guard !rest.isEmpty else { return nil }
        return ParsedItem(quantity: qty ?? 1, unit: unit, query: rest.joined(separator: " "))
    }
}

extension ParsedItem {
    /// Finds the best food and converts the spoken unit to one of its servings.
    public func resolve(in db: FoodDatabase, extra: [Food] = []) -> Portion? {
        let q = TextNorm.fold(query)
        var food = extra.first { TextNorm.fold($0.name) == q } ?? db.meant(query)
        if food == nil {   // drop trailing words until something matches: "رز ابيض بايت" → "رز ابيض"
            var w = query.split(separator: " ")
            while food == nil, w.count > 1 { w.removeLast(); food = db.meant(w.joined(separator: " ")) }
        }
        guard let f = food else { return nil }
        if let u = unit, u != .piece {
            if let hint = u.labelHint, let i = f.servings.firstIndex(where: { $0.label.contains(hint) }) {
                return Portion(food: f, servingIndex: i, quantity: quantity)
            }
            if let g = u.grams, let i = f.gramServingIndex { return Portion(food: f, servingIndex: i, quantity: quantity * g) }
        }
        return Portion(food: f, servingIndex: 0, quantity: quantity)
    }
}
