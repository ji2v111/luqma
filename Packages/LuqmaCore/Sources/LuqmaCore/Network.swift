import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum OpenFoodFacts {
    static let fields = "code,product_name,product_name_ar,product_name_en,brands,serving_quantity,nutriments"

    static func request(_ url: URL) -> URLRequest {
        var r = URLRequest(url: url, timeoutInterval: 12)
        r.setValue("LuqmaFoodDiary/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        return r
    }
    public static func productRequest(_ barcode: String) -> URLRequest? {
        let digits = barcode.filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        return URL(string: "https://world.openfoodfacts.org/api/v2/product/\(digits).json?fields=\(fields)").map(request)
    }
    public static func searchRequest(_ text: String) -> URLRequest? {
        var c = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
        c.queryItems = [.init(name: "search_terms", value: text), .init(name: "search_simple", value: "1"), .init(name: "action", value: "process"),
                        .init(name: "json", value: "1"), .init(name: "page_size", value: "30"), .init(name: "fields", value: fields)]
        return c.url.map(request)
    }

    static func number(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }
    static func food(_ p: [String: Any]) -> Food? {
        guard let n = p["nutriments"] as? [String: Any] else { return nil }
        let name = ["product_name_ar", "product_name", "product_name_en"].lazy.compactMap { (p[$0] as? String)?.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
        func g(_ k: String) -> Double? { number(n[k + "_100g"]) }
        let kcal = g("energy-kcal") ?? g("energy-kj").map { $0 / 4.184 } ?? g("energy").map { $0 / 4.184 }
        guard let name, let kcal, kcal >= 0, kcal <= 950 else { return nil }
        var out = Nutrients([.calories: kcal])
        let grams: [(Nutrient, String)] = [(.carbs, "carbohydrates"), (.fat, "fat"), (.protein, "proteins"), (.fiber, "fiber"), (.sugar, "sugars"),
                                           (.saturatedFat, "saturated-fat"), (.polyFat, "polyunsaturated-fat"), (.monoFat, "monounsaturated-fat"), (.transFat, "trans-fat")]
        for (k, s) in grams { out.set(k, g(s)) }
        let mg: [(Nutrient, String)] = [(.cholesterol, "cholesterol"), (.sodium, "sodium"), (.potassium, "potassium"), (.vitaminC, "vitamin-c"), (.calcium, "calcium"), (.iron, "iron")]
        for (k, s) in mg { out.set(k, g(s).map { $0 * 1000 }) }
        out.set(.vitaminA, g("vitamin-a").map { $0 * 1_000_000 })
        let code = (p["code"] as? String) ?? newID()
        let brand = (p["brands"] as? String)?.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
        return .per100g(id: "off:" + code, name: name, brand: brand, barcode: FoodDatabase.normalizeBarcode(code), nutrients: out,
                        serving: nil, grams: number(p["serving_quantity"]), source: .off)
    }
    public static func parseProduct(_ d: Data) -> Food? {
        ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any]).flatMap { $0["product"] as? [String: Any] }.flatMap(food)
    }
    public static func parseSearch(_ d: Data) -> [Food] {
        (((try? JSONSerialization.jsonObject(with: d)) as? [String: Any])?["products"] as? [[String: Any]] ?? []).compactMap(food)
    }
}

/// Reads schema.org Recipe data (JSON-LD), which most recipe sites publish.
public enum RecipeImporter {
    public struct Page: Equatable, Sendable {
        public var name: String, servings: Double, ingredients: [String], steps: [String]
    }

