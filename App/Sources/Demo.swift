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
        try journal.store.eraseAll(); try journal.reload(); chat.clear()
        if ProcessInfo.processInfo.arguments.contains("-made") { chat.seed(demoTalk()) }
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
    /// A recipe as the coach would send it, without asking any service.
    private func demoTalk() -> [ChatTurn] {
        let ar = !Lang.isEnglish
        var parts: [Portion] = []
        for (n, g) in [("معكرونة", 250.0), ("صدر دجاج", 500), ("حليب كامل الدسم", 600), ("طحين أبيض", 40), ("زبدة", 30), ("بصل", 120)] {
            if let f = foods.search(n, limit: 12).first(where: { $0.gramServingIndex != nil }) { parts.append(Portion(food: f, servingIndex: f.gramServingIndex ?? 0, quantity: g)) }
        }
        var r = Recipe(name: ar ? "مكرونة بشاميل بالدجاج" : "Chicken bechamel pasta", servings: 4, ingredients: parts, steps: ar
            ? ["اسلق المكرونة 8 دقائق وصفّها", "شوّح البصل والدجاج على نار متوسطة 10 دقائق", "ذوّب الزبدة وقلّب الطحين، وصب الحليب تدريجيًا وحرّك 6 دقائق", "رتّب المكرونة والدجاج وغطها بالصلصة", "اخبزها على 200 مئوية 25 دقيقة لين تتحمر"]
            : ["Boil the pasta for 8 minutes and drain", "Cook the onion and chicken over medium heat for 10 minutes", "Melt the butter, stir in the flour, then add the milk slowly and stir for 6 minutes", "Layer the pasta and chicken and cover with the sauce", "Bake at 200 C for 25 minutes until golden"])
        r.about = ar ? "طبقات معكرونة بصلصة حليب خفيفة ودجاج" : "Pasta layers with a light milk sauce and chicken"
        r.kitchen = "مصري"; r.tags = [RecipeTag.main.rawValue, RecipeTag.highProtein.rawValue]; r.minutes = 55; r.by = Ask.chat
        let q = ar ? "ابغى وصفة مكرونة بشاميل خفيفة" : "Write me a light bechamel pasta"
        var a = ChatTurn(user: false, text: ar ? "هذي مكرونة بشاميل أخف بصلصة حليب" : "A lighter bechamel pasta with a milk sauce", q: q)
        a.ai = "Gemini"; a.tokens = 1840; a.made = [r]
        return [ChatTurn(user: true, text: q), a]
    }
    #endif
}
