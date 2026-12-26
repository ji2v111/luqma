import Foundation
import LuqmaCore

extension AppModel {
    /// The one running model, for a Shortcut that wakes the app without a screen.
    static weak var current: AppModel?
    static func launch() throws -> AppModel {
        let m = try AppModel()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") { try m.seedDemo() }
        else if ProcessInfo.processInfo.arguments.contains("-empty") { try m.journal.store.eraseAll(); try m.journal.reload() }
        #endif
        current = m
        return m
    }

    #if DEBUG
    /// Fixed sample data for the UI tests' screenshots. Not compiled into the release build.
    private func seedDemo() throws {
        try journal.store.eraseAll(); try journal.reload()
        var p = Profile()
        p.name = Lang.isEnglish ? "Sara" : "سارة"; p.goals = ["أنزل وزني"]; p.activity = .light; p.heightCm = 172; p.startWeightKg = 84; p.goalWeightKg = 74; p.weeklyKg = -0.5
        let today = Day.key()
        try journal.setUp(p, today: Day.add(today, -28))
        let days: [[(String, Int, Double)]] = [
            [("بيض مسلوق", 0, 2), ("خبز عربي بر", 0, 1), ("كبسة دجاج", 1, 1), ("سلطة خضراء", 1, 1), ("زبادي يوناني", 3, 1), ("شوربة عدس", 2, 1), ("تمر", 3, 3)],
            [("شوفان جاف", 0, 1), ("موز", 0, 1), ("شاورما دجاج", 1, 1), ("قهوة عربية", 3, 2), ("سلمون مطبوخ", 2, 1), ("رز بسمتي مطبوخ", 2, 1)],
            [("فول مدمس", 0, 1), ("تميس", 0, 1), ("كبسة لحم", 1, 1), ("لبن", 1, 1), ("كنافة", 3, 1), ("شيش طاووق", 2, 1)],
        ]
        for back in 0..<16 where back != 9 {
            let d = Day.add(today, -back)
            for (n, meal, q) in days[back % 3] where !(back == 0 && meal == 2) {
                if let f = foods.named(n) { try journal.add([Portion(food: f, quantity: q)], day: d, meal: meal, at: Day.date(d)) }
            }
            try journal.updateLog(d) { $0.waterMl = Double(1000 + back % 4 * 350); $0.steps = 5200 + back * 377 % 4000 }
        }
        for w in 0..<9 { try journal.logMeasure(.weight, 84 - Double(w) * 0.27, day: Day.add(today, -28 + w * 3)) }
        try journal.store.save(ExerciseEntry(date: today, name: "مشي سريع (6.5 كم/س)", isCardio: true, minutes: 30, calories: 160))
        try journal.store.save(Fast(start: Date().addingTimeInterval(-5 * 3600), goalHours: 16))
        var s = journal.settings; s.showFasting = true; try journal.update(settings: s); try journal.retune()
    }
    #endif
}
