import SwiftUI
import Charts
import PhotosUI
import LuqmaCore

struct ProgressTab: View {
    @Environment(AppModel.self) private var model
    @State private var offset = 0
    @State private var kind = MeasureKind.weight
    @State private var range = 30
    @State private var logging = false

    var body: some View {
        NavigationStack {
            ScrollView { VStack(spacing: 14) { week; measure; photos }.padding(16) }
                .background(Color.page).navigationTitle("التقدم")
                .sheet(isPresented: $logging) { NavigationStack { MeasureEntryView(kind: kind) } }
        }
    }

    private var week: some View {
        let days = Day.week(of: Day.add(Day.key(), offset * 7))
        let s = model.read([DaySummary]()) { try $0.summaries(days) }
        let logged = s.filter { !$0.entries.isEmpty }, n = Double(max(logged.count, 1))
        let avg = logged.map(\.food).total() * (1 / n), goal = model.journal.goal(on: Day.key()).base
        return Card {
            HStack {
                Button { offset -= 1 } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }.accessibilityLabel("الأسبوع السابق")
                Spacer(); Text(offset == 0 ? "هذا الأسبوع" : "أسبوع \(Day.date(days[0]).ar(.dateTime.day().month()))").font(.headline); Spacer()
                Button { offset += 1 } label: { Image(systemName: "chevron.forward").frame(width: 44, height: 44) }.disabled(offset >= 0).accessibilityLabel("الأسبوع التالي")
            }
            if logged.isEmpty { Text("ما فيه أكل مسجل في هالأسبوع.").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 120) } else {
                Text("المتوسط \(model.energy(avg.calories)) \(model.energyUnit) في \(logged.count) أيام مسجلة").foregroundStyle(.secondary)
                Chart {
                    ForEach(s, id: \.day) { d in
                        BarMark(x: .value("اليوم", Day.date(d.day).ar(.dateTime.weekday(.abbreviated))), y: .value("السعرات", d.food.calories), width: .fixed(22))
                            .foregroundStyle(d.food.calories > d.goal.target.calories * 1.05 ? Color.over : .brand).cornerRadius(6)
                    }
                    RuleMark(y: .value("الهدف", goal.calories)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(.secondary)
                        .annotation(position: .top, alignment: .trailing) { Text("الهدف \(model.energy(goal.calories))").font(.caption).foregroundStyle(.secondary) }
                }
                .frame(height: 190)
                Divider()
                ForEach([Nutrient.carbs, .protein, .fat, .fiber]) { k in
                    VStack(spacing: 6) {
                        HStack { Text(k.name); Spacer(); Text("\(Fmt.int(avg[k])) من \(Fmt.int(goal[k])) غ").monospacedDigit().foregroundStyle(.secondary) }.font(.subheadline)
                        Bar(value: avg[k], goal: goal[k], color: k.color)
                    }
                }
                NavigationLink("التقرير الأسبوعي") { DigestView(days: days) }.font(.subheadline.weight(.semibold))
            }
        }
    }

    private var measure: some View {
        let all = model.read([BodyMeasure]()) { try $0.measures(kind) }
        let from = Day.add(Day.key(), -range), shown = range == 0 ? all : all.filter { $0.date >= from }
        let f: (Double) -> Double = { kind == .weight ? model.weightValue($0) : $0 }
        let unit = kind == .weight ? model.weightUnit : kind.unit
        return Card("القياسات", action: ("إضافة", { logging = true })) {
            HStack {
                Picker("القياس", selection: $kind) { ForEach(MeasureKind.allCases) { Text($0.name).tag($0) } }.pickerStyle(.menu)
                Spacer()
                Picker("المدة", selection: $range) { Text("أسبوع").tag(7); Text("شهر").tag(30); Text("3 أشهر").tag(90); Text("6 أشهر").tag(180); Text("سنة").tag(365); Text("الكل").tag(0) }.pickerStyle(.menu)
            }
            if shown.isEmpty { Text("ما فيه قياسات في هالمدة.").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 100) } else {
                let goal = f(model.profile.goalWeightKg), v = shown.map { f($0.value) } + (kind == .weight ? [goal] : [])
                Chart {
                    ForEach(shown) { m in
                        LineMark(x: .value("التاريخ", Day.date(m.date)), y: .value(kind.name, f(m.value))).foregroundStyle(Color.brand)
                        PointMark(x: .value("التاريخ", Day.date(m.date)), y: .value(kind.name, f(m.value))).foregroundStyle(Color.brand).symbolSize(28)
                    }
                    if kind == .weight { RuleMark(y: .value("الهدف", goal)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(.secondary)
                        .annotation(position: .top, alignment: .leading) { Text("الهدف").font(.caption).foregroundStyle(.secondary) } }
                }
                .chartYScale(domain: (v.min()! - 1)...(v.max()! + 1)).frame(height: 190)
                HStack {
                    stat("البداية", "\(Fmt.num(f(shown.first!.value))) \(unit)"); stat("الحالي", "\(Fmt.num(f(shown.last!.value))) \(unit)")
                    let c = f(shown.last!.value) - f(shown.first!.value); stat("التغير", "\(c > 0 ? "+" : "")\(Fmt.num(c)) \(unit)")
                }
                NavigationLink("كل السجلات") { MeasureList(kind: kind) }.font(.subheadline.weight(.semibold))
            }
        }
    }
    private func stat(_ t: String, _ v: String) -> some View { VStack(spacing: 2) { Text(v).font(.subheadline.weight(.semibold).monospacedDigit()).environment(\.layoutDirection, .rightToLeft); Text(t).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity) }

    @ViewBuilder private var photos: some View {
        let p = model.read([BodyMeasure]()) { try $0.measures(.weight) }.filter { $0.photo != nil }
        if !p.isEmpty {
            Card("صور التقدم") {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { ForEach(p) { m in
                    if let i = model.photo(m.photo!) { VStack { Image(uiImage: i).resizable().scaledToFill().frame(width: 130, height: 170).clipShape(RoundedRectangle(cornerRadius: 14)); Text(model.weight(m.value)).font(.footnote.weight(.semibold)); Text(dayTitle(m.date)).font(.caption).foregroundStyle(.secondary) } }
                } } }
            }
        }
    }
}

