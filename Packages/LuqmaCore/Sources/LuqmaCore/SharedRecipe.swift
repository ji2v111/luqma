import Foundation

/// A recipe on its way to or from the shared book: only what someone else needs to cook it. Must stay in step with web/src/shared.js.
public struct SharedRecipe: Codable, Sendable, Equatable {
    public struct Item: Codable, Sendable, Equatable {
        public var name: String, grams: Double
        /// In 100 g.
        public var calories: Double, protein: Double, carbs: Double, fat: Double
    }
    public var id: String, name: String, about: String, kitchen: String, tags: [String], minutes: Double, servings: Double
    public var ingredients: [Item], steps: [String]
    public var lang: String?

    public init(_ r: Recipe) {
        func round(_ x: Double) -> Double { (x * 100).rounded() / 100 }
        id = r.id; name = r.name; about = r.about ?? ""; kitchen = r.kitchen ?? ""; tags = r.tags ?? []; minutes = Double(max(1, r.minutes ?? 1)); servings = r.servings; steps = r.steps
        ingredients = r.ingredients.map { p in
            let g = max(p.grams, 0.01), n = p.nutrients * (100 / g)
            return Item(name: p.food.name, grams: round(g), calories: round(n.calories), protein: round(n.protein), carbs: round(n.carbs), fat: round(n.fat))
        }
    }
    /// The recipe as the app keeps it: with its own food where the values agree, or one made from what came along.
    public func recipe(_ db: FoodDatabase) -> Recipe {
        var known: [String: Food?] = [:]
        return recipe { n in if known[n] == nil { known[n] = .some(db.named(n)) }; return known[n] ?? nil }
    }
    public func recipe(_ named: (String) -> Food?) -> Recipe {
        let parts = ingredients.map { i -> Portion in
            if let own = named(i.name), let g = own.gramServingIndex, abs(own.nutrients.calories - i.calories) <= max(5, i.calories * 0.06) { return Portion(id: id + i.name, food: own, servingIndex: g, quantity: i.grams) }
            let f = Food.per100g(id: "ai:" + id + i.name, name: i.name, nutrients: Nutrients(calories: i.calories, carbs: i.carbs, fat: i.fat, protein: i.protein), serving: "الكمية المقدرة", grams: i.grams, source: .ai)
            return Portion(id: id + i.name, food: f, servingIndex: f.gramServingIndex ?? 0, quantity: i.grams)
        }
        var r = Recipe(id: id, name: name, servings: max(1, servings), ingredients: parts, steps: steps)
        r.about = about; r.kitchen = kitchen; r.tags = tags; r.minutes = Int(minutes); r.by = Ask.chat; r.from = Self.mark
        return r
    }
    /// Marks a recipe that came from someone else, so it is not handed in again.
    public static let mark = "shared"
}
/// What the shared book answers.
public struct SharedNews: Codable, Sendable {
    public var recipes: [SharedRecipe], next: Int, more: Bool, gone: [String]
    /// The list a phone holds after this news.
    public func added(to list: [SharedRecipe], most: Int = 2000) -> [SharedRecipe] {
        let gone = Set(gone), new = Set(recipes.map(\.id))
        return Array((list.filter { !gone.contains($0.id) && !new.contains($0.id) } + recipes).suffix(most))
    }
}
