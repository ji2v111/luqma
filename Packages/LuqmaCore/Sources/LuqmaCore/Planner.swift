import Foundation

public enum RecipeTag: String, CaseIterable, Sendable, Identifiable {
    case breakfast = "فطور", main = "وجبة رئيسية", snack = "سناك", highProtein = "بروتين عالي", vegetarian = "نباتي", quick = "سريعة"
    case soup = "شوربات", salad = "سلطات", sweet = "حلويات", drink = "مشروبات"
    public var id: String { rawValue }
}

public struct CatalogRecipe: Identifiable, Sendable {
    public var recipe: Recipe
    public var tags: [RecipeTag]
    public var minutes: Int
    public var kitchen: String
    public var about: String
    /// Worked out once: the planner reads it thousands of times.
    public let per: Nutrients
    public init(recipe: Recipe, tags: [RecipeTag], minutes: Int, kitchen: String = "", about: String = "") {
        let places = kitchen.components(separatedBy: ",")
        self.recipe = recipe; self.tags = tags; self.minutes = minutes; self.kitchen = places[0]; self.about = about; others = Array(places.dropFirst()); per = recipe.perServing
    }
    public var id: String { recipe.id }
    /// A dish that several kitchens share names them all; the first is its own.
    public var kitchens: [String] { (kitchen.isEmpty ? [] : [kitchen]) + others }
    public var others: [String] = []
    /// Kept by the user, not built in.
    public var mine = false
    public func has(_ t: RecipeTag...) -> Bool { t.contains { tags.contains($0) } }
}

public enum Catalog {
    /// Cuts at one plain character. Going by bytes is many times faster than by letters, and the book is read at every start.
    static func cut(_ s: Substring, _ at: Character) -> [Substring] {
        s.utf8.split(separator: at.asciiValue!, omittingEmptySubsequences: false).map(Substring.init)
    }
    /// Puts the English of the recipe book in the table; its columns after the eighth are the name, the line about it and the steps.
    public static func learnEnglish(_ book: String) {
        var table = Lang.table
        for line in cut(book[...], "\n") {
            let p = cut(line, "|"); guard p.count == 11 else { continue }
            table[String(p[0])] = String(p[8]); table[String(p[6])] = String(p[9])
            for (a, b) in zip(cut(p[7], ";"), cut(p[10], ";")) { table[String(a)] = String(b) }
        }
        Lang.table = table
    }
    /// `book` holds more recipes in the same shape as `source`, from App/Resources/recipes.txt.
    public static func load(_ db: FoodDatabase, book: String = "") -> [CatalogRecipe] {
        // Thousands of recipes share some hundreds of foods, so each food is read once.
        struct Known { var name: String, food: Food, grams: Int }
        var known: [Substring: Known] = [:]
        func food(_ n: Substring) -> Known? {
            if let k = known[n] { return k }
            let name = String(n); guard let f = db.named(name), let g = f.gramServingIndex else { return nil }
            known[n] = Known(name: name, food: f, grams: g); return known[n]
        }
        return (cut(source[...], "\n") + cut(book[...], "\n")).compactMap { line in
            let p = cut(line, "|")
            guard p.count >= 8, let min = Int(p[3]), let servings = Double(p[4]) else { return nil }
            var ing: [Portion] = []
            for s in cut(p[5], ";") {
                let kv = cut(s, "=")
                guard kv.count == 2, let g = Double(kv[1]), let k = food(kv[0]) else { return nil }
                ing.append(Portion(id: k.name, food: k.food, servingIndex: k.grams, quantity: g))
            }
            let name = String(p[0]).trimmingCharacters(in: .whitespaces)
            return CatalogRecipe(recipe: Recipe(id: "cat:" + name, name: name, servings: servings, ingredients: ing, steps: cut(p[7], ";").map(String.init)),
                                 tags: cut(p[1], ",").compactMap { RecipeTag(rawValue: String($0)) }, minutes: min, kitchen: String(p[2]), about: String(p[6]))
        }
    }
}

