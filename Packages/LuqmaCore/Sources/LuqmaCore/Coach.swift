import Foundation

public struct Insight: Identifiable, Hashable, Sendable {
    public enum Tone: Sendable { case good, warn, info }
    public var id: String { title }
    public var tone: Tone, title: String, body: String
}

/// Offline advice worked out from the diary. It states numbers from the user's own data and one next step.
public enum Coach {
    public static func week(_ j: Journal, ending day: String = Day.key()) throws -> [Insight] {
        let days = Day.last(7, ending: day)
        let logged = try j.summaries(days).filter { !$0.entries.isEmpty }
        guard logged.count >= 2 else {
            return [Insight(tone: .info, title: L("نحتاج بيانات أكثر"), body: L("سجّل أكلك يومين على الأقل هذا الأسبوع ويطلع لك التحليل"))]
        }
        let n = Double(logged.count)
        let avg = logged.map(\.food).total() * (1 / n), goal = logged.map(\.goal.target).total() * (1 / n)
        var out: [Insight] = []

        let diff = avg.calories - goal.calories
        if abs(diff) <= goal.calories * 0.07 {
            out.append(Insight(tone: .good, title: L("سعراتك قريبة من هدفك"), body: L("متوسطك \(Fmt.big(avg.calories)) سعرة، وهدفك \(Fmt.big(goal.calories))")))
        } else {
            let top = try j.topFoods(.calories, days, limit: 1).first
            out.append(Insight(tone: .warn, title: diff > 0 ? L("فوق هدف السعرات") : L("تحت هدف السعرات"),
                               body: sentences(diff > 0 ? L("متوسطك \(Fmt.big(avg.calories)) سعرة، أعلى من هدفك بـ\(Fmt.big(diff))") : L("متوسطك \(Fmt.big(avg.calories)) سعرة، أقل من هدفك بـ\(Fmt.big(-diff))"),
                                               diff > 0 ? top.map { L("أكبر مصدر هو \($0.name) (\(Fmt.big($0.amount)) سعرة بالأسبوع)") } ?? "" : L("الأكل القليل جدًا يصعّب الاستمرار، زد وجبة خفيفة"))))
        }
        if avg.protein < goal.protein * 0.85 {
            out.append(Insight(tone: .warn, title: L("بروتينك ناقص"), body: L("متوسطك \(Fmt.int(avg.protein))غ من \(Fmt.int(goal.protein))غ. 120غ صدر دجاج تعطيك حوالي 37غ")))
        } else {
            out.append(Insight(tone: .good, title: L("بروتينك ممتاز"), body: L("متوسطك \(Fmt.int(avg.protein))غ يوميًا")))
        }
        if avg[.fiber] < goal[.fiber] * 0.7 {
            out.append(Insight(tone: .warn, title: L("أليافك قليلة"), body: L("متوسطك \(Fmt.int(avg[.fiber]))غ من \(Fmt.int(goal[.fiber]))غ. زد العدس والخضار وخبز البر")))
        }
        if avg[.sodium] > goal[.sodium] {
            let top = try j.topFoods(.sodium, days, limit: 1).first
            out.append(Insight(tone: .warn, title: L("صوديوم مرتفع"), body: sentences(L("متوسطك \(Fmt.int(avg[.sodium])) ملغ"), top.map { L("أكثره من \($0.name)") } ?? "")))
        }
        let water = logged.map(\.log.waterMl).reduce(0, +) / n
        if water < j.settings.waterGoalMl * 0.7 {
            out.append(Insight(tone: .info, title: L("اشرب ماء أكثر"), body: L("متوسطك \(Fmt.int(water)) مل من \(Fmt.int(j.settings.waterGoalMl)) مل")))
        }
        let w = try j.measures(.weight).filter { $0.date >= Day.add(day, -28) && $0.date <= day }
        if let a = w.first, let b = w.last, a.date != b.date {
            let span = Double(Day.calendar.dateComponents([.day], from: Day.date(a.date), to: Day.date(b.date)).day ?? 7)
            if span >= 7 {
                let rate = (b.value - a.value) / span * 7, want = j.profile.weeklyKg
                let ok = abs(rate - want) <= 0.25
                out.append(Insight(tone: ok ? .good : .info, title: ok ? L("وزنك ماشي حسب الخطة") : L("وزنك يتغير بغير المعدل المطلوب"),
                                   body: L("معدلك \(Fmt.num(rate, 2)) كغ بالأسبوع، والمطلوب \(Fmt.num(want, 2))")))
            }
        }
        if logged.count < 6 {
            out.append(Insight(tone: .info, title: L("سجّلت \(logged.count) من 7 أيام"), body: L("كل ما زادت أيام التسجيل صار المتوسط أدق")))
        }
        return out
    }

    /// Sent to Claude with a question, only when the user has saved a key.
    public static func context(_ j: Journal, today: String = Day.key()) throws -> String {
        let p = j.profile, s = try j.summary(today), a = try j.averages(Day.last(7, ending: today))
        func line(_ n: Nutrients) -> String { "\(Fmt.int(n.calories)) سعرة، بروتين \(Fmt.int(n.protein))غ، كارب \(Fmt.int(n.carbs))غ، دهون \(Fmt.int(n.fat))غ، ألياف \(Fmt.int(n[.fiber]))غ، صوديوم \(Fmt.int(n[.sodium]))ملغ" }
        return """
        الجنس: \(p.sex == .male ? "ذكر" : "أنثى")، العمر: \(GoalMath.age(birth: p.birth))، الطول: \(Fmt.num(p.heightCm)) سم، الوزن: \(Fmt.num(try j.weight())) كغ، الوزن المستهدف: \(Fmt.num(p.goalWeightKg)) كغ، المعدل المطلوب: \(Fmt.num(p.weeklyKg, 2)) كغ أسبوعيًا.
        هدف اليوم: \(line(s.goal.target)).
        أكل اليوم: \(line(s.food)). الأصناف: \(s.entries.map(\.title).joined(separator: "، ")).
        متوسط آخر 7 أيام (\(a.logged) أيام مسجلة): \(line(a.average)).
        """
    }
}
