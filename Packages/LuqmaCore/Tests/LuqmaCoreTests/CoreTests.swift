import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import LuqmaCore

final class CoreTests: XCTestCase {
    static let db: FoodDatabase = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Resources/foods.sqlite").standardized
        return try! FoodDatabase(path: root.path)
    }()
    var db: FoodDatabase { Self.db }
    static let book = try! String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Resources/recipes.txt").standardized, encoding: .utf8)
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
        XCTAssertEqual(GoalMath.projectedWeight(current: 80, maintenance: 2200, netCalories: 1700), 77.8464, accuracy: 0.001)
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
        let two = try j.summary(y).meal(0)
        try j.move(two, to: 3)
        XCTAssertEqual(try j.summary(y).meal(3).map(\.id), two.map(\.id), "moved, not copied"); XCTAssertTrue(try j.summary(y).meal(0).isEmpty)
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
        XCTAssertEqual(try XCTUnwrap(j.complete("2026-01-05")), 76.8772, accuracy: 0.001)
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
    func testEstimatedWeightOpensInGrams() {
        let f = Food.per100g(id: "ai:1", name: "شاورما دجاج", nutrients: Nutrients(calories: 200), serving: "الكمية المقدرة", grams: 350, source: .ai), p = Portion.weighed(f)
        XCTAssertEqual(p.amountText, "350 غ"); XCTAssertEqual(p.nutrients.calories, 700, accuracy: 0.01)
    }
    /// The same list is in web.test.js.
    func testMisheardNames() {
        for (said, want) in [("كبسه دجاد", "كبسة دجاج"), ("شاور ما دجاج", "شاورما دجاج"), ("تميز", "تميس"), ("شكشوكا", "شكشوكة"), ("فول مدمص", "فول مدمس"), ("زبادي يونانى", "زبادي يوناني"), ("chiken kabsa", "كبسة دجاج")] { XCTAssertEqual(db.meant(said)?.name, want, said) }
        XCTAssertNil(db.meant("قضيب حديد مجلفن")); XCTAssertEqual(db.meant("nutella")?.id, db.search("nutella", limit: 1).first?.id)
        let p = PhraseParser { !self.db.search($0, limit: 1).isEmpty }.parse("تغديت صحن كبسه دجاد ونص رغيف تميز").compactMap { $0.resolve(in: db) }
        XCTAssertEqual(p.map(\.food.name), ["كبسة دجاج", "تميس"]); XCTAssertEqual(p.last?.quantity, 0.5)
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
    func testAIFormats() throws {
        let c = AIAccount(id: "claude", key: "k", model: "claude-opus-5-6"), o = AIAccount(id: "openai", key: "k", model: "gpt-5.1")
        func body(_ r: URLRequest) throws -> [String: Any] { try XCTUnwrap(JSONSerialization.jsonObject(with: r.httpBody!) as? [String: Any]) }
        let r = try AI.photo(c, jpeg: Data([1, 2]), label: false, hint: ""), b = try body(r)
        XCTAssertEqual(b["model"] as? String, "claude-opus-5-6"); XCTAssertEqual(r.value(forHTTPHeaderField: "x-api-key"), "k"); XCTAssertNotNil(b["output_config"])
        let q = try AI.coach(o, facts: "x", turns: [(true, "hi")])
        XCTAssertEqual(q.url?.absoluteString, "https://api.openai.com/v1/chat/completions"); XCTAssertEqual(q.value(forHTTPHeaderField: "Authorization"), "Bearer k")
        XCTAssertEqual((try body(q)["messages"] as? [[String: Any]])?.count, 2)
        let inner = #"{\"items\":[{\"name\":\"رز\",\"grams\":200,\"calories\":260,\"protein\":5,\"carbs\":56,\"fat\":0.6}],\"seen\":\"صحن رز.\"}"#
        let (f, seen) = try AI.foods(c, Data("{\"stop_reason\":\"end_turn\",\"content\":[{\"type\":\"thinking\",\"thinking\":\"\"},{\"type\":\"text\",\"text\":\"\(inner)\"}]}".utf8), status: 200)
        XCTAssertEqual(seen, "صحن رز"); XCTAssertEqual(f[0].nutrients.calories, 130, accuracy: 1e-9); XCTAssertEqual(f[0].nutrients(serving: 0, quantity: 1).calories, 260, accuracy: 1e-9)
        XCTAssertEqual(try AI.foods(o, Data("{\"choices\":[{\"finish_reason\":\"stop\",\"message\":{\"content\":\"```json\\n\(inner)\\n```\"}}]}".utf8), status: 200).foods.count, 1)
        XCTAssertThrowsError(try AI.text(c, Data("{\"stop_reason\":\"refusal\",\"content\":[]}".utf8), status: 200)) { XCTAssertEqual(($0 as? AIFailure)?.kind, .refuse) }
        XCTAssertThrowsError(try AI.models(AIAccount(id: "custom", key: "", base: "http://x"))) { XCTAssertEqual(($0 as? AIFailure)?.kind, .blocked) }
        for p in AIProvider.all where p.id != "custom" { XCTAssertEqual(try AI.models(AIAccount(id: p.id, key: "k")).url?.scheme, "https", p.id) }
    }
    func testAIErrors() {
        let o = AIAccount(id: "openai", key: "k", model: "m")
        func kind(_ status: Int, _ body: String, _ after: String? = nil) -> (AIFailure.Kind?, Double?) {
            do { _ = try AI.text(o, Data(body.utf8), status: status, after: after); return (nil, nil) } catch { let e = error as? AIFailure; return (e?.kind, e?.wait) }
        }
        XCTAssertEqual(kind(429, #"{"error":{"message":"You exceeded your current quota","code":"insufficient_quota"}}"#).0, .credit)
        let l = kind(429, #"{"error":{"message":"Rate limit reached. Please try again in 1m20s."}}"#); XCTAssertEqual(l.0, .limit); XCTAssertEqual(l.1, 80)
        XCTAssertEqual(kind(429, "{}", "12").1, 12)
        XCTAssertEqual(kind(429, #"{"error":{"message":"limit per day"}}"#).0, .daily)
        XCTAssertEqual(kind(401, "").0, .key); XCTAssertEqual(kind(403, "").0, .denied); XCTAssertEqual(kind(404, "").0, .model)
        XCTAssertEqual(kind(413, "").0, .long); XCTAssertEqual(kind(503, "").0, .busy); XCTAssertEqual(kind(418, "").0, .other)
    }
    func testAIModels() throws {
        let o = AIAccount(id: "openai", key: "k")
        let list = try AI.models(o, Data(#"{"data":[{"id":"gpt-4.1","created":1},{"id":"gpt-5.1","created":3},{"id":"gpt-5.1-mini","created":2},{"id":"whisper-1","created":9},{"id":"text-embedding-3","created":9}]}"#.utf8), status: 200)
        XCTAssertEqual(list, ["gpt-5.1", "gpt-5.1-mini", "gpt-4.1"]); XCTAssertEqual(AI.suggested(o, list), "gpt-5.1")
    }

    // MARK: goals that follow the diary. The same numbers are in server/test/goals.test.js
    func testTuning() throws {
        let p = GoalMath.macros(calories: 2000, split: .standard, proteinG: 128)
        XCTAssertEqual(p[.protein], 128); XCTAssertEqual(p[.carbs], 232.5, accuracy: 0.01); XCTAssertEqual(p[.fat], 62, accuracy: 0.01)
        XCTAssertEqual(GoalMath.macros(calories: 1200, split: .standard, proteinG: 160)[.protein], 105)
        XCTAssertEqual(GoalMath.macros(calories: 2000, split: .standard, proteinG: 60)[.protein], 100)
        var me = person(); me.goalWeightKg = 70; me.weeklyKg = -0.5
        let d = try XCTUnwrap(GoalMath.daysToGoal(me, from: 80)); XCTAssertEqual(d, 158, accuracy: 20); XCTAssertGreaterThan(d, 140)
        me.weeklyKg = 0; XCTAssertNil(GoalMath.daysToGoal(me, from: 80))
        let w = (0..<10).map { (i: Int) -> (x: Double, kg: Double) in let x = Double(i * 3); return (x: x, kg: 80 - 0.05 * x) }
        XCTAssertEqual(GoalMath.correction(net: Array(repeating: 2000, count: 20), weights: w) { _ in 2225 }, 130)
        XCTAssertNil(GoalMath.correction(net: Array(repeating: 2000, count: 13), weights: w) { _ in 2225 }); XCTAssertNil(GoalMath.correction(net: Array(repeating: 2000, count: 20), weights: Array(w.prefix(3))) { _ in 2225 })
    }
    func testWeeklyTuning() throws {
        let j = try journal(), today = "2026-01-28"; try j.setUp(person(), today: "2025-12-01")   // a Wednesday; the week began on the 25th
        for i in 0..<28 { let d = Day.add("2025-12-28", i); try j.store.save(DiaryEntry(date: d, meal: 0, quick: Nutrients(calories: 2600))); if i % 3 == 0 { try j.logMeasure(.weight, 80, day: d) } }
        let before = j.suggestedCalories, by = try j.retune(today: today)
        XCTAssertGreaterThan(by, 100); XCTAssertEqual(j.suggestedCalories, before + by); XCTAssertEqual(j.settings.tuning?.day, "2026-01-25"); XCTAssertNil(j.settings.tuning?.proteinG)
        XCTAssertEqual(try j.retune(today: "2026-01-31"), 0, "once a week")
        for d in ["2026-01-26", "2026-01-28"] { try j.store.save(ExerciseEntry(date: d, name: "x", isCardio: false, minutes: 0, calories: 0)) }
        try j.retune(today: "2026-02-01"); XCTAssertEqual(j.settings.tuning?.proteinG, 128); XCTAssertEqual(j.goal(on: "2026-02-01").base[.protein], 128, accuracy: 0.01)
        var s = j.settings; s.useTuning = false; s.proteinByWeight = false; try j.update(settings: s)
        XCTAssertEqual(j.suggestedCalories, before); XCTAssertLessThan(j.goal(on: "2026-02-01").base[.protein], 100)
    }
    func testIdeasForAMeal() throws {
        let j = try journal(); try j.setUp(person())
        XCTAssertEqual(try j.ideas(meal: 0) { Self.db.named($0) }.map(\.food.name).first, "بيض مسلوق")
        for m in 0..<4 { XCTAssertEqual(try j.ideas(meal: m) { Self.db.named($0) }.count, 5) }
        try j.add([Portion(food: food(), quantity: 2)], day: Day.key(), meal: 0)
        let i = try j.ideas(meal: 0) { Self.db.named($0) }; XCTAssertEqual(i.first?.food.id, food().id); XCTAssertEqual(i.first?.quantity, 2)
    }

    // MARK: cooking
    func testStepAmountsFollowThePeople() {
        let s = "أضف {4c} ماء و{1s} ملح"
        XCTAssertEqual([0.25, 0.5, 1, 2].map { Cooking.step(s, $0) }, ["أضف كوب ماء وربع ملعقة ملح", "أضف كوبين ماء ونصف ملعقة ملح", "أضف 4 أكواب ماء وملعقة ملح", "أضف 8 أكواب ماء وملعقتين ملح"])
        XCTAssertEqual(Cooking.step("مع {0.5c} ماء", 0.25), "مع ملعقتين كبيرة ماء"); XCTAssertEqual(Cooking.step("و{1s} خل", 0.05), "ورشة خل"); XCTAssertEqual(Cooking.step("و{5c} ماء", 0.25), "و1¼ كوب ماء")
        XCTAssertEqual(Cooking.step("بدون { قوس"), "بدون { قوس")
        for c in Catalog.load(db, book: Self.book) { for x in c.recipe.steps { XCTAssertFalse(Cooking.step(x, 1 / c.recipe.servings).contains("{"), x) } }
    }
    func testKitchens() {
        let k = db.kitchens(), names = Set(k.map(\.name))
        XCTAssertGreaterThan(k.count, 40); XCTAssertEqual(k[0].count, db.dishes(of: k[0].name).count)
        for (place, dish) in FoodDatabase.faces { XCTAssertTrue(names.contains(place), place); XCTAssertNotNil(db.named(dish), dish) }
        for c in Catalog.load(db, book: Self.book) { XCTAssertFalse(c.about.isEmpty); XCTAssertFalse(c.kitchen.isEmpty) }
    }
    func testBackupWithPhotosAndWipe() throws {
        let a = try journal(); try a.setUp(person()); try a.add([Portion(food: food(), quantity: 2)], day: "2026-01-05", meal: 0)
        let d = try a.store.backup(photos: ["x.jpg": Data([1, 2, 3])]), b = try journal()
        XCTAssertEqual(try b.store.restore(d), ["x.jpg": Data([1, 2, 3])]); try b.reload()
        XCTAssertTrue(b.isSetUp); XCTAssertEqual(try b.summary("2026-01-05").entries.count, 1)
        XCTAssertThrowsError(try b.store.restore(Data("{}".utf8))); XCTAssertEqual(try b.summary("2026-01-05").entries.count, 1, "a wrong file changes nothing")
        try b.store.wipe(); try b.reload()
        XCTAssertFalse(b.isSetUp); XCTAssertEqual(try b.store.pendingCount(), 0); XCTAssertNil(b.store.lastSync)
    }

    // MARK: shared recipes
    func testSharedRecipe() throws {
        let own = try XCTUnwrap(Catalog.load(db).first).recipe
        var r = own; r.id = "made-by-the-coach"; r.about = "خفيفة"; r.kitchen = "سعودي"; r.tags = ["سناك"]; r.minutes = 20; r.by = Ask.chat; r.was = "older"
        r.ingredients.append(Portion(food: .per100g(id: "x", name: "توابل سرية", nutrients: Nutrients(calories: 300, carbs: 50, fat: 5, protein: 10), serving: nil, grams: nil, source: .ai), servingIndex: 0, quantity: 0.2))
        let json = try JSONEncoder().encode(SharedRecipe(r)), text = String(decoding: json, as: UTF8.self)
        XCTAssertFalse(text.contains("older") || text.contains("\"by\""), "nothing but the recipe")
        let back = try JSONDecoder().decode(SharedRecipe.self, from: json).recipe(db)
        XCTAssertEqual(back.perServing.calories, r.perServing.calories, accuracy: 3); XCTAssertEqual(back.from, SharedRecipe.mark); XCTAssertEqual(back.steps, r.steps)
        XCTAssertEqual(back.ingredients.first?.food, own.ingredients.first?.food); XCTAssertEqual(back.ingredients.last?.food.source, .ai)
        let one = SharedRecipe(r); var two = one; two.id = "another-recipe"
        XCTAssertEqual(SharedNews(recipes: [two], next: 2, more: false, gone: [one.id]).added(to: [one]).map(\.id), [two.id])
    }

    // MARK: plan and coach
    func testCatalogAndPlan() throws {
        let c = Catalog.load(db, book: Self.book)
        XCTAssertEqual(c.count, (Catalog.source + "\n" + Self.book).split(separator: "\n").count, "every ingredient must exist")
        for r in c { XCTAssertTrue(((r.has(.drink, .salad, .snack, .soup) ? 10 : 90)...900).contains(r.recipe.perServing.calories), "\(r.recipe.name) \(r.recipe.perServing.calories)") }
        let days = Day.week(of: "2026-01-05")
        for kcal in [1500.0, 2200, 3000] {
            let g = GoalMath.macros(calories: kcal, split: .standard)
            for (meals, snacks) in [([0, 1, 2], 1), ([0, 2], 0), ([1, 2], 2), ([0, 1, 2], 0), ([2], 1)] {
                var o = PlanOptions(); o.meals = meals; o.snacks = snacks
                let plan = Planner.plan(days: days, goal: { _ in g }, catalog: c, options: o, seed: 7)
                XCTAssertEqual(Set(plan.map(\.meal)), Set(meals + (snacks > 0 ? [3] : [])))
                XCTAssertTrue(plan.allSatisfy { $0.servings <= 2.5 })
                if meals.count < 2 { continue }
                let average = plan.map { $0.recipe.perServing * $0.servings }.total().calories / 7
                XCTAssertEqual(average, kcal, accuracy: kcal * 0.08, "\(meals) \(snacks)")
                XCTAssertFalse(Planner.groceries(plan).isEmpty)
            }
        }
        // Without lunch, breakfast and dinner grow by the same measure and breakfast stays the smaller.
        var two = PlanOptions(); two.meals = [0, 2]; two.snacks = 0
        XCTAssertEqual(two.slots.map { ($0.share * 100).rounded() }, [45, 55]); XCTAssertEqual(two.slots[0].times, two.slots[1].times, accuracy: 0.001)
        var o = PlanOptions(); o.out = PlanRules.meats + ["onion", "بيض مسلوق"]; o.minutes = 45; o.skip = ["حلويات"]
        let left = Planner.allowed(c, o)
        XCTAssertFalse(left.isEmpty)
        for r in left {
            XCTAssertTrue(r.minutes <= 45 && !r.tags.contains(.sweet), r.id)
            for p in r.recipe.ingredients { XCTAssertTrue(["لحم", "دجاج", "سمك", "روبيان", "بيض مسلوق"].allSatisfy { !p.food.name.contains($0) } && !p.food.name.hasPrefix("بصل"), "\(r.id): \(p.food.name)") }
        }
        o = PlanOptions(); o.kitchens = ["سعودي"]
        XCTAssertTrue(Planner.allowed(c, o).allSatisfy { $0.kitchens.contains("سعودي") })
        let named = PlanRules.kitchenGroups.flatMap(\.kitchens)
        XCTAssertEqual(Set(named).count, named.count); XCTAssertTrue(Set(c.flatMap(\.kitchens)).isSubset(of: named))
        o = PlanOptions(); o.cookTwice = true
        let twice = Planner.plan(days: days, goal: { _ in GoalMath.macros(calories: 2000, split: .standard) }, catalog: c, options: o, seed: 3)
        func dishes(_ d: Int, _ m: Int) -> [String] { twice.filter { $0.date == days[d] && $0.meal == m }.map(\.recipe.id) }
        XCTAssertEqual(dishes(0, 1), dishes(1, 1)); XCTAssertNotEqual(dishes(0, 1), dishes(2, 1))
        XCTAssertFalse(Planner.suggestions(c, remaining: Nutrients(calories: 600, protein: 40)).isEmpty)
    }
    /// The same cases are in web.test.js.
    func testBarcodeAndPhotoChecks() {
        for (raw, code, id) in Self.barcodes { let r = MediaCheck.barcode(raw); XCTAssertEqual(r.code, code, raw); XCTAssertEqual(r.verdict.id, id, raw) }
        XCTAssertEqual(MediaCheck.barcode("12345").verdict.whyText, "عدد أرقامه 5، والباركود 8 أو 12 أو 13 رقم")
        let w = 100, flat = [UInt8](repeating: 120, count: w * w), board = (0..<(w * w)).map { UInt8(($0 / w / 10 + $0 % w / 10) % 2 == 0 ? 40 : 210) }
        let soft = (0..<(w * w)).map { UInt8(60 + ($0 % w)) }
        func id(_ g: [UInt8], _ side: Int = 1000) -> String { MediaCheck.photo(width: side, height: side, gray: g, columns: w).id }
        XCTAssertEqual(id(board, 150), "photo-small"); XCTAssertEqual(id(flat), "photo-blank"); XCTAssertEqual(id(board), "photo")
        XCTAssertEqual(id(soft), "photo-blur"); XCTAssertEqual(id(board.map { $0 / 8 }), "photo-dark")
        XCTAssertEqual(Set(MediaCheck.all.map(\.id)).count, MediaCheck.all.count)
        XCTAssertTrue(MediaCheck.all.allSatisfy { $0.state == .ok || !$0.fix.isEmpty })
    }
    static let barcodes: [(String, String, String)] = [
        ("6281007023450", "6281007023450", "code"), ("٦٢٨١٠٠٧٠٢٣٤٥٠", "6281007023450", "code"), ("Barcode: 6 281007 023450", "6281007023450", "code"), ("036000291452", "036000291452", "code"),
        ("96385074", "96385074", "code"), ("04252614", "042100005264", "code"), ("6281007023451", "", "code-digit"), ("12345", "", "code-short"), ("123456789012345678", "", "code-long"),
        ("", "", "code-empty"), ("https://example.com/6281007023450", "", "code-link"), ("كبسة", "", "code-link"), ("9780306406157", "9780306406157", "code-book"), ("2012345000001", "2012345000001", "code-shop")]

    func testFoodGroups() {
        for (n, g) in ["نقانق دجاج": ["bird"], "صوص سمك": ["fish"], "خبز أبيض": ["gluten"], "حليب جوز الهند": [], "زبدة فول سوداني": ["peanut"], "دقيق ذرة": [], "لحم بقري مفروم مطبوخ": ["red"], "بصل أخضر": ["onion"], "فاصوليا خضراء مطبوخة": [], "صوص صويا": ["gluten", "soy"], "زيت زيتون": []] { XCTAssertEqual(PlanRules.groups(of: n), g, n) }
    }
    func testWeightWay() {
        var p = person(); p.startWeightKg = 80; p.goalWeightKg = 75; p.goals = ["أنزل وزني", "أبني عضل"]
        XCTAssertEqual(WeightWay(goals: p.goals), .lose); XCTAssertNil(WeightWay(goals: ["أبني عضل"]))
        p.aim(.lose, now: 80); XCTAssertEqual(p.goalWeightKg, 75); XCTAssertEqual(p.weeklyKg, -0.5)
        p.aim(.gain, now: 80); XCTAssertEqual(p.goalWeightKg, 84); XCTAssertEqual(p.weeklyKg, 0.25); XCTAssertEqual(p.goals, ["أزيد وزني", "أبني عضل"])
        p.aim(.keep, now: 80); XCTAssertEqual(p.goalWeightKg, 80); XCTAssertEqual(p.weeklyKg, 0)
        XCTAssertFalse(WeightWay.gain.fits(80, now: 80)); XCTAssertFalse(WeightWay.gain.fits(75, now: 80)); XCTAssertTrue(WeightWay.gain.fits(80.1, now: 80)); XCTAssertFalse(WeightWay.lose.fits(81, now: 80))
        for w in [WeightWay.lose, .gain] { XCTAssertFalse(w.rates.contains(0)); for kg in stride(from: 30.0, to: 250, by: 7) { XCTAssertTrue(w.fits(w.target(from: kg), now: kg)) } }
    }
    func testNoFullStopAtTheEnd() {
        XCTAssertEqual(sentences("حفظنا اليوم", "", "The disk is full."), "حفظنا اليوم. The disk is full")
        XCTAssertEqual("One. Two.\n**Three.**\nWait...\n1.5".undotted, "One. Two\n**Three**\nWait...\n1.5")
        XCTAssertEqual("**Eat well**.".undotted, "**Eat well**")
    }
    func testCoach() throws {
        let j = try journal(); try j.setUp(person())
        XCTAssertEqual(try Coach.week(j).count, 1)
        for d in Day.last(3) { try j.add([Portion(food: food(), quantity: 6)], day: d, meal: 0) }
        XCTAssertTrue(try Coach.week(j).contains { $0.title == "فوق هدف السعرات" })
        XCTAssertTrue(try Coach.context(j).contains("ذكر"))
    }
}
