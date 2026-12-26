import Foundation

public enum TextNorm {
    /// Must stay in step with `norm` in Tools/build_food_db.py.
    public static func fold(_ s: String) -> String {
        var out = ""
        for u in s.lowercased().decomposedStringWithCompatibilityMapping.unicodeScalars {
            if u.properties.canonicalCombiningClass != .notReordered { continue }
            switch u {
            case "أ", "إ", "آ", "ٱ": out += "ا"
            case "ة": out += "ه"
            case "ى": out += "ي"
            case "ؤ": out += "و"
            case "ئ": out += "ي"
            case "ـ": continue
            default:
                if let n = u.properties.numericValue, u.properties.generalCategory == .decimalNumber { out += String(Int(n)) }
                else if CharacterSet.alphanumerics.contains(u) { out.unicodeScalars.append(u) }
                else { out += " " }
            }
        }
        return out.split(separator: " ").joined(separator: " ")
    }
}

/// The read-only food database shipped with the app.
public final class FoodDatabase {
    private let db: SQLite
    private static let cols = "id,ref,name,name_en,brand,barcode,src,serving,grams,calories,protein,fat,carbs,fiber,sugar,saturatedFat,transFat,cholesterol,sodium,potassium,calcium,iron,vitaminC,vitaminA"
    private static let keys: [Nutrient] = [.calories, .protein, .fat, .carbs, .fiber, .sugar, .saturatedFat, .transFat, .cholesterol, .sodium, .potassium, .calcium, .iron, .vitaminC, .vitaminA]

    public init(path: String) throws { db = try SQLite(path: path, readOnly: true) }

    private func food(_ r: SQLite.Row) -> Food {
        var n: [Nutrient: Double] = [:]
        for (i, k) in Self.keys.enumerated() { if let v = r.double(Int32(9 + i)) { n[k] = v } }
        let src: FoodSource = [0: .usda, 1: .dish, 2: .usda][r.int(6)] ?? .off
        return .per100g(id: r.text(1) ?? "", name: (r.text(2) ?? "").undotted, nameEn: r.text(3)?.undotted, brand: r.text(4), barcode: r.text(5),
                        nutrients: Nutrients(n), serving: r.text(7), grams: r.double(8), source: src)
    }

    /// Drops the Arabic article so "الرز" also finds "رز".
    private static func stem(_ w: String) -> String {
        w.count > 4 && w.hasPrefix("ال") ? String(w.dropFirst(2)) : w
    }

    public func search(_ text: String, limit: Int = 40) -> [Food] {
        let words = TextNorm.fold(text).split(separator: " ").map { Self.stem(String($0)) }
        guard !words.isEmpty else { return [] }
        var found = search(words, exact: text.lowercased(), limit: limit)
        if found.isEmpty {
            let bulk = words.map(Staples.bulk)
            if bulk != words { found = search(bulk, exact: bulk.joined(separator: " "), limit: limit) }
        }
        if words.count == 1, let n = Staples.name(words[0]), let f = named(n) { found = Array(([f] + found.filter { $0.id != f.id }).prefix(limit)) }
        return found
    }
    private func search(_ words: [String], exact: String, limit: Int, curated: Bool = false) -> [Food] {
        let match = words.map { "\"\($0)\"*" }.joined(separator: " ")
        // Whole-name and whole-word hits first, then common foods, then short names.
        let sql = """
        select \(Self.cols) from food join (select rowid r, rank k from food_fts where food_fts match ? limit 4000) on r=id \(curated ? "where src<2" : "")
        order by pop + (case when lower(name)=? then 700 else 0 end) - length(name)*4 - k*20 desc limit ?
        """
        return (try? db.query(sql, [match, exact, limit], food)) ?? []
    }