public enum Planner {
    /// The recipes that the choices leave.
    public static func allowed(_ catalog: [CatalogRecipe], _ o: PlanOptions) -> [CatalogRecipe] {
        let banned = PlanRules.banned(o.out, in: Set(catalog.flatMap { $0.recipe.ingredients.map(\.food.name) })), places = Set(o.kitchens)
        return catalog.filter { c in
            (o.minutes == 0 || c.minutes <= o.minutes) && (places.isEmpty || c.kitchens.contains { places.contains($0) })
                && !c.tags.contains { o.skip.contains($0.rawValue) } && !c.recipe.ingredients.contains { banned.contains($0.food.name) }
        }
    }
    public static func kind(of meal: Int) -> RecipeTag { meal == 0 ? .breakfast : meal >= 3 ? .snack : .main }
    /// What can stand next to the dish of a meal.
    public static func isSide(_ c: CatalogRecipe, for meal: Int) -> Bool {
        meal == 0 ? c.has(.snack, .drink) && !c.has(.breakfast, .main) : meal >= 3 ? c.has(.drink) && !c.has(.main) : c.has(.soup, .salad, .snack, .sweet) && !c.has(.main, .breakfast)
    }

    /// Fills every meal of the day on its own share of calories and protein, and hands what one meal missed to the next.
    /// A share too big for one plate gets something beside it before the plate grows.
    public static func plan(days: [String], goal: (String) -> Nutrients, catalog: [CatalogRecipe], options o: PlanOptions, seed: UInt64) -> [PlannedMeal] {
        var rng = SplitMix(state: seed)
        let ok = allowed(catalog, o), slots = o.slots
        var used: [String: Int] = [:], out: [PlannedMeal] = [], before: [PlannedMeal] = []
        guard !slots.isEmpty, slots.allSatisfy({ s in ok.contains { $0.tags.contains(kind(of: s.meal)) } }) else { return [] }
        for (n, day) in days.enumerated() {
            let g = goal(day), again = o.cookTwice && n % 2 == 1
            var today: [PlannedMeal] = [], kcal = 0.0, protein = 0.0
            for s in slots {
                let wantK = g.calories * s.share + kcal, wantP = g.protein * s.share + protein
                var got: [(CatalogRecipe, Double)] = []
                if again, s.meal == 1 || s.meal == 2 { got = before.filter { $0.meal == s.meal }.compactMap { p in ok.first { $0.id == p.recipe.id }.map { ($0, p.servings) } } }
                if got.isEmpty { got = fill(s.meal, wantK, wantP, ok, o, used, Set(today.map(\.recipe.id)), &rng) }
                for (c, q) in got { used[c.id, default: 0] += 1; today.append(PlannedMeal(date: day, meal: s.meal, recipe: c.recipe, servings: q)) }
                let sum = got.map { $0.0.per * $0.1 }.total()
                kcal = min(max(wantK - sum.calories, -200), 200); protein = min(max(wantP - sum.protein, -10), 25)
            }
            out += today; before = today
        }
        return out
    }

