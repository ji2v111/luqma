import Foundation

/// What the cooking pages work out from a recipe's own text.
public enum Cooking {
    /// Minutes named in a step, for its timer.
    public static func minutes(_ step: String) -> Int? {
        let w = step.split(separator: " ")
        for (i, x) in w.enumerated().dropFirst() where ["دقيق", "دقائق", "min"].contains(where: x.hasPrefix) { if let n = Int(w[i - 1]) { return n } }
        return nil
    }
    /// "أضف {4c} ماء" is written for the whole recipe: cups (c) and spoons (s) follow the number of people.
    public static func step(_ text: String, _ k: Double = 1) -> String {
        var out = "", rest = tr(text)[...]
        while let a = rest.firstIndex(of: "{"), let b = rest[a...].firstIndex(of: "}") {
            let t = rest[rest.index(after: a)..<b]
            out += rest[..<a]
            if let v = Double(t.dropLast()), let u = t.last, u == "c" || u == "s" { out += measure(v * k, cup: u == "c") } else { out += rest[a...b] }
            rest = rest[rest.index(after: b)...]
        }
        return out + rest
    }
    private static func measure(_ v: Double, cup: Bool) -> String {
        let en = Lang.isEnglish
        // A thin slice of a cup is easier to measure with a spoon, and less than a quarter of a spoon is a pinch.
        if cup, v < 0.2 { let n = max(1, Int((v * 16).rounded())); return en ? "\(n) tbsp of" : n == 1 ? "ملعقة كبيرة" : n == 2 ? "ملعقتين كبيرة" : "\(n) ملاعق كبيرة" }
        let q = (v * 4).rounded() / 4, whole = Int(q), part = ["", "¼", "½", "¾"][Int((q - Double(whole)) * 4)]
        if q < 0.25 { return en ? "a pinch of" : "رشة" }
        if en { return "\(whole > 0 ? String(whole) : "")\(part) \(cup ? "cup" : "spoon")\(q > 1 ? "s" : "") of" }
        let one = cup ? "كوب" : "ملعقة"
        if q == 0.25 { return "ربع " + one }; if q == 0.5 { return "نصف " + one }; if q == 1 { return one }; if q == 2 { return cup ? "كوبين" : "ملعقتين" }
        return part.isEmpty && whole <= 10 ? "\(whole) \(cup ? "أكواب" : "ملاعق")" : "\(whole > 0 ? String(whole) : "")\(part) \(one)"
    }
    private static let plain: Set<String> = ["صدر", "فخذ", "حب", "جاف", "كامل", "قليل", "الدسم", "زيتون", "عربي", "دوار"]
    private static func words(_ s: String) -> Set<String> {
        Set(TextNorm.fold(s).split(separator: " ").flatMap { w -> [String] in
            let w = String(w); var out = [w]
            for p in ["وال", "بال", "لل", "ال", "و", "ب"] where w.hasPrefix(p) && w.count > p.count + 1 { out.append(String(w.dropFirst(p.count))) }
            return out
        })
    }
    /// The ingredients a step talks about, so their drawings can stand beside it.
    public static func used(_ step: String, _ all: [Portion]) -> [Portion] {
        let said = words(step)
        return all.filter { p in
            let n = TextNorm.fold(p.food.name).split(separator: " ").map(String.init).filter { !plain.contains($0) }
            guard let first = n.first else { return said.contains(TextNorm.fold(p.food.name)) }
            return said.contains(first) || (["جبن", "صوص", "لحم", "رز"].contains(first) && n.count > 1 && said.contains(n[1]))
        }
    }
    /// The weights are of cooked food where the name says so; the page then says it beside the weight.
    public static func cooked(_ name: String) -> Bool { !name.hasPrefix("بيض ") && ["مطبوخ", "مشوي", "مسلوق"].contains { name.contains($0) } }
    /// "رز بسمتي مطبوخ" → "رز بسمتي": a list of ingredients names what you buy.
    public static func name(_ f: Food) -> String {
        if Lang.isEnglish {
            for p in ["Cooked ", "Grilled ", "Boiled ", "Baked ", "Roast "] where f.title.hasPrefix(p) { let s = f.title.dropFirst(p.count); return s.prefix(1).uppercased() + s.dropFirst() }
            return f.title
        }
        for e in [" مطبوخة", " مطبوخ", " مشوية", " مشوي", " مسلوقة", " مسلوق"] where f.name.hasSuffix(e) { return String(f.name.dropLast(e.count)) }
        return f.name
    }
    /// About how much to weigh before cooking, from the cooked weight a recipe counts with.
    public static func raw(_ name: String, _ grams: Double) -> Double? {
        guard cooked(name), !name.contains("خضراء") else { return nil }
        let keeps: [(String, Double)] = [("رز", 2.9), ("معكرونة", 2.2), ("نودلز", 2.5), ("عدس", 2.4), ("حمص", 2.4), ("فاصوليا", 2.4), ("برغل", 2.8), ("كينوا", 2.8), ("كسكس", 2.5), ("دجاج", 0.72), ("لحم", 0.72), ("سلمون", 0.8), ("سمك", 0.8), ("هامور", 0.8), ("تونة", 0.8), ("روبيان", 0.8)]
        guard let k = keeps.first(where: { name.contains($0.0) })?.1 else { return nil }
        return (grams / k / 10).rounded() * 10
    }
    /// "≈ 2 حبة" beside the grams, when the food has a household serving.
    public static func home(_ p: Portion, _ grams: Double) -> (count: Double, label: String)? {
        guard let s = p.food.servings.first, let label = s.label.components(separatedBy: " (").first, ["حبة", "ملعقة كبيرة", "كوب", "شريحة", "رغيف"].contains(label), s.multiplier > 0 else { return nil }
        let n = (grams / (s.multiplier * 100) * 2).rounded() / 2
        return n >= 0.5 && n <= 24 ? (n, label) : nil
    }
}