    public static func parse(html: String) -> Page? {
        var rest = html[...]
        while let tag = rest.range(of: "application/ld+json", options: .caseInsensitive) {
            guard let open = rest[tag.upperBound...].range(of: ">"),
                  let close = rest[open.upperBound...].range(of: "</script", options: .caseInsensitive) else { return nil }
            let body = rest[open.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if let json = try? JSONSerialization.jsonObject(with: Data(body.utf8), options: .fragmentsAllowed), let r = find(json) { return page(r) }
            rest = rest[close.upperBound...]
        }
        return nil
    }
    private static func find(_ j: Any) -> [String: Any]? {
        if let a = j as? [Any] { return a.lazy.compactMap(find).first }
        guard let d = j as? [String: Any] else { return nil }
        let types = (d["@type"] as? [String]) ?? [(d["@type"] as? String) ?? ""]
        if types.contains("Recipe"), d["recipeIngredient"] != nil { return d }
        return d["@graph"].flatMap(find) ?? d["mainEntity"].flatMap(find)
    }
    private static func page(_ d: [String: Any]) -> Page {
        let y = (d["recipeYield"] as? [Any])?.first ?? d["recipeYield"]
        let digits = "\(y ?? "")".drop { !$0.isNumber }.prefix { $0.isNumber }
        return Page(name: clean(d["name"] as? String ?? "وصفة"), servings: Fmt.parse(String(digits)).flatMap { $0 > 0 ? $0 : nil } ?? 1,
                    ingredients: (d["recipeIngredient"] as? [String] ?? []).map(clean), steps: steps(d["recipeInstructions"]))
    }
    private static func steps(_ j: Any?) -> [String] {
        if let s = j as? String { return s.split(whereSeparator: \.isNewline).map { clean(String($0)) }.filter { !$0.isEmpty } }
        if let a = j as? [Any] { return a.flatMap { steps($0) } }
        if let d = j as? [String: Any] { return d["itemListElement"].map { steps($0) } ?? (d["text"] as? String).map { [clean($0)] } ?? [] }
        return []
    }
    static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (a, b) in ["&amp;": "&", "&nbsp;": " ", "&#39;": "'", "&quot;": "\"", "&frac12;": "½", "&frac14;": "¼"] { t = t.replacingOccurrences(of: a, with: b) }
        return t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// Optional: the Claude Messages API, used only when the user saves their own key.
public enum Claude {
    public static let model = "claude-opus-5-6"
    public struct Failure: LocalizedError, Sendable { public let message: String; public var errorDescription: String? { message } }

    static func request(key: String, body: [String: Any]) throws -> URLRequest {
        var r = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!, timeoutInterval: 120)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.setValue(key, forHTTPHeaderField: "x-api-key")
        r.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        r.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        r.httpBody = try JSONSerialization.data(withJSONObject: body.merging(["model": model, "max_tokens": 16000, "fallbacks": "default"]) { a, _ in a })
        return r
    }

    public static func mealScan(key: String, jpeg: Data, hint: String) throws -> URLRequest {
        let num = ["type": "number"], str = ["type": "string"]
        let item: [String: Any] = ["type": "object", "additionalProperties": false,
                                   "properties": ["name": str, "grams": num, "calories": num, "protein": num, "carbs": num, "fat": num],
                                   "required": ["name", "grams", "calories", "protein", "carbs", "fat"]]
        let schema: [String: Any] = ["type": "object", "additionalProperties": false, "properties": ["items": ["type": "array", "items": item]], "required": ["items"]]
        let ask = "حدد الأطعمة الظاهرة في الصورة. لكل صنف اكتب اسمه بـ\(Lang.isEnglish ? "الإنجليزية" : "العربية")، ووزنه التقريبي بالغرام كما يظهر، ثم السعرات والبروتين والكربوهيدرات والدهون لهذا الوزن كاملًا. إذا لم يوجد طعام أرجع قائمة فارغة."
        return try request(key: key, body: [
            "output_config": ["effort": "medium", "format": ["type": "json_schema", "schema": schema]],
            "messages": [["role": "user", "content": [
                ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]],
                ["type": "text", "text": hint.isEmpty ? ask : ask + "\nملاحظة من المستخدم: " + hint],
            ]]],
        ])
    }

    public static func coach(key: String, context: String, turns: [(user: Bool, text: String)]) throws -> URLRequest {
        try request(key: key, body: [
            "system": "أنت مدرب تغذية داخل تطبيق يوميات أكل. أجب بلغة سؤال المستخدم وباختصار وبخطوات عملية مبنية على بيانات المستخدم أدناه. لا تشخّص أمراضًا ولا تنصح بجرعات أدوية، ووجّه للطبيب عند الحاجة.\n\n" + context,
            "output_config": ["effort": "medium"],
            "messages": turns.map { ["role": $0.user ? "user" : "assistant", "content": $0.text] },
        ])
    }

    public static func text(_ data: Data, status: Int) throws -> String {
        let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard status == 200 else {
            let m = (j["error"] as? [String: Any])?["message"] as? String
            throw Failure(message: status == 401 ? L("مفتاح Claude غير صحيح") : status == 429 ? L("تجاوزت حد الاستخدام، حاول بعد قليل") : L("تعذر الاتصال بـClaude") + " (\(status)) \(m ?? "")")
        }
        switch j["stop_reason"] as? String {
        case "refusal": throw Failure(message: L("اعتذر Claude عن هذا الطلب"))
        case "schema_enforcement_failed", "max_tokens": throw Failure(message: L("الرد غير مكتمل، حاول مرة ثانية"))
        default: break
        }
        let blocks = j["content"] as? [[String: Any]] ?? []
        let t = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard !t.isEmpty else { throw Failure(message: L("وصل رد فارغ")) }
        return t
    }

    public static func meal(_ data: Data, status: Int) throws -> [Food] {
        struct Reply: Decodable { struct Item: Decodable { var name: String; var grams, calories, protein, carbs, fat: Double }; var items: [Item] }
        let r = try JSONDecoder().decode(Reply.self, from: Data(try text(data, status: status).utf8))
        return r.items.filter { $0.grams > 0 && $0.calories >= 0 }.map { i in
            .per100g(id: "ai:" + newID(), name: i.name, nutrients: Nutrients(calories: i.calories, carbs: i.carbs, fat: i.fat, protein: i.protein) * (100 / i.grams),
                     serving: "الكمية المقدرة", grams: i.grams, source: .ai)
        }
    }
}
