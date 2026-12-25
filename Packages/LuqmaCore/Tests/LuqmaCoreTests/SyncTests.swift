import XCTest
@testable import LuqmaCore

final class SyncTests: XCTestCase {
    private func store() throws -> Store { try Store(path: ":memory:") }
    private func day(_ d: String, _ w: Double) -> DayLog { var x = DayLog(day: d); x.waterMl = w; return x }

    func testOfflineKeepsQueueThenSends() async throws {
        let s = try store()
        try s.save(day("2026-12-25", 250)); try s.save(day("2026-12-25", 500)); try s.save(day("2026-12-24", 100))
        XCTAssertEqual(try s.pendingCount(), 2)
        do { try await s.sync { _ in throw URLError(.notConnectedToInternet) }; XCTFail() } catch {}
        XCTAssertEqual(try s.pendingCount(), 2); XCTAssertNil(s.lastSync)
        var got: [SyncItem] = []
        try await s.sync(batch: 1) { got += $0.changes; return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(got.map(\.id).sorted(), ["2026-12-24", "2026-12-25"])
        XCTAssertTrue(got.contains { $0.json?.contains("500") == true })
        XCTAssertEqual(try s.pendingCount(), 0); XCTAssertNotNil(s.lastSync)
    }
    func testDeleteIsSent() async throws {
        let s = try store(); let d = day("2026-12-25", 1); try s.save(d); try s.delete(d)
        var got: [SyncItem] = []
        try await s.sync { got += $0.changes; return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(got, [SyncItem(kind: "day", id: "2026-12-25")])
    }
    func testEditDuringRequestStaysQueued() async throws {
        let s = try store(); try s.save(day("2026-12-25", 1))
        var n = 0
        try await s.sync { _ in n += 1; try s.save(self.day("2026-12-25", 2)); return SyncResponse(changes: [], cursor: 0) }
        XCTAssertEqual(n, 1); XCTAssertEqual(try s.pendingCount(), 1)
    }
    func testPullIsSavedNotEchoedAndPhoneWins() async throws {
        let s = try store(); try s.save(day("2026-12-25", 1))
        let enc = { String(decoding: try JSONEncoder().encode($0 as DayLog), as: UTF8.self) }
        let mine = try enc(day("2026-12-25", 9)), new = try enc(day("2026-12-20", 7))
        var cursors: [Int] = []
        try await s.sync { r in
            cursors.append(r.cursor)
            if r.cursor == 0 {
                try s.save(self.day("2026-12-25", 3))
                return SyncResponse(changes: [.init(kind: "day", id: "2026-12-25", day: "2026-12-25", json: mine), .init(kind: "day", id: "2026-12-20", day: "2026-12-20", json: new)], cursor: 5, more: true)
            }
            return SyncResponse(changes: [], cursor: 5)
        }
        XCTAssertEqual(cursors, [0, 5])
        XCTAssertEqual(try s.get(DayLog.self, "2026-12-20")?.waterMl, 7)
        XCTAssertEqual(try s.get(DayLog.self, "2026-12-25")?.waterMl, 3)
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
    func testDishArt() {
        for (n, k) in [("كبسة دجاج", "kabsa"), ("شوربة عدس", "soup"), ("موز", "fruit"), ("بيض مسلوق", "eggs"), ("القهوة العربية", "drink"),
                       ("صدر دجاج مشوي", "chicken"), ("Grilled chicken salad", "chicken"), ("تمر", "dates"), ("رز بسمتي مطبوخ", "rice"), ("سلطة خضراء", "salad")] {
            XCTAssertEqual(DishArt.kind(n), k, n)
        }
        XCTAssertNil(DishArt.kind("زيت زيتون")); XCTAssertNil(DishArt.kind("Update steamer"))
    }
}