    private lazy var repair = NameRepair((try? db.query("select name, name_en from food where src<2 order by id") { [$0.text(0), $0.text(1)].compactMap { $0 } })?.flatMap { $0 } ?? [])
    /// The food a spoken or typed name most likely means. A name that only a packaged product matches is corrected only when the mistake is tiny.
    public func meant(_ text: String) -> Food? {
        let found = search(text, limit: 1).first
        if let f = found, f.source != .off { return f }
        return repair.fix(text, most: found == nil ? 2 : 0.5) { q in
            let w = TextNorm.fold(q).split(separator: " ").map { Self.stem(String($0)) }
            if w.count == 1, let n = Staples.name(w[0]), let f = self.named(n) { return f }
            return self.search(w, exact: q, limit: 1, curated: true).first
        } ?? found
    }

    /// EAN-13 codes that start with zero are the same product as their UPC-A form.
    public static func normalizeBarcode(_ code: String) -> String {
        let digits = code.compactMap { $0.wholeNumberValue }.map(String.init).joined()
        return String(digits.drop { $0 == "0" })
    }
    public func barcode(_ code: String) -> Food? {
        let c = Self.normalizeBarcode(code)
        return c.isEmpty ? nil : try? db.query("select \(Self.cols) from food where barcode=? limit 1", [c], food).first
    }
    public func byRef(_ ref: String) -> Food? {
        try? db.query("select \(Self.cols) from food where ref=? limit 1", [ref], food).first
    }
    /// Exact name, for the built-in recipes.
    public func named(_ name: String) -> Food? {
        try? db.query("select \(Self.cols) from food where name=? and src<2 limit 1", [name], food).first
    }
    /// A kitchen is shown by the dish that says it best; the rest by their first.
    public static let faces = ["سعودي": "كبسة لحم", "يمني": "سلتة", "إماراتي": "بلاليط", "كويتي وبحريني وقطري": "مجبوس روبيان", "عماني": "شواء عماني", "عراقي": "دولمة عراقية", "سوري": "كباب حلبي", "لبناني": "تبولة", "فلسطيني وأردني": "منسف لحم", "مصري": "كشري", "مغربي": "كسكس بسبع خضار", "جزائري وتونسي وليبي": "عجة مرقاز", "تركي": "سيميت", "هندي": "دال تادكا", "صيني": "لو مين خضار", "ياباني": "سوشي رول", "كوري": "بيبيمباب", "إيطالي": "بيتزا نابوليتانا", "فرنسي": "كرواسون سادة", "أمريكي": "برجر سماش دبل", "مكسيكي": "تاكو لحم", "يوناني": "سلطة يونانية", "صحي ونباتي": "بوكي بول سلمون", "مشروبات وحلويات مقاهي": "لاتيه", "إسباني وبرتغالي": "باييلا مأكولات بحرية", "بريطاني وإيرلندي": "فطور إنجليزي حلال", "ألماني ونمساوي وسويسري": "بريتزل ألماني", "تايلندي": "توم يوم روبيان", "إيراني": "جوجه كباب", "شرق أوروبي": "بورش"]
    /// The kitchens of the prepared dishes, largest first.
    public func kitchens() -> [(name: String, count: Int)] {
        (try? db.query("select brand, count(*) from food where src=1 and brand is not null group by brand order by 2 desc, 1") { ($0.text(0) ?? "", $0.int(1)) }) ?? []
    }
    public func dishes(of kitchen: String) -> [Food] { (try? db.query("select \(Self.cols) from food where src=1 and brand=? order by id", [kitchen], food)) ?? [] }
    /// Names of the foods curated in Arabic.
    public func curatedNames() throws -> [String] { try db.query("select name from food where src<2 order by id") { $0.text(0) ?? "" } }
    /// The same in both languages.
    func names() throws -> [String] { try db.query("select name, name_en from food where src<2") { [$0.text(0), $0.text(1)].compactMap { $0 } }.flatMap { $0 } }
    public var count: Int { (try? db.query("select count(*) from food") { $0.int(0) }.first) ?? 0 }
}
