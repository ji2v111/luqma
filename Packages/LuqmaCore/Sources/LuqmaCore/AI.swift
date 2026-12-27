import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A service the user can add with their own key. Requests go straight from the phone to it.
public struct AIProvider: Identifiable, Hashable, Sendable {
    public var id, name, base, keys, prefer: String
    /// Nearly every service speaks OpenAI's chat format; Claude has its own.
    public var native: Bool { id == "claude" }

    /// id | name | address | page where keys are made | models to pick first (a regular expression)
    /// The web app reads the same table (see web/build.js), so keep one service per line.
    static let table = #"""
    claude | Claude | https://api.anthropic.com/v1 | https://platform.claude.com/settings/keys | ^claude-opus-[\d-]+$
    openai | ChatGPT | https://api.openai.com/v1 | https://platform.openai.com/api-keys | ^gpt-[\d.]+$
    gemini | Gemini | https://generativelanguage.googleapis.com/v1beta/openai | https://aistudio.google.com/apikey | ^gemini-[\d.]+-flash$
    openrouter | OpenRouter | https://openrouter.ai/api/v1 | https://openrouter.ai/settings/keys | ^openrouter/auto$
    grok | Grok | https://api.x.ai/v1 | https://console.x.ai | ^grok-[\d.-]+$
    deepseek | DeepSeek | https://api.deepseek.com/v1 | https://platform.deepseek.com/api_keys | ^deepseek-(chat|v[\d.]+)
    mistral | Mistral | https://api.mistral.ai/v1 | https://console.mistral.ai/api-keys | ^mistral-(medium|large)-latest$
    groq | Groq | https://api.groq.com/openai/v1 | https://console.groq.com/keys | (scout|maverick|versatile)
    qwen | Qwen | https://dashscope-intl.aliyuncs.com/compatible-mode/v1 | https://bailian.console.alibabacloud.com | ^qwen[\d.]*-(plus|vl-plus)$
    kimi | Kimi | https://api.moonshot.ai/v1 | https://platform.moonshot.ai/console/api-keys | ^kimi-k[\d.]+
    glm | GLM | https://api.z.ai/api/paas/v4 | https://z.ai/manage-apikey/apikey-list | ^glm-[\d.]+v?$
    perplexity | Perplexity | https://api.perplexity.ai | https://www.perplexity.ai/settings/api | ^sonar$
    cohere | Cohere | https://api.cohere.ai/compatibility/v1 | https://dashboard.cohere.com/api-keys | ^command-a
    together | Together | https://api.together.xyz/v1 | https://api.together.ai/settings/api-keys | (Llama|Qwen).*Instruct
    fireworks | Fireworks | https://api.fireworks.ai/inference/v1 | https://app.fireworks.ai/settings/users/api-keys | (llama|qwen).*instruct
    cerebras | Cerebras | https://api.cerebras.ai/v1 | https://cloud.cerebras.ai | (llama|gpt-oss)
    nvidia | NVIDIA | https://integrate.api.nvidia.com/v1 | https://build.nvidia.com | llama.*instruct
    huggingface | Hugging Face | https://router.huggingface.co/v1 | https://huggingface.co/settings/tokens | (Llama|Qwen).*Instruct
    deepinfra | DeepInfra | https://api.deepinfra.com/v1/openai | https://deepinfra.com/dash/api_keys | (Llama|Qwen).*Instruct
    custom |  |  |  |
    """#
    public static let all: [AIProvider] = table.split(separator: "\n").map { l in
        let p = l.components(separatedBy: " | ").map { $0.trimmingCharacters(in: .whitespaces) } + ["", "", "", "", ""]
        return AIProvider(id: p[0].replacingOccurrences(of: " |", with: ""), name: p[1], base: p[2], keys: p[3], prefer: p[4])
    }
}

/// A service the user added: its key and the model they chose.
public struct AIAccount: Codable, Identifiable, Hashable, Sendable {
    public var id: String, key: String, model: String
    /// Only for a service the user typed in themselves.
    public var name: String?, base: String?
    public init(id: String, key: String, model: String = "", name: String? = nil, base: String? = nil) { self.id = id; self.key = key; self.model = model; self.name = name; self.base = base }
    public var provider: AIProvider { AIProvider.all.first { $0.id == id } ?? AIProvider(id: id, name: id, base: "", keys: "", prefer: "") }
    public var title: String { name?.isEmpty == false ? name! : provider.name }
    var address: String { (base ?? provider.base).trimmingCharacters(in: CharacterSet(charactersIn: "/ \n")) }
}

/// What went wrong, in words the user can act on.
public struct AIFailure: LocalizedError, Equatable, Sendable {
    public enum Kind: String, Sendable { case key, credit, limit, daily, denied, region, model, vision, long, busy, offline, time, blocked, refuse, cut, other }
    public var kind: Kind, title: String, text: String
    /// The service's own words, for whoever wants them.
    public var detail: String?
    /// Seconds until it is worth trying again, when the service says so.
    public var wait: Double?
    public var errorDescription: String? { title + "\n" + text }
    /// Trying the same thing again may work. The rest need a change in the settings first.
    public var canRetry: Bool { [.limit, .busy, .offline, .time, .blocked, .cut, .other].contains(kind) }

    public init(_ kind: Kind, _ p: String, detail: String? = nil, wait: Double? = nil, status: Int = 0) {
        self.kind = kind; self.detail = detail; self.wait = wait
        let code = status == 0 ? "" : String(status)
        switch kind {
        case .key: title = L("المفتاح غير مقبول"); text = L("تأكد إنك نسخته كامل من صفحة \(p)، أو سوّ مفتاح جديد")
        case .credit: title = L("الرصيد خلص"); text = L("حسابك في \(p) ما فيه رصيد كافي. اشحنه من صفحة المزود، أو استخدم مزودًا ثانيًا")
        case .limit: title = L("وصلت حد الطلبات"); text = L("\(p) يسمح بعدد محدود من الطلبات في وقت قصير. انتظر شوي وحاول مرة ثانية")
        case .daily: title = L("خلص حدك اليومي"); text = L("وصلت الحد اليومي لهذا النموذج في \(p). انتظر لين يتجدد، أو اختر نموذجًا أو مزودًا ثانيًا")
        case .denied: title = L("ما عندك صلاحية"); text = L("مفتاحك في \(p) ما يسمح بهذا النموذج. اختر نموذجًا ثانيًا أو عدّل صلاحيات المفتاح")
        case .region: title = L("غير متاح في منطقتك"); text = L("\(p) ما يقدم خدمته من مكانك. اختر مزودًا ثانيًا")
        case .model: title = L("النموذج غير متاح"); text = L("هذا النموذج انشال من \(p) أو اسمه غير صحيح. اختر نموذجًا ثانيًا")
        case .vision: title = L("النموذج ما يقرأ الصور"); text = L("اختر نموذجًا يدعم الصور من إعدادات \(p)")
        case .long: title = L("الطلب أطول من المسموح"); text = L("ابدأ محادثة جديدة، أو اختر من \(p) نموذجًا يستوعب أكثر")
        case .busy: title = L("خوادم المزود مضغوطة"); text = L("المشكلة من \(p) مو منك. حاول بعد شوي")
        case .offline: title = L("ما فيه إنترنت"); text = L("سؤال \(p) يحتاج نت. باقي التطبيق شغّال بدونه")
        case .time: title = L("تأخر الرد"); text = L("\(p) ما رد في الوقت المتوقع. حاول مرة ثانية أو اختر نموذجًا أسرع")
        case .blocked: title = L("ما وصلنا للمزود"); text = L("ما قدرنا نتصل بـ\(p). تأكد من النت ومن العنوان وحاول مرة ثانية")
        case .refuse: title = L("النموذج اعتذر"); text = L("\(p) ما جاوب على هذا الطلب. غيّر صياغته وحاول")
        case .cut: title = L("الرد ما كمل"); text = L("وصل رد ناقص من \(p). حاول مرة ثانية")
        case .other: title = L("صار خطأ من المزود"); text = L("رد \(p) بخطأ \(code). حاول مرة ثانية")
        }
    }

    /// Services word the same problem differently, so both the status and the text are read. The web app has the same rules in ai.js.
    static func read(_ status: Int, _ body: String, message: String?, after: String?, name: String, image: Bool) -> AIFailure {
        let t = body.lowercased()
        func has(_ p: String) -> Bool { t.range(of: p, options: .regularExpression) != nil }
        let kind: Kind
        if status == 402 || has(#"insufficient[_ ](quota|balance|credit|funds)|credit[_ ]balance|out of credits|(spend|usage)[_ ]limit[_ ]reached|billing_|arrearage|resource package|payment required"#) { kind = .credit }
        else if has(#"unsupported_country|country, region|location is not supported|not available in your (country|region|location)"#) { kind = .region }
        else if status == 429 { kind = has(#"per[ _-]?day|daily|\brpd\b|\btpd\b"#) ? .daily : .limit }
        else if status == 401 || has(#"(invalid|incorrect|missing)[^.]{0,20}(api|auth)[ _-]?key|api[ _]key[ _](not valid|invalid)|authentication_error"#) { kind = .key }
        else if image, (400...422).contains(status), has(#"image|vision|multimodal|modalit"#) { kind = .vision }
        else if status == 403 { kind = .denied }
        else if status == 413 || has(#"context[_ ]length|maximum context|too many tokens|(prompt|request|input)[^.]{0,20}too (long|large)"#) { kind = .long }
        else if status == 404 || has(#"model[_ ]not[_ ]found|does not exist|decommissioned|unknown model|invalid model|no endpoints"#) { kind = .model }
        else if status == 408 || status == 504 { kind = .time }
        else if status >= 500 || has("overloaded") { kind = .busy }
        else { kind = .other }
        return AIFailure(kind, name, detail: message.map { String($0.prefix(300)) }, wait: [.limit, .daily, .busy].contains(kind) ? seconds(after, t) : nil, status: status)
    }
    /// From the Retry-After header, or from words such as "try again in 1m20s" or `"retryDelay": "34s"`.
    static func seconds(_ header: String?, _ t: String) -> Double? {
        if let h = header.flatMap(Double.init), h > 0 { return min(h, 86400) }
        guard let r = t.range(of: #"(retrydelay"?\s*:\s*"|(try again|retry|wait)( in| after)?\s+)(\d+(\.\d+)?\s*(ms|h|m|s)[a-z]*\s*)+"#, options: .regularExpression) else { return nil }
        var total = 0.0, rest = String(t[r])
        while let m = rest.range(of: #"\d+(\.\d+)?\s*(ms|h|m|s)"#, options: .regularExpression) {
            let s = rest[m], n = Double(s.prefix { $0.isNumber || $0 == "." }) ?? 0
            total += n * (s.hasSuffix("ms") ? 0.001 : s.hasSuffix("h") ? 3600 : s.hasSuffix("m") ? 60 : 1)
            rest = String(rest[m.upperBound...])
        }
        return total > 0 ? min(max(1, total.rounded(.up)), 86400) : nil
    }
}

/// Requests and replies for whichever service the user chose.
public enum AI {
    public typealias Turn = (user: Bool, text: String)

    private static func base(_ a: AIAccount, _ path: String) throws -> URLRequest {
        guard let u = URL(string: a.address + path), u.scheme == "https", u.host != nil else { throw AIFailure(.blocked, a.title) }
        var r = URLRequest(url: u, timeoutInterval: 120)
        if a.provider.native {
            r.setValue(a.key, forHTTPHeaderField: "x-api-key"); r.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        } else if !a.key.isEmpty { r.setValue("Bearer " + a.key, forHTTPHeaderField: "Authorization") }
        return r
    }
    public static func models(_ a: AIAccount) throws -> URLRequest { var r = try base(a, a.provider.native ? "/models?limit=1000" : "/models"); r.timeoutInterval = 20; return r }

    static func chat(_ a: AIAccount, system: String?, turns: [Turn], jpeg: Data? = nil, schema: [String: Any]? = nil, effort: String = "medium", most: Int = 16000) throws -> URLRequest {
        var r = try base(a, a.provider.native ? "/messages" : "/chat/completions")
        r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let b64 = jpeg?.base64EncodedString()
        var messages: [[String: Any]] = turns.enumerated().map { i, t in
            guard let b64, i == turns.count - 1 else { return ["role": t.user ? "user" : "assistant", "content": t.text] }
            let image: [String: Any] = a.provider.native ? ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": b64]] : ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + b64]]
            return ["role": "user", "content": [["type": "text", "text": t.text], image]]
        }
        var body: [String: Any] = ["model": a.model]
        if a.provider.native {
            body["max_tokens"] = most
            if let system { body["system"] = system }
            var out: [String: Any] = [:]
            if a.model.range(of: #"-5(-|$)|opus-4-[5-8]|sonnet-4-6"#, options: .regularExpression) != nil, !a.model.contains("haiku-4") { out["effort"] = effort }
            if let schema { out["format"] = ["type": "json_schema", "schema": schema] }
            if !out.isEmpty { body["output_config"] = out }
            if a.model.range(of: #"opus-5|fable-5|sonnet-5-[56]"#, options: .regularExpression) != nil { body["fallbacks"] = "default"; r.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta") }
        } else if let system { messages.insert(["role": "system", "content": system], at: 0) }
        body["messages"] = messages
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        return r
    }

    public static func test(_ a: AIAccount) throws -> URLRequest { try chat(a, system: nil, turns: [(true, "Reply with one word: ok")]) }

    /// A question with only the references that fit it, never the whole diary or all the recipes.
    public static func coach(_ a: AIAccount, facts: String, turns: [Turn]) throws -> URLRequest { try chat(a, system: Ask.chatRules + "\n\n" + facts, turns: turns, effort: "low", most: 4000) }
    /// A recipe the app does not have, or a change to one it just wrote.
    public static func recipe(_ a: AIAccount, _ q: String, _ env: AskEnv, from: CatalogRecipe? = nil) throws -> URLRequest {
        let ask = from.map { "عدّل هذي الوصفة حسب الطلب وأرجعها كاملة\n\(Ask.plain($0))\n\nالطلب: \(q)" } ?? q
        return try chat(a, system: Ask.prompt(env), turns: [(true, ask)], schema: a.provider.native ? Ask.schema(env) : nil)
    }

    /// A photo of a plate, or of a product's nutrition label.
    public static func photo(_ a: AIAccount, jpeg: Data, label: Bool, hint: String) throws -> URLRequest {
        let num = ["type": "number"], keys = ["name", "grams", "calories", "protein", "carbs", "fat"]
        let item: [String: Any] = ["type": "object", "additionalProperties": false, "properties": Dictionary(uniqueKeysWithValues: keys.map { ($0, $0 == "name" ? ["type": "string"] : num) }), "required": keys]
        let schema: [String: Any] = ["type": "object", "additionalProperties": false, "properties": ["items": ["type": "array", "items": item], "seen": ["type": "string"]], "required": ["items", "seen"]]
        let lang = Lang.isEnglish ? "الإنجليزية" : "العربية"
        let ask = (label
            ? "حدد الأطعمة: هذه صورة ملصق منتج غذائي. اقرأ جدول القيم الغذائية كما هو مكتوب وأرجع صنفًا واحدًا: اسم المنتج مع الشركة بـ\(lang)، ووزن الكمية المأكولة بالغرام حسب ملاحظة المستخدم وإلا حصة واحدة كما في الملصق، ثم السعرات والبروتين والكربوهيدرات والدهون لهذا الوزن. لا تخمّن قيمة غير واضحة. إذا كان الجدول غير مقروء أرجع قائمة فارغة"
            : "حدد الأطعمة الظاهرة في الصورة. لكل صنف اكتب اسمه بـ\(lang)، ووزنه التقريبي بالغرام كما يظهر، ثم السعرات والبروتين والكربوهيدرات والدهون لهذا الوزن كاملًا. إذا لم يوجد طعام أرجع قائمة فارغة")
            + ". وفي seen اكتب بـ\(lang) في كلمتين إلى خمس وش يظهر في الصورة"
            + (hint.isEmpty ? "" : "\nملاحظة من المستخدم: " + hint)
            + (a.provider.native ? "" : "\nReply with JSON only, no other text: {\"items\":[{\"name\":\"\",\"grams\":0,\"calories\":0,\"protein\":0,\"carbs\":0,\"fat\":0}],\"seen\":\"\"}")
        return try chat(a, system: nil, turns: [(true, ask)], jpeg: jpeg, schema: a.provider.native ? schema : nil)
    }

    // MARK: Replies

    private static func object(_ d: Data) -> [String: Any] {
        let j = try? JSONSerialization.jsonObject(with: d)
        return j as? [String: Any] ?? (j as? [[String: Any]])?.first ?? [:]
    }
    private static func check(_ a: AIAccount, _ d: Data, _ status: Int, _ after: String?, image: Bool) throws -> [String: Any] {
        let j = object(d), e = j["error"], o = e as? [String: Any]
        // Some services answer 200 and put the error inside.
        let real = status == 200 && e != nil && !(e is NSNull) ? (o?["code"] as? Int ?? 500) : status
        guard (200..<300).contains(real) else {
            let m = o?["message"] as? String ?? e as? String ?? j["message"] as? String ?? j["detail"] as? String
            throw AIFailure.read(real, String(decoding: d.prefix(6000), as: UTF8.self), message: m, after: after, name: a.title, image: image)
        }
        return j
    }
    public static func text(_ a: AIAccount, _ d: Data, status: Int, after: String? = nil, image: Bool = false) throws -> String {
        let j = try check(a, d, status, after, image: image)
        var out = "", stop: String?
        if a.provider.native {
            stop = j["stop_reason"] as? String
            out = (j["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
            if stop == "schema_enforcement_failed" { throw AIFailure(.cut, a.title) }
        } else {
            let c = (j["choices"] as? [[String: Any]])?.first, m = c?["message"] as? [String: Any]
            stop = c?["finish_reason"] as? String
            out = m?["content"] as? String ?? (m?["content"] as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }.joined()
            if out.isEmpty, m?["refusal"] is String { stop = "refusal" }
            out = out.replacingOccurrences(of: #"(?s)<think>.*?</think>"#, with: "", options: .regularExpression)
        }
        if stop == "refusal" || stop == "content_filter" { throw AIFailure(.refuse, a.title) }
        out = out.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !out.isEmpty else { throw AIFailure(.cut, a.title) }
        return out
    }
    /// How many tokens an answer took, when the service says so.
    public static func tokens(_ d: Data) -> Int? {
        guard let u = object(d)["usage"] as? [String: Any] else { return nil }
        if let t = u["total_tokens"] as? Int { return t }
        let t = ["input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens", "output_tokens"].compactMap { u[$0] as? Int }.reduce(0, +)
        return t > 0 ? t : nil
    }
    private static func json(_ t: String) -> [String: Any]? {
        guard let i = t.firstIndex(of: "{"), let k = t.lastIndex(of: "}"), i < k else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(t[i...k].utf8))) as? [String: Any]
    }
    /// The recipes in a reply, as proposals: nothing is saved here.
    public static func recipes(_ a: AIAccount, _ d: Data, status: Int, after: String? = nil, _ env: AskEnv) throws -> (text: String, made: [Recipe]) {
        guard let j = json(try text(a, d, status: status, after: after)) else { throw AIFailure(.cut, a.title) }
        let raw = j["recipes"] as? [[String: Any]] ?? (j["name"] == nil ? [] : [j]), made = raw.prefix(3).compactMap { Ask.read($0, env) }, reply = String((j["reply"] as? String ?? "").undotted.prefix(400))
        if made.isEmpty, reply.isEmpty || !raw.isEmpty { throw AIFailure(.cut, a.title) }
        return (reply, made)
    }
    /// The foods in a picture, and what the picture shows, for when there is no food in it.
    public static func foods(_ a: AIAccount, _ d: Data, status: Int, after: String? = nil) throws -> (foods: [Food], seen: String) {
        let j = json(try text(a, d, status: status, after: after, image: true))
        guard let items = j?["items"] as? [[String: Any]] else { throw AIFailure(.cut, a.title) }
        let seen = (j?["seen"] as? String ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        func n(_ v: Any?) -> Double { max(0, (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap(Double.init) ?? 0) }
        let foods: [Food] = items.compactMap { i in
            let g = n(i["grams"]), name = (i["name"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
            guard g > 0, !name.isEmpty else { return nil }
            return .per100g(id: "ai:" + newID(), name: name, nutrients: Nutrients(calories: n(i["calories"]), carbs: n(i["carbs"]), fat: n(i["fat"]), protein: n(i["protein"])) * (100 / g),
                            serving: "الكمية المقدرة", grams: g, source: .ai)
        }
        return (foods, String(seen.prefix(60)).undotted)
    }
    /// Chat models, newest first; tools for sound, search or drawing are left out.
    public static func models(_ a: AIAccount, _ d: Data, status: Int, after: String? = nil) throws -> [String] {
        let list: [[String: Any]]
        if status == 200, let bare = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]], bare.first?["error"] == nil { list = bare }
        else { let j = try check(a, d, status, after, image: false); list = j["data"] as? [[String: Any]] ?? j["models"] as? [[String: Any]] ?? [] }
        let ids = list.compactMap { m -> (String, Double)? in
            guard var id = m["id"] as? String ?? m["name"] as? String else { return nil }
            if id.hasPrefix("models/") { id = String(id.dropFirst(7)) }
            guard id.range(of: skip, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
            return (id, (m["created"] as? NSNumber)?.doubleValue ?? 0)
        }
        var seen = Set<String>()
        return ids.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.compare($1.0, options: .numeric) == .orderedDescending }.map(\.0).filter { seen.insert($0).inserted }
    }
    static let skip = #"embed|whisper|tts|audio|speech|transcri|realtime|moderation|dall-e|image|imagen|veo|sora|rerank|guard|-live|aqa|babbage|davinci|codex|flux|diffusion|lyria|robotics|computer-use|deep-research"#
    /// The one to start with: the newest that matches the service's usual choice, else the first.
    public static func suggested(_ a: AIAccount, _ list: [String]) -> String? {
        let p = a.provider.prefer
        return (p.isEmpty ? [] : list.filter { $0.range(of: p, options: .regularExpression) != nil }).max { $0.compare($1, options: .numeric) == .orderedAscending } ?? list.first
    }
}
