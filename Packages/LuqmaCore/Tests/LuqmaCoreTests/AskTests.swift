import XCTest
@testable import LuqmaCore

final class AskTests: XCTestCase {
    private func env(out: [String] = []) throws -> AskEnv {
        let en = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/Resources/en.json").standardized
        Lang.table = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: en))
        let db = CoreTests.db, j = try Journal(store: Store(path: ":memory:"))
        return AskEnv(db: db, catalog: Catalog.load(db, book: CoreTests.book), journal: j, left: Nutrients(calories: 900, carbs: 90, fat: 30, protein: 60), out: out, index: AskIndex(db))
    }

    /// The web app is held to the same table.
    func testEveryQuestionGoesWhereItShould() throws {
        let e = try env(), file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "questions.txt")
        for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") {
            let p = line.components(separatedBy: "|"), got: String
            switch Ask.plan(p[0], e) {
            case .say: got = "say"
            case .off(let sure): got = sure ? "off" : "unsure"
            case .left: got = "left"
            case .food(let f): got = "food " + f[0].name
            case .recipes: got = "recipes"
            case .log(let l): got = "log " + l.map { "\(Fmt.num($0.quantity)) \($0.food.name)" }.joined(separator: "، ")
            case .water(let ml): got = "water " + Fmt.int(ml)
            case .weight(let kg): got = "weight " + Fmt.num(kg)
            case .plan: got = "plan"
            case .write: got = "write"
            case .ask: got = "ask"
            }
            XCTAssertEqual(got, p[1], p[0])
        }
    }

    func testAnAnswerCarriesOnlyWhatFits() throws {
        let e = try env(out: ["red"]), f = try Ask.facts("كم أحتاج بروتين اليوم", e)
        XCTAssertTrue(f.found.notes.contains { $0.id == "protein" }); XCTAssertTrue(f.text.contains("لحوم حمراء")); XCTAssertLessThan(f.text.count, 3000)
        let c = Ask.cite("جرّب هذي [R1]، وزد البروتين [N1, R1].", f.found)
        XCTAssertEqual(c.text, "جرّب هذي، وزد البروتين"); XCTAssertEqual(c.found.notes.count, 1); XCTAssertEqual(c.found.recipes.count, min(1, f.found.recipes.count))
        XCTAssertFalse(Ask.recipes("عشاء بدون دجاج", e).contains { $0.recipe.ingredients.contains { $0.food.name.contains("دجاج") } })
    }

    func testARecipeFromTheCoachTakesOurShape() throws {
        let e = try env(out: ["red"]), a = AIAccount(id: "gemini", key: "k", model: "gemini-x")
        func reply(_ more: String = "", name: String = "صينية دجاج") -> Data {
            let r = #"{"reply":"جاهزة.","recipes":[{"name":"\#(name)","about":"خفيفة","kitchen":"مصري","tags":["وجبة رئيسية","غريب"],"minutes":45,"servings":4,"ingredients":[{"name":"صدر دجاج نيء","grams":500,"calories":600,"protein":113,"carbs":0,"fat":13},{"name":"صلصة سرية","grams":"100","calories":100,"protein":2,"carbs":20,"fat":1}\#(more)],"steps":[{"text":"1. اطبخ الدجاج","minutes":10},{"text":"اخبزها 25 دقيقة","minutes":25}]}]}"#
            return try! JSONSerialization.data(withJSONObject: ["choices": [["finish_reason": "stop", "message": ["content": "```json\n" + r + "\n```"]]], "usage": ["total_tokens": 900]])
        }
        let got = try AI.recipes(a, reply(), status: 200, e), r = got.made[0]
        XCTAssertEqual(got.text, "جاهزة"); XCTAssertEqual(AI.tokens(reply()), 900)
        XCTAssertEqual(r.steps, ["اطبخ الدجاج، 10 دقيقة", "اخبزها 25 دقيقة"]); XCTAssertEqual(r.steps.map(Cooking.minutes), [10, 25])
        XCTAssertEqual(r.ingredients.map(\.food.source), [.usda, .ai]); XCTAssertEqual(r.ingredients.map(\.grams), [500, 100]); XCTAssertEqual(r.tags, ["وجبة رئيسية"])
        XCTAssertFalse(Ask.check(r, e).contains { $0.state == .bad })
        let c = CatalogRecipe(own: r); XCTAssertTrue(c.fromChat); XCTAssertEqual(c.kitchens, ["مصري"]); XCTAssertEqual(c.per.calories, 175, accuracy: 25)
        // Kept on the phone as it is, and read back with all its details.
        try e.journal.store.save(r); XCTAssertEqual(try e.journal.store.all(Recipe.self), [r])
        for bad in [#",{"name":"لحم خنزير","grams":100,"calories":240,"protein":27,"carbs":0,"fat":14}"#, #",{"name":"لحم بقري مفروم","grams":100,"calories":250,"protein":26,"carbs":0,"fat":15}"#] {
            XCTAssertTrue(Ask.check(try AI.recipes(a, reply(bad), status: 200, e).made[0], e).contains { $0.state == .bad }, bad)
        }
        XCTAssertThrowsError(try AI.recipes(a, reply(name: ""), status: 200, e))
        let ask = try AI.recipe(a, "خلها أخف", e, from: c), body = String(decoding: ask.httpBody!, as: UTF8.self)
        XCTAssertTrue(body.contains("صينية دجاج")); XCTAssertFalse(body.contains("%KITCHENS%"))
        if case .write(let from) = Ask.plan("خلها أخف", e, before: [c]) { XCTAssertEqual(from?.id, c.id) } else { XCTFail("a change goes back to the last recipe") }
    }
}
