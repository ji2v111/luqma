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
    public init(recipe: Recipe, tags: [RecipeTag], minutes: Int, kitchen: String = "", about: String = "") {
        self.recipe = recipe; self.tags = tags; self.minutes = minutes; self.kitchen = kitchen; self.about = about
    }
    public var id: String { recipe.id }
}

public enum Catalog {
    public static func load(_ db: FoodDatabase) -> [CatalogRecipe] {
        var known: [String: Food] = [:]
        func food(_ n: String) -> Food? { if known[n] == nil { known[n] = db.named(n) }; return known[n] }
        return source.split(separator: "\n").compactMap { line in
            let p = line.trimmingCharacters(in: .whitespaces).components(separatedBy: "|")
            guard p.count == 8, let min = Int(p[3]), let servings = Double(p[4]) else { return nil }
            let ing = p[5].components(separatedBy: ";").compactMap { s -> Portion? in
                let kv = s.components(separatedBy: "=")
                guard kv.count == 2, let g = Double(kv[1]), let f = food(kv[0]), let i = f.gramServingIndex else { return nil }
                return Portion(id: kv[0], food: f, servingIndex: i, quantity: g)
            }
            guard ing.count == p[5].components(separatedBy: ";").count else { return nil }
            return CatalogRecipe(recipe: Recipe(id: "cat:" + p[0], name: p[0], servings: servings, ingredients: ing, steps: p[7].components(separatedBy: ";")),
                                 tags: p[1].components(separatedBy: ",").compactMap(RecipeTag.init(rawValue:)), minutes: min, kitchen: p[2], about: p[6])
        }
    }
}

public struct PlanOptions: Sendable {
    public var vegetarian = false, quickOnly = false
    public init() {}
}

public enum Planner {
    /// Breakfast, lunch, dinner and a snack per day. Tries combinations and keeps the one closest to
    /// the calorie and protein goals, with a penalty for recipes already used that week.
    public static func plan(days: [String], goal: (String) -> Nutrients, catalog: [CatalogRecipe], options: PlanOptions, seed: UInt64) -> [PlannedMeal] {
        var rng = SplitMix(state: seed)
        let ok = catalog.filter { (!options.vegetarian || $0.tags.contains(.vegetarian)) && (!options.quickOnly || $0.tags.contains(.quick)) }
        let b = ok.filter { $0.tags.contains(.breakfast) }, m = ok.filter { $0.tags.contains(.main) }, s = ok.filter { $0.tags.contains(.snack) }
        guard !b.isEmpty, !m.isEmpty, !s.isEmpty else { return [] }
        let sizes = [0.75, 1, 1.25, 1.5, 2]
        var used: [String: Int] = [:], out: [PlannedMeal] = []
        for day in days {
            let g = goal(day)
            var best: (Double, [(Recipe, Double)])?
            for _ in 0..<600 {
                let pick = [b, m, m, s].map { $0.randomElement(using: &rng)!.recipe }
                if m.count > 1 && pick[1].id == pick[2].id { continue }
                let q = pick.map { _ in sizes.randomElement(using: &rng)! }
                let t = zip(pick, q).map { $0.perServing * $1 }.total()
                let score = abs(t.calories - g.calories) / g.calories * 3 + max(0, g.protein - t.protein) / max(g.protein, 1)
                    + pick.map { Double(used[$0.id] ?? 0) * 0.08 }.reduce(0, +) + q.map { abs($0 - 1) * 0.03 }.reduce(0, +)
                if best == nil || score < best!.0 { best = (score, Array(zip(pick, q))) }
            }
            for (i, r) in (best?.1 ?? []).enumerated() {
                used[r.0.id, default: 0] += 1
                out.append(PlannedMeal(date: day, meal: i, recipe: r.0, servings: r.1))
            }
        }
        return out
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
        return t.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// Recipes that fit what is left of the day, best protein match first.
    public static func suggestions(_ catalog: [CatalogRecipe], remaining: Nutrients, limit: Int = 4) -> [CatalogRecipe] {
        guard remaining.calories > 80 else { return [] }
        return catalog.filter { $0.recipe.perServing.calories <= remaining.calories * 1.05 }
            .sorted { score($0, remaining) < score($1, remaining) }.prefix(limit).map { $0 }
    }
    private static func score(_ c: CatalogRecipe, _ r: Nutrients) -> Double {
        let n = c.recipe.perServing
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