    /// Dishes for one meal, near the wanted calories and protein. The first is the main one.
    static func fill(_ meal: Int, _ kcal: Double, _ protein: Double, _ ok: [CatalogRecipe], _ o: PlanOptions, _ used: [String: Int], _ today: Set<String>, _ rng: inout SplitMix) -> [(CatalogRecipe, Double)] {
        let mains = ok.filter { $0.tags.contains(kind(of: meal)) }, sides = ok.filter { isSide($0, for: meal) }
        guard !mains.isEmpty else { return [] }
        let most = sides.isEmpty ? 0 : meal >= 3 ? (kcal > 300 ? 1 : 0) : kcal > 1000 ? 3 : kcal > 650 ? 2 : kcal > 380 ? 1 : 0
        let sizes = [0.5, 0.75, 1, 1.25, 1.5]
        var best: (Double, [(CatalogRecipe, Double)])?
        for _ in 0..<500 {
            var pick = [(mains.randomElement(using: &rng)!, sizes.randomElement(using: &rng)!)]
            for _ in 0..<(most == 0 ? 0 : Int.random(in: 0...most, using: &rng)) {
                let c = sides.randomElement(using: &rng)!
                if !pick.contains(where: { $0.0.id == c.id }), !(c.has(.sweet) && pick.contains { $0.0.has(.sweet) }) { pick.append((c, [0.5, 1, 1, 1.5].randomElement(using: &rng)!)) }
            }
            let n = pick.map { $0.0.per * $0.1 }.total(), place = PlanRules.region[pick[0].0.kitchen]
            var score = abs(n.calories - kcal) / max(kcal, 1) * 3 + max(0, protein - n.protein) / max(protein, 1) * (o.moreProtein ? 2.5 : 1)
            for (i, (c, q)) in pick.enumerated() {
                score += Double(used[c.id] ?? 0) * (i == 0 ? 0.3 : 0.12) + (today.contains(c.id) ? 1 : 0) + abs(q - 1) * 0.08
                if i > 0 { score += 0.03 + (c.has(.sweet) ? 0.12 : 0) + (PlanRules.region[c.kitchen] == place || c.kitchen == "صحي ونباتي" ? 0 : 0.1) }
            }
            if best == nil || score < best!.0 { best = (score, pick) }
        }
        var pick = best!.1
        // Still short with everything on the table: a bigger plate, but never more than two and a half.
        let have = pick.map { $0.0.per.calories * $0.1 }.reduce(0, +), first = pick[0].0.per.calories
        if have < kcal * 0.88, first > 0 { pick[0].1 = min(2.5, ((pick[0].1 + (kcal - have) / first) * 4).rounded() / 4) }
        return pick
    }

    /// Other recipes for a place in the plan, the closest in calories and protein first.
    public static func options(for meal: Int, calories: Double, protein: Double, catalog: [CatalogRecipe], options o: PlanOptions, side: Bool = false) -> [CatalogRecipe] {
        func far(_ c: CatalogRecipe) -> Double {
            let n = c.per, q = servings(c, calories)
            return abs(n.calories * q - calories) / max(calories, 1) + max(0, protein - n.protein * q) / max(protein, 20) + abs(q - 1) * 0.3
        }
        return allowed(catalog, o).filter { side ? isSide($0, for: meal) : $0.tags.contains(kind(of: meal)) }.map { ($0, far($0)) }.sorted { $0.1 < $1.1 }.map(\.0)
    }
    /// How much of a recipe gives these calories, in quarters.
    public static func servings(_ c: CatalogRecipe, _ calories: Double) -> Double {
        let k = c.per.calories
        return k > 0 ? min(2.5, max(0.5, (calories / k * 4).rounded() / 4)) : 1
    }

    /// Ingredients of the given meals added up in grams.
    public static func groceries(_ meals: [PlannedMeal]) -> [(name: String, grams: Double)] {
        var t: [String: Double] = [:]
        for m in meals {
            for p in m.recipe.ingredients {
                let mult = p.food.servings.indices.contains(p.servingIndex) ? p.food.servings[p.servingIndex].multiplier : 1
                t[p.food.name, default: 0] += p.quantity * mult * 100 * m.servings / max(m.recipe.servings, 0.01)
            }
        }
        // Cooked weights go back to what they weigh in the shop.
        return t.sorted { $0.key < $1.key }.map { ($0.key, Cooking.raw($0.key, $0.value) ?? $0.value) }
    }

    /// Recipes that fit what is left of the day, best protein match first.
    public static func suggestions(_ catalog: [CatalogRecipe], remaining: Nutrients, limit: Int = 4) -> [CatalogRecipe] {
        guard remaining.calories > 80 else { return [] }
        return catalog.filter { $0.per.calories <= remaining.calories * 1.05 }
            .sorted { score($0, remaining) < score($1, remaining) }.prefix(limit).map { $0 }
    }
    private static func score(_ c: CatalogRecipe, _ r: Nutrients) -> Double {
        let n = c.per
        let aim = min(r.calories, 650)
        return abs(aim - n.calories) / aim + max(0, min(r.protein, 45) - n.protein) / 45
    }
}

struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