struct MeasureList: View {
    @Environment(AppModel.self) private var model
    var kind: MeasureKind
    var body: some View {
        List { ForEach(model.read([BodyMeasure]()) { try $0.measures(kind) }.reversed()) { m in
            LabeledContent(dayTitle(m.date), value: kind == .weight ? model.weight(m.value) : "\(Fmt.num(m.value)) \(kind.unit)")
                .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(m) } } } } }
        .navigationTitle(kind.name)
    }
}

struct MeasureEntryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var kind: MeasureKind
    @State private var value = 0.0
    @State private var date = Date()
    @State private var pick: PhotosPickerItem?
    @State private var image: UIImage?
    var body: some View {
        let kg = kind == .weight ? model.kilograms(value) : value
        Form {
            Picker("القياس", selection: $kind) { ForEach(MeasureKind.allCases) { Text($0.name).tag($0) } }
            NumberField(title: kind.name, value: $value, unit: kind == .weight ? model.weightUnit : kind.unit).id(kind)
            DatePicker("التاريخ", selection: $date, in: ...Date(), displayedComponents: .date)
            if kind == .weight { Section { PhotosPicker(selection: $pick, matching: .images) { Label(image == nil ? "إضافة صورة تقدم" : "تغيير الصورة", systemImage: "photo") }
                if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 220) } } footer: { Text("الصور تبقى في جوالك.") } }
        }
        .navigationTitle("تسجيل قياس").navigationBarTitleDisplayMode(.inline)
        .onAppear { date = min(Day.date(model.day), Date()); load() }
        .onChange(of: kind) { _, _ in load() }
        .onChange(of: pick) { _, p in Task { if let d = try? await p?.loadTransferable(type: Data.self) { image = UIImage(data: d) } } }
        .toolbar { CloseButton(dismiss: dismiss)
            ToolbarItem(placement: .confirmationAction) { Button("حفظ") {
                let k = kind, d = Day.key(date), p = k == .weight ? image.flatMap(model.savePhoto) : nil
                if model.change("انحفظ القياس", { try $0.logMeasure(k, kg, day: d, photo: p) }) { dismiss() }
            }.disabled(kind == .weight ? !(20...400).contains(kg) : kind == .bodyFat ? !(1...75).contains(value) : !(10...300).contains(value)) } }
    }
    private func load() {
        let last = model.read([BodyMeasure]()) { try $0.measures(kind) }.last?.value ?? 0
        value = kind == .weight ? (model.weightValue(last) * 10).rounded() / 10 : last
    }
}

