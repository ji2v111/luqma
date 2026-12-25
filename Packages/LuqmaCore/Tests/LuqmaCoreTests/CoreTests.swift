import XCTest
@testable import LuqmaCore

final class CoreTests: XCTestCase {
    static let db: FoodDatabase = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Resources/foods.sqlite").standardized
        return try! FoodDatabase(path: root.path)
    }()
    var db: FoodDatabase { Self.db }
    func journal() throws -> Journal { try Journal(store: Store(path: ":memory:")) }
    func food(_ kcal: Double = 200, name: String = "أكل") -> Food {
        .per100g(id: name, name: name, nutrients: Nutrients(calories: kcal, carbs: 20, fat: 5, protein: 10), serving: "صحن", grams: 250, source: .custom)
    }
    func person() -> Profile {
        var p = Profile()
        p.sex = .male; p.heightCm = 180; p.startWeightKg = 80; p.goalWeightKg = 75; p.weeklyKg = -0.5; p.activity = .sedentary
        p.birth = Day.calendar.date(byAdding: .year, value: -30, to: Date())!.addingTimeInterval(-86400)
        return p
    }

    // MARK: goals
    func testGoalMaths() {
        XCTAssertEqual(GoalMath.bmr(sex: .male, weightKg: 80, heightCm: 180, age: 30), 1780)
        XCTAssertEqual(GoalMath.bmr(sex: .female, weightKg: 60, heightCm: 165, age: 25), 1345.25)
        XCTAssertEqual(GoalMath.calories(person(), weightKg: 80), 1680)              // 1780×1.25 − 550 = 1675 → 1680
        var small = person(); small.sex = .female; small.weeklyKg = -1
        XCTAssertEqual(GoalMath.calories(small, weightKg: 50), 1200)                 // floor
        let m = GoalMath.macros(calories: 2000, split: .standard)
        XCTAssertEqual([m.carbs, m.fat, m.protein], [250, 2000 * 0.3 / 9, 100])
        XCTAssertEqual(GoalMath.projectedWeight(current: 80, maintenance: 2200, netCalories: 1700), 80 - 500 * 35 / 7700, accuracy: 1e-9)
        XCTAssertEqual(GoalMath.stepCalories(steps: 2000, weightKg: 80, activity: .sedentary), 0)
        XCTAssertGreaterThan(GoalMath.stepCalories(steps: 10000, weightKg: 80, activity: .sedentary), 250)
    }

    func testExerciseRaisesGoalAndCanBeTurnedOff() throws {
        let j = try journal(); try j.setUp(person(), today: "2026-01-05")
        let d = "2026-01-05"
        try j.add([Portion(food: food())], day: d, meal: 1)                          // 250 g → 500 kcal
        try j.store.save(ExerciseEntry(date: d, name: "جري", isCardio: true, minutes: 30, calories: 300))
        try j.store.save(ExerciseEntry(date: d, name: "بنش", isCardio: false, calories: 999, sets: 3, reps: 10, weightKg: 60))
        var s = try j.summary(d)
        XCTAssertEqual(s.exerciseCalories, 300, "strength work adds no calories")
        XCTAssertEqual(s.remaining, 1680 + 300 - 500)
        XCTAssertEqual(s.goal.target.protein, (1680 + 300) * 0.2 / 4, accuracy: 1e-9)
        XCTAssertEqual(s.netCalories, 200)
        var set = j.settings; set.addExerciseCalories = false; try j.update(settings: set)
        s = try j.summary(d)
        XCTAssertEqual(s.remaining, 1680 - 500)
    }

    func testWeekdayGoalAndRecalculation() throws {
        let j = try journal(); try j.setUp(person(), today: "2026-01-01")
        var s = j.settings; s.weekdayGoals[Day.weekday("2026-01-02")] = DailyGoal(calories: 2500, split: MacroSplit(carbs: 40, protein: 30, fat: 30))
        try j.update(settings: s)
        XCTAssertEqual(j.goal(on: "2026-01-02").base.calories, 2500)
        XCTAssertEqual(j.goal(on: "2026-01-03").base.calories, 1680)
        XCTAssertFalse(try j.needsRecalculation())
        try j.logMeasure(.weight, 75, day: "2026-02-01")
        XCTAssertTrue(try j.needsRecalculation())
        XCTAssertEqual(j.goal(on: "2026-01-03").base.calories, 1680, "goal waits for the user")
        try j.recalculate()
        XCTAssertEqual(j.goal(on: "2026-01-03").base.calories, 1610)                 // (1730×1.25 − 550) = 1612.5
    }

    // MARK: diary
    func testDiaryPersistsCopyHistoryStreak() throws {
        let path = NSTemporaryDirectory() + UUID().uuidString + ".sqlite"
        let t = Day.key(), y = Day.add(t, -1)
        do {
            let j = try Journal(store: Store(path: path)); try j.setUp(person())
            try j.add([Portion(food: food(name: "أ"), servingIndex: 1, quantity: 2)], day: y, meal: 0, at: Date().addingTimeInterval(-9000))
            try j.add([Portion(food: food(name: "ب"))], day: y, meal: 0, at: Date().addingTimeInterval(-8000))
            try j.copy(try j.summary(y).meal(0).filter { $0.title == "أ" }, to: t, meal: 2)
        }
        let j = try Journal(store: Store(path: path))
        XCTAssertTrue(j.isSetUp)
        XCTAssertEqual(try j.summary(t).meal(2).first?.nutrients.calories, 400)
        XCTAssertEqual(try j.history().map(\.food.name), ["أ", "ب"])
        XCTAssertEqual(try j.history().first?.quantity, 2)
        XCTAssertEqual(try j.streak(), 2)
        XCTAssertEqual(try j.streak(today: Day.add(t, 1)), 2, "an empty today does not break the streak")
        XCTAssertEqual(try j.streak(today: Day.add(t, 2)), 0)
        let e = try j.summary(t).entries[0]; try j.store.delete(e)
        XCTAssertTrue(try j.summary(t).entries.isEmpty)
    }

    func testCompleteDay() throws {
        let j = try journal(); try j.setUp(person(), today: "2026-01-05")
        try j.add([Portion(food: food())], day: "2026-01-05", meal: 0)
        XCTAssertNil(try j.complete("2026-01-05"), "too little food to project from")
        XCTAssertTrue(try j.log("2026-01-05").isComplete)
        try j.add([Portion(food: food(), quantity: 2)], day: "2026-01-05", meal: 1)
        XCTAssertEqual(try XCTUnwrap(j.complete("2026-01-05")), 80 + (1500 - 2225) * 35 / 7700, accuracy: 0.001)
    }

    func testBackupRestoreAndBadFile() throws {
        let a = try journal(); try a.setUp(person()); try a.add([Portion(food: food())], day: "2026-01-01", meal: 0)
        let b = try journal(); try b.store.restore(a.store.backup()); try b.reload()
        XCTAssertEqual(b.profile, a.profile)
        XCTAssertEqual(try b.summary("2026-01-01").food, try a.summary("2026-01-01").food)
        XCTAssertThrowsError(try b.store.restore(Data("{}".utf8)))
        XCTAssertEqual(try b.summary("2026-01-01").entries.count, 1, "a bad file changes nothing")
    }

    func testSettingsFromOlderVersionKeepDefaults() throws {
        let s = try Store(path: ":memory:")
        try s.db.run("insert into record(kind,id,json) values('settings','me','{\"id\":\"me\",\"waterGoalMl\":3000}')")
        let j = try Journal(store: s)
        XCTAssertEqual(j.settings.waterGoalMl, 3000); XCTAssertEqual(j.settings.mealNames.count, 4)
        var x = j.settings; x.weekdayGoals[3] = DailyGoal(calories: 1, split: .standard); try j.update(settings: x); try j.reload()
        XCTAssertEqual(j.settings.weekdayGoals[3]?.calories, 1)
    }

    func testCSV() throws {
        let j = try journal(); try j.setUp(person())
        try j.add([Portion(food: food(name: "=1+1, \"x\""))], day: "2026-01-01", meal: 0)
        let f = try j.csv(from: "2026-01-01", to: "2026-01-31")[0].text
        XCTAssertTrue(f.contains("\"'=1+1, \"\"x\"\"\""), f)
        XCTAssertTrue(f.contains("2026-01-01,الفطور"))
    }

    func testDays() {
        XCTAssertEqual(Day.add("2026-02-28", 1), "2026-03-01")
        XCTAssertEqual(Day.week(of: "2026-12-25").first, "2026-12-20")
        XCTAssertEqual(Day.last(3, ending: "2026-01-01"), ["2025-12-30", "2025-12-31", "2026-01-01"])
        XCTAssertEqual(Fmt.parse("١٢٫٥"), 12.5); XCTAssertNil(Fmt.parse("abc")); XCTAssertEqual(Fmt.num(12.0), "12"); XCTAssertEqual(Fmt.num(100, 0), "100")
    }

    // MARK: food database
    func testDatabaseIsSane() throws {
        XCTAssertGreaterThan(db.count, 20000)
        let rice = try XCTUnwrap(db.named("رز أبيض مطبوخ"))
        XCTAssertEqual(rice.nutrients.calories, 130, accuracy: 3, "kJ rows must be converted")
        XCTAssertEqual(try XCTUnwrap(db.named("صدر دجاج مشوي")).nutrients.calories, 165, accuracy: 3)
        XCTAssertEqual(try XCTUnwrap(db.named("بيض مسلوق")).nutrients.calories, 155, accuracy: 3)
        XCTAssertEqual(try XCTUnwrap(db.named("زيت زيتون")).nutrients.calories, 884, accuracy: 5)
    }
    func testSearch() {
        for (q, want) in [("رز", "رز"), ("الدجاج", "دجاج"), ("كبسه", "كبسة"), ("بيض", "بيض"), ("موز", "موز"), ("قهوة", "قهوة"), ("أرز", "رز")] {
            let r = db.search(q).prefix(5).map(\.name)
            XCTAssertTrue(r.contains { $0.contains(want) }, "\(q) → \(r)")
        }
        XCTAssertTrue(db.search("banana").prefix(3).contains { $0.name == "موز" }, "English finds the Arabic entry")
        XCTAssertEqual(db.search("\" OR * (").count, 0 + db.search("or").count)
        XCTAssertTrue(db.search("   ").isEmpty)
        measure { _ = db.search("ch") }
    }
    func testBarcode() throws {
        XCTAssertEqual(FoodDatabase.normalizeBarcode("0012000001"), "12000001")
        let any = try XCTUnwrap(db.search("nutella").first { $0.barcode != nil })
        XCTAssertEqual(db.barcode("0" + any.barcode!)?.id, any.id)
        XCTAssertNil(db.barcode("999999999999999"))
    }

    // MARK: parsing
    func testPhrases() {
        let p = PhraseParser { q in self.db.search(q, limit: 1).isEmpty == false }
        XCTAssertEqual(p.parse("بيضتين وكوب حليب و100 جرام رز"), [.init(quantity: 2, unit: nil, query: "بيض"), .init(quantity: 1, unit: .cup, query: "حليب"), .init(quantity: 100, unit: .gram, query: "رز")])
        XCTAssertEqual(p.parse("ورق عنب"), [.init(quantity: 1, unit: nil, query: "ورق عنب")])
        XCTAssertEqual(p.parse("كوب ونص رز"), [.init(quantity: 1.5, unit: .cup, query: "رز")])
        XCTAssertEqual(p.parse("نص كوب شوفان"), [.init(quantity: 0.5, unit: .cup, query: "شوفان")])
        XCTAssertEqual(p.parse("ثلاث حبات تمر، قهوة عربية"), [.init(quantity: 3, unit: .piece, query: "تمر"), .init(quantity: 1, unit: nil, query: "قهوه عربيه")])
        XCTAssertEqual(p.parse("2 eggs and a cup of milk"), [.init(quantity: 2, unit: nil, query: "eggs"), .init(quantity: 1, unit: .cup, query: "milk")])
        XCTAssertEqual(p.line("1 1/2 cups rice, washed"), .init(quantity: 1.5, unit: .cup, query: "rice"))
        XCTAssertEqual(p.line("ملعقة صغيرة سكر"), .init(quantity: 1, unit: .teaspoon, query: "سكر"))
        XCTAssertEqual(p.line("½ cup oats"), .init(quantity: 0.5, unit: .cup, query: "oats"))
        XCTAssertEqual(p.parse("دجاج ورز").map(\.query), ["دجاج", "رز"])
    }
    func testEverydayWords() {
        for (q, want) in [("بيض", "بيض مسلوق"), ("بيضة", "بيض مسلوق"), ("الرز", "رز أبيض مطبوخ"), ("دجاج", "صدر دجاج مشوي"), ("egg", "بيض مسلوق"), ("تفاحة", "تفاح"), ("بصلة", "بصل")] {
            XCTAssertEqual(db.search(q).first?.name, want, q)
        }
        for (w, n) in Staples.names { XCTAssertNotNil(db.named(n), n); XCTAssertEqual(TextNorm.fold(w), w) }
    }
    func testResolve() throws {
        let p = try XCTUnwrap(ParsedItem(quantity: 100, unit: .gram, query: "رز").resolve(in: db))
        XCTAssertTrue(p.food.name.contains("رز")); XCTAssertEqual(p.nutrients.calories, p.food.nutrients.calories, accuracy: 0.01)
        let eggs = try XCTUnwrap(ParsedItem(quantity: 2, unit: nil, query: "بيض").resolve(in: db))
        XCTAssertEqual(eggs.quantity, 2); XCTAssertTrue(eggs.food.name.contains("بيض"))
        XCTAssertNil(ParsedItem(quantity: 1, unit: nil, query: "ززززقق").resolve(in: db))
    }

    func testOpenFoodFacts() throws {
        let j = #"{"product":{"code":"0628100","product_name":"Milk","product_name_ar":"حليب","brands":"Almarai, X","serving_quantity":"200","nutriments":{"energy-kcal_100g":64,"proteins_100g":3.2,"fat_100g":"3.5","carbohydrates_100g":4.8,"sodium_100g":0.05}}}"#
        let f = try XCTUnwrap(OpenFoodFacts.parseProduct(Data(j.utf8)))
        XCTAssertEqual(f.name, "حليب"); XCTAssertEqual(f.brand, "Almarai"); XCTAssertEqual(f.nutrients.fat, 3.5)
        XCTAssertEqual(f.nutrients[.sodium], 50, accuracy: 1e-9); XCTAssertEqual(f.servings[0].multiplier, 2)
        XCTAssertNil(OpenFoodFacts.parseProduct(Data("{\"status\":0}".utf8)))
        XCTAssertTrue(OpenFoodFacts.searchRequest("رز & x")!.url!.absoluteString.contains("%26"))
    }
    func testRecipeImport() throws {
        let h = #"<html><script type="application/ld+json">{"@context":"x"}</script><script type='application/ld+json'>{"@graph":[{"@type":"WebPage"},{"@type":["Recipe"],"name":"Rice &amp; Egg","recipeYield":["4 servings"],"recipeIngredient":["1 cup rice","2 eggs"],"recipeInstructions":[{"@type":"HowToStep","text":"<b>Cook</b> it"}]}]}</script>"#
        XCTAssertEqual(RecipeImporter.parse(html: h), .init(name: "Rice & Egg", servings: 4, ingredients: ["1 cup rice", "2 eggs"], steps: ["Cook it"]))
        XCTAssertNil(RecipeImporter.parse(html: "<p>hi</p>"))
    }
    func testClaudeFormats() throws {
        let r = try Claude.mealScan(key: "k", jpeg: Data([1, 2]), hint: "")
        let b = try XCTUnwrap(JSONSerialization.jsonObject(with: r.httpBody!) as? [String: Any])
        XCTAssertEqual(b["model"] as? String, "claude-opus-5-6")
        let inner = #"{\"items\":[{\"name\":\"رز\",\"grams\":200,\"calories\":260,\"protein\":5,\"carbs\":56,\"fat\":0.6}]}"#
        let f = try Claude.meal(Data("{\"stop_reason\":\"end_turn\",\"content\":[{\"type\":\"thinking\",\"thinking\":\"\"},{\"type\":\"text\",\"text\":\"\(inner)\"}]}".utf8), status: 200)
        XCTAssertEqual(f[0].nutrients.calories, 130); XCTAssertEqual(f[0].nutrients(serving: 0, quantity: 1).calories, 260)
        XCTAssertThrowsError(try Claude.text(Data("{\"stop_reason\":\"refusal\",\"content\":[]}".utf8), status: 200))
        XCTAssertThrowsError(try Claude.text(Data(), status: 401))
    }

    // MARK: plan and coach
    func testCatalogAndPlan() throws {
        let c = Catalog.load(db)
        XCTAssertEqual(c.count, Catalog.source.split(separator: "\n").count, "every ingredient must exist")
        for r in c { XCTAssertTrue((90...800).contains(r.recipe.perServing.calories), "\(r.recipe.name) \(r.recipe.perServing.calories)") }
        let days = Day.week(of: "2026-01-05")
        for kcal in [1500.0, 2200, 3000] {
            let g = GoalMath.macros(calories: kcal, split: .standard)
            let plan = Planner.plan(days: days, goal: { _ in g }, catalog: c, options: PlanOptions(), seed: 7)
            XCTAssertEqual(plan.count, 28)
            for d in days {
                let t = plan.filter { $0.date == d }.map { $0.recipe.perServing * $0.servings }.total().calories
                XCTAssertEqual(t, kcal, accuracy: kcal * 0.08)
            }
            XCTAssertFalse(Planner.groceries(plan).isEmpty)
        }
        var o = PlanOptions(); o.vegetarian = true; o.quickOnly = true
        XCTAssertEqual(Planner.plan(days: days, goal: { _ in GoalMath.macros(calories: 1800, split: .standard) }, catalog: c, options: o, seed: 1).count, 28)
        XCTAssertFalse(Planner.suggestions(c, remaining: Nutrients(calories: 600, protein: 40)).isEmpty)
    }
    func testCoach() throws {
        let j = try journal(); try j.setUp(person())
        XCTAssertEqual(try Coach.week(j).count, 1)
        for d in Day.last(3) { try j.add([Portion(food: food(), quantity: 6)], day: d, meal: 0) }
        XCTAssertTrue(try Coach.week(j).contains { $0.title == "فوق هدف السعرات" })
        XCTAssertTrue(try Coach.context(j).contains("ذكر"))
    }
}
