import Foundation

/// What happens to a question before it leaves the phone: is it about food at all, can the app answer it by itself,
/// and which of the app's own foods, recipes and notes should go with it. The web app has the same rules in ask.js.
public enum Ask {
    /// `Recipe.by` of a recipe that the coach wrote.
    public static let chat = "chat"
    public static let limit = 600, turns = 6

    public enum Topic: Sendable { case ok, hello, off, unsure }
    public enum Step {
        case say(String), off(sure: Bool), left, food([Food]), recipes([CatalogRecipe]), log([Portion]), water(Double), weight(Double), plan
        /// A recipe the app does not have, or a change to one it just wrote.
        case write(from: CatalogRecipe?)
        case ask
    }
    public struct Note: Identifiable, Sendable { public var id, text, source: String; var words: Words }
    public struct Found { public var foods: [Food] = [], recipes: [CatalogRecipe] = [], notes: [Note] = [] }
    public struct Check: Identifiable, Hashable, Sendable {
        public enum State: Sendable { case ok, warn, bad }
        public var state: State, text: String
        public var id: String { text }
    }

    struct Words: Sendable {
        var word: Set<String> = [], stem: [String] = [], phrase: [String] = [], stemPhrase: [String] = []
        init(_ line: String) {
            for t in line.split(separator: " ") {
                let k = TextNorm.fold(t.replacingOccurrences(of: "*", with: " ").replacingOccurrences(of: "_", with: " "))
                switch (k.contains(" "), t.hasSuffix("*")) {
                case (true, true): stemPhrase.append(k)
                case (true, false): phrase.append(k)
                case (false, true): stem.append(k)
                case (false, false): word.insert(k)
                }
            }
        }
        func fits(_ w: String) -> Bool { Ask.forms(w).contains { f in word.contains(f) || stem.contains { f.hasPrefix($0) } } }
        func count(_ t: String) -> Int {
            let s = " \(t) "
            return t.split(separator: " ").filter { fits(String($0)) }.count + phrase.filter { s.contains(" \($0) ") }.count + stemPhrase.filter { s.contains(" " + $0) }.count
        }
    }
    private static let lists: [String: Words] = Dictionary(uniqueKeysWithValues: rows(words).map { ($0[0], Words($0[1])) })
    public static let allNotes: [Note] = rows(notes).map { Note(id: $0[0], text: $0[2], source: $0[3], words: Words($0[1])) }
    private static func rows(_ t: String) -> [[String]] { t.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces).components(separatedBy: "|") } }
    private static func said(_ kind: String, _ t: String) -> Bool { lists[kind]!.count(t) > 0 }

    /// A word with and without the letters Arabic joins to its front.
    static func forms(_ w: String) -> [String] {
        [w] + ["وال", "بال", "لل", "ال", "و", "ب", "ف", "ل"].filter { w.hasPrefix($0) && w.count > $0.count + ($0 == "ال" ? 1 : 2) }.map { String(w.dropFirst($0.count)) }
    }
    static func match(_ s: String, _ p: String) -> Bool { s.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
    /// The groups of every match.
    static func groups(_ s: String, _ p: String) -> [[String?]] {
        guard let r = try? NSRegularExpression(pattern: p) else { return [] }
        return r.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { m in (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { String(s[$0]) } } }
    }
    private static let asking = #"[؟?]|^(وش|ايش|اش|شنو|كيف|ليش|ليه|هل|متي|كم|what|how|why|when|is|can|should)( |$)"#
    /// Neither a food nor a command.
    private static let small = Set(TextNorm.fold("كيف كيفيه how وش ايش شنو اسوي اطبخ نسوي طريقه طريقة في من على عن الى مع او و يا انا لي لك له هذا هذه هذي ذا ذي اللي اليوم الليله الحين بكره امس شي شيء حق كل فيه فيها فيني بس لو اذا عشان علشان بـ ب غير جدا مره كثير شوي وحده واحد واحده the a an of for in on with my me i is are do does to and or some please today tonight now it that this can you").split(separator: " ").map(String.init))
    private static let body = #"^(سعر|كالور|بروتين|كارب|دهون|دهن|الياف|سكر|صوديوم|calor|kcal|protein|carb|fat|fib|sugar|sodium)"#
    private static let loose = #"^(خفيف|سريع|صحي|لذيذ|سهل|حلو|اقتصادي|light|quick|healthy|easy|tasty|simple)"#
    private static func fits(_ w: String, _ kinds: String...) -> Bool { kinds.contains { lists[$0]!.fits(w) } }
    /// The words of a question that could name a food: neither commands nor small words.
    private static func content(_ t: String) -> [String] {
        t.split(separator: " ").map(String.init).filter { w in w.count > 1 && !small.contains(w) && !w.first!.isNumber && !fits(w, "make", "dish", "pick", "number") }
    }

    /// Words of the question that are in the name of a food, the longest names first.
    static func named(_ q: String, _ env: AskEnv) -> [String] {
        let w = TextNorm.fold(q).split(separator: " ").map(String.init)
        var out: [String] = [], used = Set<Int>()
        for n in stride(from: 4, to: 0, by: -1) where w.count >= n {
            for i in 0...(w.count - n) where used.isDisjoint(with: i..<(i + n)) {
                let part = Array(w[i..<(i + n)]), t = part.joined(separator: " ")
                if n == 1, t.count < 2 || forms(t).contains(where: { match($0, body) }) || small.contains(t) || fits(t, "make", "pick", "number", "change") { continue }
                if n > 1, small.contains(part[0]) || small.contains(part[n - 1]) { continue }
                let rest = Array(part.dropFirst()), bare = rest.map { $0.hasPrefix("ال") && $0.count > 4 ? String($0.dropFirst(2)) : $0 }
                let tries = forms(part[0]).flatMap { [([$0] + rest).joined(separator: " "), ([$0] + bare).joined(separator: " ")] }
                if let hit = tries.first(where: env.known) { out.append(hit); used.formUnion(i..<(i + n)) }
            }
        }
        return out
    }
    private static func bans(_ t: String) -> [String] {
        groups(t, #"(?:^| )(?:بدون|بلا|without|no) (\S+)(?: (?:و|and |او |or )(\S+))?"#).flatMap { $0.dropFirst().compactMap { $0 } }.flatMap(forms)
    }

    /// `.off` for another subject, `.unsure` when nothing in it speaks of food.
    public static func judge(_ q: String, _ env: AskEnv, going: Bool = false) -> Topic {
        let t = TextNorm.fold(q); if t.isEmpty { return .unsure }
        let off = lists["off"]!.count(t), n = t.split(separator: " ").count
        let app = allNotes.filter { $0.id.hasPrefix("app-") && $0.words.count(t) > 0 }.count, kinds = ["left", "plan", "drank", "ate"].filter { said($0, t) }.count
        let on = lists["on"]!.count(t) + app + kinds + named(q, env).count
        if off > 0, off >= on { return .off }
        if on > 0 { return .ok }
        if said("hello", t), n <= 5 { return .hello }
        return going && n <= 6 ? .ok : .unsure
    }

    /// The app's own foods, recipes and notes that fit the question.
    public static func find(_ q: String, _ env: AskEnv) -> Found {
        let t = TextNorm.fold(q), ban = bans(t)
        var foods: [Food] = []
        for n in named(q, env) where !ban.contains(n) && foods.count < 5 { if let f = env.food(n), !foods.contains(where: { $0.id == f.id }) { foods.append(f) } }
        let scored = allNotes.enumerated().map { ($0.element.words.count(t), $0.offset, $0.element) }.filter { $0.0 > 0 }.sorted { ($1.0, $0.1) < ($0.0, $1.1) }
        let top = scored.first?.0 ?? 0
        return Found(foods: foods, recipes: recipes(q, env), notes: scored.filter { $0.0 >= max(1, top - 1) }.prefix(3).map(\.2))
    }

    private static let tagWords: [(String, RecipeTag)] = [("فطور|افطر|breakfast", .breakfast), ("عشا|غدا|اتعش|اتغد|dinner|lunch", .main), ("سناك|تصبير|snack", .snack), ("حلا|حلو|حلي|sweet|dessert", .sweet), ("شورب|soup", .soup), ("سلط|salad", .salad),
        ("عصير|مشروب|juice|drink", .drink), ("سريع|quick|fast", .quick), ("بروتين|protein", .highProtein), ("نباتي|vegetarian|vegan|(بدون|بلا) (ال)?لحوم", .vegetarian)]
    public static func recipes(_ q: String, _ env: AskEnv, most: Int = 5) -> [CatalogRecipe] {
        let t = TextNorm.fold(q), ban = bans(t), banned = Set(ban.flatMap { PlanRules.groups(of: $0) })
        var seen = Set<String>()
        let names = named(q, env).filter { !ban.contains($0) }.flatMap { $0.split(separator: " ").map(String.init) }
        let words = (names + content(t).filter { !ban.contains($0) }).filter { seen.insert($0).inserted }.map(forms)
        let kcal = groups(t, #"(\d{2,4}) ?(?:سعر|كالور|cal|kcal)"#).first?[1].flatMap(Double.init) ?? 0
        let tags = tagWords.filter { match(t, $0.0) }.map(\.1), near = min(max(env.left.calories, 250), 700)
        var out: [(Double, Int, CatalogRecipe)] = []
        for (n, c) in env.catalog.enumerated() {
            if kcal > 0, c.per.calories > kcal * 1.05 { continue }
            if !ban.isEmpty, c.recipe.ingredients.contains(where: { p in
                let w = TextNorm.fold(p.food.name).split(separator: " ").map(String.init)
                return ban.contains { w.contains($0) } || !banned.isDisjoint(with: PlanRules.groups(of: p.food.name))
            }) { continue }
            let i = env.index(c)
            var s = words.reduce(0.0) { $0 + (i.name.isDisjoint(with: $1) ? i.place.isDisjoint(with: $1) ? i.parts.isDisjoint(with: $1) ? 0 : 2 : 4 : 5) } + Double(tags.filter { c.tags.contains($0) }.count * 2)
            if s == 0, kcal == 0, ban.isEmpty { continue }
            s += 1 - min(1, abs(c.per.calories - near) / 700)
            if kcal > 0 { s += c.per.calories / kcal }
            if env.near.contains(c.kitchen) { s += 0.6 }
            out.append((s, n, c))
        }
        let best = out.sorted { ($1.0, $0.1) < ($0.0, $1.1) }.prefix(most).map(\.2)
        return best.isEmpty && said("meal", t) && said("pick", t) ? Planner.suggestions(env.catalog, remaining: env.left, limit: most) : best
    }
    /// Recipes whose name holds every food word of the request.
    static func same(_ q: String, _ env: AskEnv) -> [CatalogRecipe] {
        let words = content(TextNorm.fold(q)).filter { w in !forms(w).contains { match($0, loose) } && !fits(w, "meal") }.map(forms)
        guard !words.isEmpty else { return [] }
        return Array(env.catalog.lazy.filter { c in
            let i = env.index(c)
            return words.allSatisfy { !i.name.isDisjoint(with: $0) || !i.place.isDisjoint(with: $0) } && words.contains { !i.name.isDisjoint(with: $0) }
        }.prefix(6))
    }

    /// What the question needs.
    public static func plan(_ q: String, _ env: AskEnv, before: [CatalogRecipe] = [], going: Bool = false) -> Step {
        let t = TextNorm.fold(q), n = t.split(separator: " ").count, asks = match(q.trimmingCharacters(in: .whitespacesAndNewlines), asking) || match(t, asking)
        let kind = judge(q, env, going: going)
        if let last = before.first, n <= 14, said("change", t), kind != .off, !asks { return .write(from: last) }
        switch kind {
        case .hello: return .say(match(t, "شكر|مشكور|تسلم|عافي|thank") ? L("حياك الله، أنا موجود متى ما احتجتني") : L("يا هلا! اسألني عن أكلك أو قل لي وش تبي تطبخ"))
        case .off, .unsure: return .off(sure: kind == .off)
        case .ok: break
        }
        if let kg = groups(t, #"^(?:سجل |log )?(?:وزني|my weight(?: is)?|i weigh|weight) ?(?:اليوم|الحين|صار|now|today(?: is)?)? ?(\d{2,3}(?: \d)?)(?: ?(?:كيلو|كجم|كغ|kg|kilos?))?$"#).first?[1].flatMap({ Double($0.replacingOccurrences(of: " ", with: ".")) }), (25...350).contains(kg) { return .weight(kg) }
        let parser = PhraseParser(isFood: env.known)
        if !asks, said("drank", t), match(t, "(^| )(ال)?(ماء|مويه|مويا|water)( |$)") {
            let it = parser.parse(q).first { match($0.query, "ماء|مويه|موية|مويا|water") }, qty = it?.quantity ?? 1
            let ml = (qty * (it?.unit == .ml ? 1 : it?.unit == .liter ? 1000 : it?.unit == .can ? 330 : qty >= 50 ? 1 : 250)).rounded()
            if (50...5000).contains(ml) { return .water(ml) }
        }
        if !asks, said("ate", t), !said("dish", t) {
            let items = parser.parse(q.replacingOccurrences(of: "سجّ?لي? (لي )?|(^| )log ", with: " ", options: .regularExpression))
            let got = items.compactMap { named($0.query, env).isEmpty ? nil : $0.resolve(in: env.db, extra: env.mine) }
            if !got.isEmpty, got.count == items.count { return .log(got) }
        }
        if said("plan", t) { return .plan }
        let dish = said("dish", t), strict = match(t, #"\d"#) || match(t, "(^| )(بدون|بلا|without) ") || match(t, "جديد|ابتكر|اخترع|new|invent")
        if dish || (said("make", t) && !said("pick", t) && !asks && !said("meal", t) && !named(q, env).isEmpty) {
            let have = strict ? [] : same(q, env)
            return have.isEmpty ? .write(from: nil) : .recipes(have)
        }
        if said("left", t), said("number", t) || n <= 4, named(q, env).isEmpty { return .left }
        if said("number", t), t.split(separator: " ").contains(where: { forms(String($0)).contains { match($0, body) } }) {
            let f = named(q, env).compactMap(env.food); if !f.isEmpty { return .food(Array(f.prefix(3))) }
        }
        return .ask
    }

    /// The text that goes with a question: the user's day, then the references with a mark for each.
    public static func facts(_ q: String, _ env: AskEnv) throws -> (found: Found, text: String) {
        let r = find(q, env), n = Fmt.int
        var lines = r.recipes.enumerated().map { i, c in
            "R\(i + 1) وصفة \(c.recipe.name)، \(c.kitchen)، \(c.minutes) دقيقة، للحصة \(n(c.per.calories)) سعرة وبروتين \(n(c.per.protein)) وكارب \(n(c.per.carbs)) ودهون \(n(c.per.fat)) غ، فيها: \(c.recipe.ingredients.prefix(7).map(\.food.name).joined(separator: "، "))"
        }
        lines += r.foods.enumerated().map { i, f in let a = f.nutrients(serving: 0, quantity: 1); return "F\(i + 1) \(f.name)، \(f.servings.first?.label ?? "100 غ"): \(n(a.calories)) سعرة وبروتين \(n(a.protein)) وكارب \(n(a.carbs)) ودهون \(n(a.fat)) غ" }
        lines += r.notes.enumerated().map { i, x in "N\(i + 1) \(x.text) (\(x.source))" }
        let out = env.outNames.isEmpty ? "" : "\nما لا يأكله: " + env.outNames.joined(separator: "، ")
        return (r, "بيانات المستخدم\n\(try Coach.context(env.journal))\(out)\n\nالمراجع\n\(lines.isEmpty ? "لا يوجد مرجع مطابق" : lines.joined(separator: "\n"))")
    }
    /// Takes the marks out of an answer and says which references it used.
    public static func cite(_ text: String, _ found: Found) -> (text: String, found: Found) {
        let marks = groups(text, #"\[([^\]]{1,24})\]"#).flatMap { groups($0[1] ?? "", #"([RFN])(\d)"#) }
        func at<T>(_ k: String, _ all: [T]) -> [T] {
            var seen = Set<Int>()
            return marks.filter { $0[1] == k }.compactMap { $0[2].flatMap(Int.init) }.filter { (1...max(1, all.count)).contains($0) && !all.isEmpty && seen.insert($0).inserted }.map { all[$0 - 1] }
        }
        let clean = text.replacingOccurrences(of: #" ?[\[(](?:[RFN]\d+(?:[،,; ]+|$)?)+[\])]"#, with: "", options: .regularExpression).replacingOccurrences(of: #" +([.,،])"#, with: "$1", options: .regularExpression)
        return (clean.trimmingCharacters(in: .whitespacesAndNewlines).undotted, Found(foods: at("F", found.foods), recipes: at("R", found.recipes), notes: at("N", found.notes)))
    }

    // MARK: A recipe written by the AI

    static func prompt(_ env: AskEnv) -> String {
        recipeRules.replacingOccurrences(of: "%LANG%", with: Lang.isEnglish ? "الإنجليزية" : "العربية").replacingOccurrences(of: "%KITCHENS%", with: env.kitchens.joined(separator: "، ")).replacingOccurrences(of: "%TAGS%", with: RecipeTag.allCases.map(\.rawValue).joined(separator: "، "))
            + (env.outNames.isEmpty ? "" : "\nما لا يأكله المستخدم: " + env.outNames.joined(separator: "، ")) + "\nالمتبقي له اليوم: \(Fmt.int(max(0, env.left.calories))) سعرة و\(Fmt.int(env.left.protein)) غ بروتين"
    }
    static func schema(_ env: AskEnv) -> [String: Any] {
        let s: [String: Any] = ["type": "string"], n: [String: Any] = ["type": "number"]
        func o(_ p: [String: Any]) -> [String: Any] { ["type": "object", "additionalProperties": false, "properties": p, "required": p.keys.sorted()] }
        func a(_ i: [String: Any]) -> [String: Any] { ["type": "array", "items": i] }
        return o(["reply": s, "recipes": a(o(["name": s, "about": s, "kitchen": ["type": "string", "enum": env.kitchens], "tags": a(["type": "string", "enum": RecipeTag.allCases.map(\.rawValue)]), "minutes": n, "servings": n,
            "ingredients": a(o(["name": s, "grams": n, "calories": n, "protein": n, "carbs": n, "fat": n])), "steps": a(o(["text": s, "minutes": n]))]))])
    }
    /// The recipe as it goes back with a request to change it.
    static func plain(_ c: CatalogRecipe) -> String {
        func r(_ v: Double) -> Double { (v * 10).rounded() / 10 }
        let d: [String: Any] = ["name": c.recipe.name, "about": c.about, "kitchen": c.kitchen, "tags": c.tags.map(\.rawValue), "minutes": c.minutes, "servings": c.recipe.servings,
            "ingredients": c.recipe.ingredients.map { p -> [String: Any] in let a = p.nutrients; return ["name": p.food.name, "grams": p.grams.rounded(), "calories": r(a.calories), "protein": r(a.protein), "carbs": r(a.carbs), "fat": r(a.fat)] },
            "steps": c.recipe.steps.map { ["text": $0, "minutes": Cooking.minutes($0) ?? 0] as [String: Any] }]
        return (try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys])).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
    /// The app's own food for an ingredient, when the name starts alike and the calories agree.
    static func own(_ name: String, _ kcal: Double, _ env: AskEnv) -> Food? {
        let w = TextNorm.fold(name).split(separator: " ").map(String.init); guard !w.isEmpty else { return nil }
        func near(_ f: Food) -> Double { abs(f.nutrients.calories - kcal) }
        func ok(_ f: Food) -> Bool { f.gramServingIndex != nil && f.source != .off && near(f) <= max(20, kcal * 0.25) }
        if let f = env.db.named(name), ok(f) { return f }
        let key = forms(w[0])
        return env.db.search(name, limit: 8).filter { f in
            guard ok(f) else { return false }
            if let a = TextNorm.fold(f.name).split(separator: " ").first, key.contains(String(a)) { return true }
            let en = TextNorm.fold(f.nameEn ?? "").split(separator: " ")
            return !en.isEmpty && w.allSatisfy { x in en.contains { $0.hasPrefix(x.hasSuffix("s") ? String(x.dropLast()) : x) } }
        }.min { near($0) < near($1) }
    }
    /// Turns the reply into the app's own shape. Nil when it is not a usable recipe.
    static func read(_ raw: [String: Any], _ env: AskEnv) -> Recipe? {
        func num(_ v: Any?) -> Double { let x = (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap(Fmt.parse) ?? 0; return x.isFinite && x > 0 ? x : 0 }
        func str(_ v: Any?, _ n: Int) -> String {
            let s = (v as? String ?? "").filter { $0 != "{" && $0 != "}" }.map { c -> String in c.wholeNumberValue.map { !c.isASCII && c.isNumber && $0 < 10 ? String($0) : String(c) } ?? String(c) }.joined()
            return String(s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces).prefix(n)).undotted
        }
        let ingredients = (raw["ingredients"] as? [[String: Any]] ?? []).prefix(30).compactMap { i -> Portion? in
            let name = str(i["name"], 60), g = min(num(i["grams"]), 20000); guard !name.isEmpty, g > 0 else { return nil }
            let one = Nutrients(calories: num(i["calories"]), carbs: num(i["carbs"]), fat: num(i["fat"]), protein: num(i["protein"])) * (100 / g)
            let f = own(name, one.calories, env) ?? .per100g(id: "ai:" + newID(), name: name, nutrients: one, serving: "الكمية المقدرة", grams: g, source: .ai)
            return Portion(food: f, servingIndex: f.gramServingIndex ?? 0, quantity: (g * 10).rounded() / 10)
        }
        let steps = (raw["steps"] as? [Any] ?? []).prefix(20).compactMap { s -> String? in
            let d = s as? [String: Any], t = str(d?["text"] ?? s, 400).replacingOccurrences(of: #"^\d+[.):\-] *"#, with: "", options: .regularExpression), m = Int(min(num(d?["minutes"]), 9999).rounded())
            if t.isEmpty { return nil }
            guard m > 0, m <= 1440, Cooking.minutes(t) == nil else { return t }
            return match(t, #"[\u0600-\u06ff]"#) ? "\(t)، \(m) دقيقة" : "\(t), \(m) minutes"
        }
        let name = str(raw["name"], 70); guard !name.isEmpty, ingredients.count > 1, steps.count > 1 else { return nil }
        let whole = Int(min(1440, num(raw["minutes"]).rounded())), tags = raw["tags"] as? [String] ?? [], kitchen = raw["kitchen"] as? String ?? ""
        var r = Recipe(name: name, servings: min(30, max(1, num(raw["servings"]).rounded())), ingredients: ingredients, steps: steps)
        r.about = str(raw["about"], 120); r.kitchen = env.kitchens.contains(kitchen) ? kitchen : ""; r.tags = RecipeTag.allCases.map(\.rawValue).filter(tags.contains)
        r.minutes = whole > 0 ? whole : steps.compactMap(Cooking.minutes).reduce(0, +); r.by = chat
        return r
    }
    /// What the user should look at before adding it. A `.bad` line stops it.
    public static func check(_ r: Recipe, _ env: AskEnv) -> [Check] {
        let guess = r.ingredients.filter { $0.food.source == .ai }, all = r.ingredients.count, known = all - guess.count, per = r.perServing
        let odd = guess.filter { p in let n = p.food.nutrients, k = n.calories; return k > 905 || (k > 40 && abs(n.protein * 4 + n.carbs * 4 + n.fat * 9 - k) > k * 0.35) }.map(\.food.name)
        var out: [Check] = []
        func say(_ s: Check.State, _ t: String) { out.append(Check(state: s, text: t)) }
        func no(_ t: String) -> Bool {
            t.split(separator: " ").contains { forms(String($0)).contains { match($0, "^(خنزير|نبيذ|بيره|ويسكي|فودكا|pork|lard|bacon|wine|beer|whisky|whiskey|vodka|rum|brandy|prosciutto)$") } } && !match(t, "حلال|بقري|شعير|beef|turkey|halal")
        }
        if ([r.name] + r.ingredients.map(\.food.name)).contains(where: { no(TextNorm.fold($0)) }) { say(.bad, L("فيها مكوّن غير حلال")) }
        let left = PlanRules.banned(env.out, in: Set(r.ingredients.map(\.food.name))).sorted()
        if !left.isEmpty { say(.bad, L("فيها \(left.map(tr).joined(separator: L("، "))) وأنت شايله من أكلك")) }
        if env.catalog.contains(where: { TextNorm.fold($0.recipe.name) == TextNorm.fold(r.name) && $0.id != r.id }) { say(.warn, L("عندك وصفة بنفس الاسم")) }
        if per.calories < 30 || per.calories > 1500 { say(.warn, L("سعرات الحصة \(Fmt.big(per.calories))، راجع الأوزان وعدد الأشخاص")) }
        if !odd.isEmpty { say(.warn, L("قيم \(odd.prefix(3).joined(separator: L("، "))) ما تتطابق مع بعضها، افتحها وراجعها")) }
        if !r.steps.contains(where: { Cooking.minutes($0) != nil }) { say(.warn, L("الخطوات ما فيها أوقات")) }
        say(known * 2 >= all ? .ok : .warn, known == all ? L("كل المكونات بقيم من قاعدة لقمة") : L("\(known) من \(all) مكونات بقيم من قاعدة لقمة، والباقي تقدير"))
        if out.allSatisfy({ $0.state == .ok }) { say(.ok, L("المقادير والسعرات متناسقة")) }
        return out
    }
}

extension Portion {
    public var grams: Double { quantity * (food.servings.indices.contains(servingIndex) ? food.servings[servingIndex].multiplier : 1) * 100 }
}
extension CatalogRecipe {
    /// A recipe the user keeps, in the shape of the built-in ones.
    public init(own r: Recipe) {
        self.init(recipe: r, tags: (r.tags ?? []).compactMap(RecipeTag.init(rawValue:)), minutes: r.minutes ?? 0, kitchen: r.kitchen ?? "", about: r.about ?? "")
        mine = true
    }
    public var fromChat: Bool { recipe.by == Ask.chat }
}

/// The words of each recipe and the names of all foods, worked out once.
public final class AskIndex {
    struct Entry { var name: Set<String>, place: Set<String>, parts: Set<String> }
    var recipes: [String: Entry] = [:]
    let names: Set<String>
    public init(_ db: FoodDatabase) { names = Set(((try? db.names()) ?? []).map(TextNorm.fold)).subtracting([""]) }
}
/// Everything a question may be answered from.
public struct AskEnv {
    public var db: FoodDatabase, catalog: [CatalogRecipe], journal: Journal, left: Nutrients
    /// Ids and names of what the user does not eat.
    public var out: [String], outNames: [String]
    var mine: [Food], near: Set<String>, kitchens: [String], own: [String: Food], cache: AskIndex
    public init(db: FoodDatabase, catalog: [CatalogRecipe], journal: Journal, left: Nutrients, out: [String] = [], mine: [Food] = [], kitchens: [String] = [], index: AskIndex) {
        self.db = db; self.catalog = catalog; self.journal = journal; self.left = left; self.out = out; self.mine = mine; cache = index
        outNames = out.map { x in PlanRules.foodGroups.first { $0.id == x }?.name ?? x }
        near = Set(kitchens.isEmpty ? PlanRules.kitchenGroups[0].kitchens : kitchens); self.kitchens = db.kitchens().map(\.name)
        own = Dictionary(mine.map { (TextNorm.fold($0.name), $0) }, uniquingKeysWith: { a, _ in a })
    }
    func known(_ t: String) -> Bool { own[t] != nil || cache.names.contains(t) || Staples.names[t] != nil || (t.count > 2 && DishArt.isDish(t)) }
    func food(_ t: String) -> Food? { own[t] ?? db.search(t, limit: 1).first }
    func index(_ c: CatalogRecipe) -> AskIndex.Entry {
        if let e = cache.recipes[c.id] { return e }
        func set(_ s: String) -> Set<String> { Set(TextNorm.fold(s).split(separator: " ").flatMap { Ask.forms(String($0)) }) }
        func en(_ s: String) -> String { Lang.table[s] ?? "" }
        let e = AskIndex.Entry(name: set(c.recipe.name + " " + (c.mine ? "" : en(c.recipe.name))), place: set(c.kitchen + " " + en(c.kitchen)), parts: set(c.recipe.ingredients.map { $0.food.name + " " + ($0.food.nameEn ?? "") }.joined(separator: " ")))
        cache.recipes[c.id] = e; return e
    }
}
