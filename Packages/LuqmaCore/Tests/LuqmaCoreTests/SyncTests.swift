import XCTest
@testable import LuqmaCore

final class SyncTests: XCTestCase {
    private let today = Day.key(), yesterday = Day.add(Day.key(), -1), earlier = Day.add(Day.key(), -5)
    private func store() throws -> Store { try Store(path: ":memory:") }
    private func day(_ d: String, _ w: Double) -> DayLog { var x = DayLog(day: d); x.waterMl = w; return x }

    func testOfflineKeepsQueueThenSends() async throws {
        let s = try store()
        try s.save(day(today, 250)); try s.save(day(today, 500)); try s.save(day(yesterday, 100))
        XCTAssertEqual(try s.pendingCount(), 2)
        do { try await s.sync { _ in throw URLError(.notConnectedToInternet) }; XCTFail() } catch {}
        XCTAssertEqual(try s.pendingCount(), 2); XCTAssertNil(s.lastSync)
        var got: [SyncItem] = []
        try await s.sync(batch: 1) { got += $0.changes; return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(got.map(\.id).sorted(), [yesterday, today])
        XCTAssertTrue(got.contains { $0.json?.contains("500") == true })
        XCTAssertEqual(try s.pendingCount(), 0); XCTAssertNotNil(s.lastSync)
    }
    func testOnlyTheLastWeekAndOnlySomeKindsLeave() async throws {
        let s = try store()
        try s.save(day(today, 1)); try s.save(day(Day.add(today, -8), 1))
        try s.save(Dose(at: Date(), medication: "x", amount: "", site: "")); try s.save(Recipe(name: "x", servings: 1, ingredients: []))
        XCTAssertEqual(try s.pendingCount(), 1)
        var got: [String] = []
        try await s.sync { got += $0.changes.map(\.id); return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(got, [today])
        // The server forgot this phone: the week goes up again, once.
        var n = 0
        try await s.sync { r in n += 1; return SyncResponse(changes: [], cursor: 0, reset: true) }
        XCTAssertEqual(n, 2); XCTAssertEqual(try s.pendingCount(), 0)
    }
    func testDeleteIsSent() async throws {
        let s = try store(); let d = day(today, 1); try s.save(d); try s.delete(d)
        var got: [SyncItem] = []
        try await s.sync { got += $0.changes; return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(got, [SyncItem(kind: "day", id: today)])
    }
    func testEditDuringRequestStaysQueued() async throws {
        let s = try store(); try s.save(day(today, 1))
        var n = 0
        try await s.sync { _ in n += 1; try s.save(self.day(today, 2)); return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(n, 1); XCTAssertEqual(try s.pendingCount(), 1)
    }
    func testPullIsSavedNotEchoedAndPhoneWins() async throws {
        let s = try store(); try s.save(day(today, 1))
        let enc = { String(decoding: try JSONEncoder().encode($0 as DayLog), as: UTF8.self) }
        let mine = try enc(day(today, 9)), new = try enc(day(earlier, 7))
        var cursors: [Int] = []
        try await s.sync { r in
            cursors.append(r.cursor)
            if r.cursor == 0 {
                try s.save(self.day(today, 3))
                return SyncResponse(changes: [.init(kind: "day", id: today, day: today, json: mine), .init(kind: "day", id: earlier, day: earlier, json: new)], cursor: 5, more: true)
            }
            return SyncResponse(changes: [], cursor: 5)
        }
        XCTAssertEqual(cursors, [0, 5])
        XCTAssertEqual(try s.get(DayLog.self, earlier)?.waterMl, 7)
        XCTAssertEqual(try s.get(DayLog.self, today)?.waterMl, 3)
        XCTAssertEqual(try s.pendingCount(), 0)
        try s.queueAll(); XCTAssertEqual(try s.pendingCount(), 2); XCTAssertNil(s.lastSync)
    }
}

final class TextTests: XCTestCase {
    override func tearDown() { Lang.table = [:]; Lang.isEnglish = false }
    func testPhrases() {
        XCTAssertEqual(L("باقي \(5) من \("س")"), "باقي 5 من س")
        Lang.table = ["باقي %@ من %@": "%@ of %@ left", "ماء": "Water"]; Lang.isEnglish = true
        XCTAssertEqual(L("باقي \(5) من \("100%@")"), "5 of 100%@ left")
        XCTAssertEqual(L("ماء"), "Water"); XCTAssertEqual(tr("اسمي"), "اسمي")
    }
    func testDishArt() throws {
        for (n, k) in [("كبسة دجاج", "kabsa"), ("كبسة لحم", "kabsameat"), ("شوربة عدس", "lentilsoup"), ("موز", "banana"), ("تفاح", "apple"), ("القهوة العربية", "arabiccoffee"),
                       ("رز بسمتي مطبوخ", "rice"), ("سلطة سيزر دجاج", "caesar"), ("فول مدمس", "foul"), ("مندي لحم", "mandimeat"), ("عصير برتقال", "orangejuice"),
                       ("Grilled chicken salad", "salad"), ("Chicken noodle soup", "chickensoup"), ("Bananas, raw", "banana"), ("Cherries, sweet, raw", "cherry"),
                       ("Peanut Butter", "peanutbutter"), ("Milk chocolate with hazelnuts", "chocolate"), ("Rice, white, cooked", "rice")] {
            XCTAssertEqual(DishArt.kind(n), k, n)
        }
        XCTAssertNil(DishArt.kind("Update steamer"))
        // every Arabic food that ships with the app has its own drawing
        let db = CoreTests.db
        let names = try db.curatedNames()
        XCTAssertGreaterThan(names.count, 900)
        let missing = names.filter { DishArt.kind($0) == nil }
        XCTAssertTrue(missing.isEmpty, missing.joined(separator: " | "))
        if let out = ProcessInfo.processInfo.environment["ART_LIST"] {
            try names.map { "\($0)\t\(DishArt.kind($0) ?? "-")" }.joined(separator: "\n").write(toFile: out, atomically: true, encoding: .utf8)
        }
    }
}
