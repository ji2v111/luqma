import SwiftUI
import LuqmaCore

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var showMore = false
    @State private var projection: String?

    var body: some View {
        let s = model.summary()
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    WeekStrip()
                    if model.read(false, { try $0.needsRecalculation() }) { recalc }
                    CaloriesCard(s: s)
                    NutrientPager(s: s)
                    meals(s)
                    habits(s)
                    if model.settings.showFasting { FastingCard() }
                    if model.settings.showGLP1 { GLP1Card() }
                    weight
                    completeButton(s)
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle(dayTitle(model.day))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showMore = true } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("المزيد")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    let n = model.read(0) { try $0.streak() }
                    Label("\(n)", systemImage: "flame.fill").labelStyle(.titleAndIcon).foregroundStyle(n > 0 ? Color.carbs : .secondary)
                        .accessibilityLabel("سلسلة التسجيل \(n) يوم")
                }
            }
            .sheet(isPresented: $showMore) { MoreView() }
            .alert("اكتمل اليوم", isPresented: Binding(get: { projection != nil }, set: { if !$0 { projection = nil } })) { Button("تمام") {} } message: { Text(projection ?? "") }
        }
    }

    private var recalc: some View {
        Card("تغيّر وزنك") {
            Text("تغير وزنك 4.5 كغ أو أكثر من آخر حساب. تبي نحدّث هدف السعرات؟").foregroundStyle(.secondary)
            Button("حدّث الهدف") { model.change("تحدّث هدفك") { try $0.recalculate() } }.buttonStyle(.borderedProminent)
        }
    }

    private func meals(_ s: DaySummary) -> some View {
        Card("الوجبات") {
            ForEach(Array(model.settings.mealNames.enumerated()), id: \.offset) { i, name in
                let e = s.meal(i), t = s.mealTotal(i)
                HStack {
                    NavigationLink { DiaryView(focus: i) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack { Text(name).font(.body.weight(.semibold)); if !e.isEmpty { Text(model.energy(t.calories)).monospacedDigit().foregroundStyle(.secondary) } }
                            Text(e.isEmpty ? "ما سجلت شي" : e.map(\.title).joined(separator: "، ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            if !e.isEmpty { Text("ك \(Fmt.int(t.carbs)) · ب \(Fmt.int(t.protein)) · د \(Fmt.int(t.fat))").font(.footnote).foregroundStyle(.secondary) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button("سجّل") { model.sheet = .logFood(meal: i) }.buttonStyle(.bordered).accessibilityLabel("سجّل \(name)")
                }
                .frame(minHeight: 48)
                Divider()
            }
            NavigationLink("عرض اليوميات كاملة") { DiaryView() }.font(.subheadline.weight(.semibold))
        }
    }

    private func habits(_ s: DaySummary) -> some View {
        Card("عادات صحية") {
            habit("ماء", "drop.fill", .water, "\(Fmt.int(s.log.waterMl)) من \(Fmt.int(model.settings.waterGoalMl)) مل", s.log.waterMl, model.settings.waterGoalMl) { model.sheet = .water }
            Divider()
            let mins = s.exercises.map(\.minutes).reduce(0, +)
            habit("تمرين", "figure.run", .brand, s.exercises.isEmpty ? "ما سجلت تمرين" : "\(s.exercises.count) تمرين · \(Fmt.int(mins)) دقيقة", nil, 0) { model.sheet = .exercise }
            Divider()
            habit("خطوات", "shoeprints.fill", .carbs, "\(s.log.steps) من \(model.settings.stepGoal)" + (s.stepCalories > 0 ? " · +\(model.energy(s.stepCalories))" : ""),
                  Double(s.log.steps), Double(model.settings.stepGoal), nil)
        }
    }
    private func habit(_ t: String, _ icon: String, _ c: Color, _ text: String, _ v: Double?, _ g: Double, _ tap: (() -> Void)?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(c).frame(width: 28)
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text(t).font(.body.weight(.medium)); Spacer(); Text(text).font(.subheadline).monospacedDigit().foregroundStyle(.secondary) }
                if let v { Bar(value: v, goal: g, color: c) }
            }
            if let tap { Button(action: tap) { Image(systemName: "plus.circle.fill").font(.title2).frame(width: 44, height: 44) }.accessibilityLabel("سجّل \(t)") }
        }
    }

    private var weight: some View {
        Card("الوزن", action: ("سجّل", { model.sheet = .weight })) {
            let w = model.read(0) { try $0.weight(on: model.day) }
            HStack(alignment: .firstTextBaseline) {
                Text(model.weight(w)).font(.title2.bold().monospacedDigit())
                Spacer()
                Text("الهدف \(model.weight(model.profile.goalWeightKg))").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func completeButton(_ s: DaySummary) -> some View {
        if s.log.isComplete {
            Button("اليوم مكتمل. إعادة فتحه") { let d = model.day; model.change { try $0.updateLog(d) { $0.isComplete = false } } }.frame(minHeight: 44)
        } else {
            Button { complete() } label: { Text("إكمال اليوم").frame(maxWidth: .infinity, minHeight: 32) }.buttonStyle(.bordered).disabled(s.entries.isEmpty)
        }
    }
    private func complete() {
        let d = model.day
        var w: Double?
        if model.change(nil, { w = try $0.complete(d) }) {
            projection = w.map { "لو كل يوم مثل هاليوم، بيصير وزنك تقريبًا \(model.weight($0)) بعد 5 أسابيع." }
                ?? "انحفظ اليوم. سعراتك المسجلة أقل من 1000، فما نقدر نعطيك توقع. إذا هذا كل أكلك، حاول تاكل كفايتك."
        }
    }
}

struct WeekStrip: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false
    var body: some View {
        let week = Day.week(of: model.day)
        VStack(spacing: 8) {
            HStack {
                Button { model.day = Day.add(model.day, -7) } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }.accessibilityLabel("الأسبوع السابق")
                Spacer()
                Button { picking = true } label: { Label(Day.date(model.day).ar(.dateTime.month(.wide).year()), systemImage: "calendar").font(.subheadline.weight(.semibold)) }
                Spacer()
                Button { model.day = Day.add(model.day, 7) } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 44) }.accessibilityLabel("الأسبوع التالي")
            }
            HStack(spacing: 4) {
                ForEach(week, id: \.self) { d in
                    let on = d == model.day, logged = model.read(false) { !(try $0.store.on(DiaryEntry.self, day: d)).isEmpty }
                    Button { model.day = d } label: {
                        VStack(spacing: 4) {
                            Text(Day.date(d).ar(.dateTime.weekday(.narrow))).font(.caption)
                            Text(Day.date(d).ar(.dateTime.day())).font(.body.weight(.semibold).monospacedDigit())
                            Circle().fill(logged ? (on ? Color.card : .brand) : .clear).frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .foregroundStyle(on ? Color.card : d == Day.key() ? .brand : .primary)
                        .background(on ? Color.brand : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dayTitle(d) + (logged ? "، فيه تسجيل" : "")).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .sheet(isPresented: $picking) {
            NavigationStack {
                DatePicker("التاريخ", selection: Binding(get: { Day.date(model.day) }, set: { model.day = Day.key($0) }), displayedComponents: .date)
                    .datePickerStyle(.graphical).padding()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { picking = false } }
                        ToolbarItem(placement: .cancellationAction) { Button("اليوم") { model.day = Day.key(); picking = false } } }
            }
            .presentationDetents([.medium, .large])
        }
    }
}

struct CaloriesCard: View {
    @Environment(AppModel.self) private var model
    var s: DaySummary
    var body: some View {
        let over = s.remaining < 0
        Card {
            HStack(spacing: 20) {
                ZStack {
                    Ring(value: s.food.calories, goal: s.goal.target.calories, color: .brand, width: 14)
                    VStack(spacing: 0) {
                        Text(model.energy(abs(s.remaining))).font(.system(.title, design: .rounded).bold().monospacedDigit()).minimumScaleFactor(0.5).lineLimit(1)
                            .foregroundStyle(over ? Color.over : .primary)
                        Text(over ? "زيادة" : "باقي").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(22)
                }
                .frame(width: 148, height: 148)
                VStack(alignment: .leading, spacing: 10) {
                    row("الهدف", s.goal.base.calories)
                    row("الأكل", s.food.calories)
                    row("التمرين", s.exerciseCalories)
                    if !model.settings.addExerciseCalories { Text("التمرين ما ينضاف للهدف").font(.caption).foregroundStyle(.secondary) }
                }
            }
            NavigationLink("تفاصيل التغذية") { NutritionView() }.font(.subheadline.weight(.semibold))
        }
        .accessibilityElement(children: .contain)
    }
    private func row(_ t: String, _ v: Double) -> some View {
        HStack { Text(t).foregroundStyle(.secondary); Spacer(); Text(model.energy(v)).font(.body.weight(.semibold).monospacedDigit()) }
    }
}

/// Macros, heart-healthy and carb-conscious cards. Tapping switches between eaten, remaining and percent.
struct NutrientPager: View {
    @Environment(AppModel.self) private var model
    var s: DaySummary
    @AppStorage("macroMode") private var mode = 0
    @State private var page = 0
    private let sets: [(String, [Nutrient])] = [("الماكروز", [.carbs, .protein, .fat]), ("صحة القلب", [.fat, .sodium, .cholesterol]), ("الكارب", [.carbs, .sugar, .fiber])]
    var body: some View {
        Card(sets[page].0, action: (["المأكول", "الباقي", "النسبة"][mode], { mode = (mode + 1) % 3 })) {
            HStack(spacing: 14) { ForEach(sets[page].1) { cell($0) } }
            Picker("العرض", selection: $page) { ForEach(0..<3, id: \.self) { Text(sets[$0].0).tag($0) } }.pickerStyle(.segmented)
        }
    }
    private func cell(_ n: Nutrient) -> some View {
        let net = n == .carbs && model.settings.netCarbs
        let v = net ? s.food.netCarbs : s.food[n], g = s.goal.target[n]
        let text = mode == 0 ? "\(Fmt.int(v)) / \(Fmt.int(g))" : mode == 1 ? "\(Fmt.int(g - v))" : g > 0 ? "\(Fmt.int(v / g * 100))٪" : "0٪"
        return VStack(alignment: .leading, spacing: 6) {
            Text(net ? "صافي الكارب" : n.name).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            Text(text).font(.subheadline.weight(.semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
            Bar(value: v, goal: g, color: n.isLimit && v > g ? .over : n.color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