struct DigestView: View {
    @Environment(AppModel.self) private var model
    var days: [String]
    var body: some View {
        let s = model.read([DaySummary]()) { try $0.summaries(days) }.filter { !$0.entries.isEmpty }
        let eaten = s.map(\.food.calories).reduce(0, +), goal = s.map(\.goal.target.calories).reduce(0, +)
        List {
            Section("السعرات في الأيام المسجلة") {
                LabeledContent("المأكول", value: model.energy(eaten)); LabeledContent("الهدف", value: model.energy(goal)); LabeledContent(eaten > goal ? "الزيادة" : "الباقي", value: model.energy(abs(goal - eaten)))
                LabeledContent("حرق التمارين", value: model.energy(s.map(\.exerciseCalories).reduce(0, +)))
            }
            ForEach([Nutrient.calories, .protein, .sugar, .sodium, .fiber]) { n in
                let top = model.read([]) { try $0.topFoods(n, days) }
                if !top.isEmpty { Section("أعلى الأصناف في \(n.name)") { ForEach(top, id: \.name) { t in LabeledContent(t.name, value: "\(Fmt.int(t.amount)) \(n.unit)") } } }
            }
        }
        .navigationTitle("التقرير الأسبوعي").navigationBarTitleDisplayMode(.inline)
    }
}

struct NutritionView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = 0
    @State private var weekly = false
    var body: some View {
        let days = weekly ? Day.last(7, ending: model.day) : [model.day]
        let s = model.read([DaySummary]()) { try $0.summaries(days) }.filter { !weekly || !$0.entries.isEmpty }
        let k = 1 / Double(max(s.count, 1)), food = s.map(\.food).total() * k, goal = s.isEmpty ? model.journal.goal(on: model.day).target : s.map(\.goal.target).total() * k
        List {
            Section { Picker("القسم", selection: $tab) { Text("السعرات").tag(0); Text("العناصر").tag(1); Text("الماكروز").tag(2) }.pickerStyle(.segmented)
                Picker("المدة", selection: $weekly) { Text(dayTitle(model.day)).tag(false); Text("متوسط 7 أيام").tag(true) } }
            switch tab {
            case 0:
                Section {
                    if food.calories > 0 {
                        Chart(Array(model.settings.mealNames.enumerated()), id: \.offset) { i, n in
                            BarMark(x: .value("السعرات", s.map { $0.mealTotal(i).calories }.reduce(0, +) * k), y: .value("الوجبة", n)).foregroundStyle(Color.brand).cornerRadius(5)
                                .annotation(position: .trailing) { Text(model.energy(s.map { $0.mealTotal(i).calories }.reduce(0, +) * k)).font(.caption.monospacedDigit()) }
                        }
                        .chartXAxis(.hidden).frame(height: CGFloat(model.settings.mealNames.count) * 44)
                    }
                    LabeledContent("المجموع", value: model.energy(food.calories)); LabeledContent("الصافي بعد التمرين", value: model.energy(s.map(\.netCalories).reduce(0, +) * k)); LabeledContent("الهدف", value: model.energy(goal.calories))
                }
                top(.calories, days)
            case 1:
                Section { ForEach(Nutrient.allCases.filter { $0 != .calories }) { n in
                    NavigationLink { List { top(n, days) }.navigationTitle(n.name) } label: {
                        VStack(spacing: 6) {
                            HStack { Text(n.name); Spacer(); Text("\(Fmt.int(food[n]))" + (goal[n] > 0 ? " / \(Fmt.int(goal[n]))" : "") + " \(n.unit)").font(.subheadline.monospacedDigit()).foregroundStyle(n.isLimit && food[n] > goal[n] ? Color.over : .secondary) }
                            Bar(value: food[n], goal: goal[n], color: n.isLimit && food[n] > goal[n] ? .over : n.color)
                        }
                    }
                } } footer: { Text("بعض المنتجات ما تذكر كل العناصر، فالمجموع الفعلي قد يكون أعلى.") }
            default:
                Section { MacroLine(n: food)
                    let t = max(food.carbs * 4 + food.protein * 4 + food.fat * 9, 1)
                    ForEach([(Nutrient.carbs, 4.0, model.settings.split.carbs), (.protein, 4, model.settings.split.protein), (.fat, 9, model.settings.split.fat)], id: \.0) { n, c, g in
                        LabeledContent(n.name, value: "\(Fmt.int(food[n] * c / t * 100))٪ · الهدف \(g)٪") } }
                top(.protein, days)
            }
        }
        .navigationTitle("التغذية").navigationBarTitleDisplayMode(.inline)
    }
    @ViewBuilder private func top(_ n: Nutrient, _ days: [String]) -> some View {
        let t = model.read([]) { try $0.topFoods(n, days, limit: 10) }
        if !t.isEmpty { Section("أعلى الأصناف في \(n.name)") { ForEach(t, id: \.name) { LabeledContent($0.name, value: "\(Fmt.int($0.amount)) \(n.unit)") } } }
    }
}
