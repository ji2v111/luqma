import SwiftUI
import Charts
import PhotosUI
import LuqmaCore

struct ProgressTab: View {
    @Environment(AppModel.self) private var model
    @State private var offset = 0
    @State private var kind = MeasureKind.weight
    @State private var range = 90
    @State private var logging = false
    @State private var reveal = Motion.still
    @State private var touched: Date?
    @State private var viewing: BodyMeasure?

    var body: some View {
        NavigationStack {
            SkyScroll {
                VStack(alignment: .leading, spacing: 14) {
                    TabTitle(L("التقدم"), L("وزنك وسعراتك مع الوقت"))
                    Chips(items: MeasureKind.allCases.map { ($0, $0.name) }, pick: $kind)
                    measure.rise(1)
                    Chips(items: [(7, L("أسبوع")), (30, L("شهر")), (90, L("3 أشهر")), (180, L("6 أشهر")), (365, L("سنة")), (0, L("الكل"))], pick: $range)
                    week.rise(2)
                    photos
                }
                .padding(.top, 6).padding(.bottom, 116)
            }
            .toolbar(.hidden, for: .navigationBar)
            .popup(isPresented: $logging) { NavigationStack { MeasureEntryView(kind: kind) }.presentationCornerRadius(38).feedback() }
            .fullScreenCover(item: $viewing) { m in PhotoPage(m: m).directed() }
            .onAppear { if !reveal { animate(.easeOut(duration: 1.1)) { reveal = true } } }
        }
    }

    // MARK: Measures

    private var measure: some View {
        let all = model.read([BodyMeasure]()) { try $0.measures(kind) }
        let from = Day.add(Day.key(), -range), shown = range == 0 ? all : all.filter { $0.date >= from }
        let f: (Double) -> Double = { kind == .weight ? model.weightValue($0) : $0 }
        let unit = kind == .weight ? model.weightUnit : kind.unit, sun = Color.saffron
        let near = touched.flatMap { t in shown.min { abs(Day.date($0.date).timeIntervalSince(t)) < abs(Day.date($1.date).timeIntervalSince(t)) } } ?? shown.last
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(touched == nil ? L("الحالي") : near.map { dayTitle($0.date) } ?? "").font(.lq(13)).opacity(0.8)
                    HStack(alignment: .firstTextBaseline, spacing: 6) { Text(near.map { Fmt.num(f($0.value)) } ?? "0").font(.lq(44, .bold)).tracking(-1).contentTransition(.numericText()); Text(unit).font(.lq(17, .semi)) }
                }
                Spacer()
                if let a = shown.first, let b = shown.last, a.id != b.id {
                    let c = f(b.value) - f(a.value)
                    Text(abs(c) < 0.05 ? L("ثابت") : c < 0 ? L("نزل \(Fmt.num(-c)) \(unit)") : L("زاد \(Fmt.num(c)) \(unit)")).font(.lq(14, .semi)).foregroundStyle(Color.onSaffron).padding(.horizontal, 14).frame(minHeight: 34).background(sun, in: Capsule())
                }
            }
            if shown.isEmpty { Text(L("ما فيه قياسات في هالمدة")).font(.lq(15)).opacity(0.85).frame(maxWidth: .infinity, minHeight: 130) }
            else {
                let goal = f(model.profile.goalWeightKg), v = shown.map { f($0.value) } + (kind == .weight ? [goal] : []), low = v.min()! - 1, high = v.max()! + 1
                Chart {
                    ForEach(shown) { m in
                        AreaMark(x: .value("", Day.date(m.date)), yStart: .value("", low), yEnd: .value("", f(m.value))).foregroundStyle(LinearGradient(colors: [sun.opacity(0.35), sun.opacity(0)], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                        LineMark(x: .value(L("التاريخ"), Day.date(m.date)), y: .value(kind.name, f(m.value))).foregroundStyle(sun).lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round)).interpolationMethod(.monotone)
                    }
                    if let near { PointMark(x: .value("", Day.date(near.date)), y: .value("", f(near.value))).foregroundStyle(.white).symbolSize(120); PointMark(x: .value("", Day.date(near.date)), y: .value("", f(near.value))).foregroundStyle(sun).symbolSize(48) }
                    if kind == .weight { RuleMark(y: .value(L("الهدف"), goal)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 5])).foregroundStyle(.white.opacity(0.55)) }
                }
                .chartYScale(domain: low...high).chartXScale(range: .plotDimension(startPadding: 14, endPadding: 26)).chartXSelection(value: $touched)
                .chartYAxis(.hidden)
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: Date.FormatStyle.dateTime.day().month(.abbreviated).locale(.app), collisionResolution: .greedy(minimumSpacing: 6)).font(.lq(12)).foregroundStyle(.white.opacity(0.75)) } }
                .frame(height: 180).environment(\.layoutDirection, .leftToRight)
                .mask { GeometryReader { g in Rectangle().frame(width: reveal ? g.size.width : 0) } }
                .sensoryFeedback(.selection, trigger: near?.id)
                if kind == .weight { Text(L("الخط المتقطع هدفك، \(model.weight(model.profile.goalWeightKg))")).font(.lq(13)).opacity(0.8) }
            }
            HStack(spacing: 10) {
                Button { logging = true } label: { HStack(spacing: 8) { Icon("plus", 18); Text(L("سجّل قياس")).lineLimit(1).minimumScaleFactor(0.7) }.padding(.horizontal, 10).font(.lq(15, .semi)).foregroundStyle(Color.forest).frame(maxWidth: .infinity, minHeight: 48).background(.white, in: Capsule()) }.buttonStyle(.press)
                if !all.isEmpty { NavigationLink { MeasureList(kind: kind).covers() } label: { Text(L("كل السجلات")).font(.lq(15, .semi)).frame(maxWidth: .infinity, minHeight: 48).background(.white.opacity(0.16), in: Capsule()) }.buttonStyle(.press) }
            }
        }
        .foregroundStyle(.white).padding(22)
        .background(LinearGradient(colors: [Color.leaf, Color.forest], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .animation(Motion.on ? Motion.spring : nil, value: kind).animation(Motion.on ? Motion.spring : nil, value: range)
    }

    // MARK: Week

    private var week: some View {
        let days = Day.week(of: Day.add(Day.key(), offset * 7))
        let s = model.read([DaySummary]()) { try $0.summaries(days) }
        let logged = s.filter { !$0.entries.isEmpty }, n = Double(max(logged.count, 1))
        let avg = logged.map(\.food).total() * (1 / n), goal = model.journal.goal(on: Day.key()).base
        return VStack(spacing: 14) {
            Card {
                HStack {
                    Button { animate { offset -= 1 } } label: { Icon(Icon.back, 18).frame(width: 44, height: 44) }.buttonStyle(.press).accessibilityLabel(L("الأسبوع السابق"))
                    Spacer(); Text(offset == 0 ? L("هذا الأسبوع") : L("أسبوع \(Day.date(days[0]).ar(.dateTime.day().month()))")).lq(17, .semi); Spacer()
                    Button { animate { offset += 1 } } label: { Icon(Icon.forward, 18).frame(width: 44, height: 44).opacity(offset >= 0 ? 0.25 : 1) }.buttonStyle(.press).disabled(offset >= 0).accessibilityLabel(L("الأسبوع التالي"))
                }
                if logged.isEmpty { Text(L("ما فيه أكل مسجل في هالأسبوع")).lq(15, .regular, .mute).frame(maxWidth: .infinity, minHeight: 130) }
                else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { Text(model.energy(avg.calories)).lq(34, .bold).contentTransition(.numericText()); Text(L("متوسط \(logged.count) أيام مسجلة")).lq(14, .regular, .mute) }
                    WeekBars(days: s, goal: goal.calories)
                }
            }
            if !logged.isEmpty {
                Card(L("متوسط العناصر")) {
                    ForEach([Nutrient.carbs, .protein, .fat, .fiber]) { k in
                        VStack(spacing: 7) {
                            HStack { Text(k.name).lq(15, .medium); Spacer(); Text(L("\(Fmt.int(avg[k])) من \(Fmt.int(goal[k])) \(k.unit)")).lq(14, .regular, .mute) }
                            Bar(value: avg[k], goal: goal[k], color: k.color)
                        }
                    }
                    NavigationLink { DigestView(days: days).covers() } label: { HStack { Text(L("التقرير الأسبوعي")).font(.lq(15, .semi)); Spacer(); Icon(Icon.forward, 15) }.foregroundStyle(Color.brand).frame(minHeight: 40).contentShape(Rectangle()) }.buttonStyle(.press)
                }
            }
        }
    }

    // MARK: Photos

    @ViewBuilder private var photos: some View {
        let p = model.read([BodyMeasure]()) { try $0.measures(.weight) }.filter { $0.photo != nil }
        if !p.isEmpty {
            Heading(L("صور التقدم"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(p) { m in
                        if let i = model.photo(m.photo!) {
                            Button { viewing = m } label: {
                                Image(uiImage: i).resizable().scaledToFill().frame(width: 150, height: 200)
                                    .overlay(alignment: .bottomLeading) { VStack(alignment: .leading, spacing: 0) { Text(model.weight(m.value)).font(.lq(15, .semi)); Text(dayTitle(m.date)).font(.lq(12)) }.foregroundStyle(.white).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)) }
                                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            }
                            .buttonStyle(.press)
                        }
                    }
                }
            }
            .scrollClipDisabled()
        }
    }
}

/// Seven growing bars against a dashed goal line. Days over the goal turn red; today is solid.
struct WeekBars: View {
    @Environment(AppModel.self) private var model
    var days: [DaySummary], goal: Double
    @State private var up = Motion.still
    private let tall: CGFloat = 150
    var body: some View {
        let top = max((days.map(\.food.calories) + [goal]).max() ?? 1, 1) * 1.08
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 9) {
                    ForEach(days, id: \.day) { d in
                        let k = d.food.calories, over = k > d.goal.target.calories * 1.05
                        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(over ? Color.protein : d.day == Day.key() ? .brand : .brand.opacity(0.34))
                            .frame(height: up ? max(k > 0 ? 14 : 5, tall * k / top) : 5).frame(maxWidth: .infinity)
                            .accessibilityElement().accessibilityLabel(dayTitle(d.day)).accessibilityValue("\(model.energy(k)) \(model.energyUnit)")
                    }
                }
                Line().stroke(Color.mute, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])).frame(height: 1).offset(y: -tall * goal / top)
                    .overlay(alignment: .topTrailing) { Text(L("الهدف \(model.energy(goal))")).lq(12, .medium, .mute).padding(.horizontal, 6).background(Color.card.opacity(0.85), in: Capsule()).offset(y: -tall * goal / top - 20) }
            }
            .frame(height: tall, alignment: .bottom)
            HStack(spacing: 9) { ForEach(days, id: \.day) { d in Text(Day.date(d.day).ar(.dateTime.weekday(.narrow))).lq(13, d.day == Day.key() ? .bold : .regular, d.day == Day.key() ? .ink : .mute).frame(maxWidth: .infinity) } }.accessibilityHidden(true)
        }
        .padding(.top, 14).onAppear { if !up { animate(.spring(response: 0.7, dampingFraction: 0.75).delay(0.1)) { up = true } } }
        .animation(Motion.on ? Motion.bouncy : nil, value: days.first?.day)
    }
    struct Line: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } } }
}

struct PhotoPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var m: BodyMeasure
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if let i = m.photo.flatMap(model.photo) { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity) }
            Button { dismiss() } label: { Icon("x", 20).foregroundStyle(.white).frame(width: 44, height: 44).background(.white.opacity(0.18), in: Circle()) }.padding(18).accessibilityLabel(L("إغلاق"))
            LookButtons().environment(\.colorScheme, .dark).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .topTrailing).padding(18)
            VStack { Spacer(); Text(model.weight(m.value) + L("، ") + dayTitle(m.date)).font(.lq(16, .semi)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.bottom, 20) }
        }
    }
}

struct MeasureList: View {
    @Environment(AppModel.self) private var model
    var kind: MeasureKind
    var body: some View {
        LQForm {
            ForEach(model.read([BodyMeasure]()) { try $0.measures(kind) }.reversed()) { m in
                LabeledContent(dayTitle(m.date), value: kind == .weight ? model.weight(m.value) : "\(Fmt.num(m.value)) \(kind.unit)")
                    .swipeActions { Button(L("حذف"), role: .destructive) { model.change { try $0.store.delete(m) } } }
            }
        }
        .titled(kind.name).navigationBarTitleDisplayMode(.inline)
    }
}

struct MeasureEntryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var kind: MeasureKind
    @State private var value = 70.0
    @State private var date = Date()
    @State private var pick: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var told: MediaVerdict?
    private var limits: ClosedRange<Double> {
        switch kind { case .weight: model.weightValue(20).rounded(.up)...model.weightValue(400).rounded(.down); case .bodyFat: 1...75; default: 10...300 }
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Chips(items: MeasureKind.allCases.map { ($0, $0.name) }, pick: $kind)
                RulerField(value: $value, range: limits, step: 0.1, unit: kind == .weight ? model.weightUnit : kind.unit, label: kind.name, size: 92).id(kind).padding(.vertical, 22).padding(.horizontal, -18)
                DatePicker(L("التاريخ"), selection: $date, in: ...Date(), displayedComponents: .date).font(.lq(16, .semi)).card(14)
                if kind == .weight {
                    VStack(alignment: .leading, spacing: 12) {
                        if let image { Image(uiImage: image).resizable().scaledToFill().frame(maxWidth: .infinity).frame(height: 240).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)) }
                        HStack(spacing: 9) {
                            PhotosPicker(selection: $pick, matching: .images) { TileLabel(icon: "image", text: image == nil ? L("إضافة صورة تقدم") : L("تغيير الصورة")) }.buttonStyle(.press)
                            PasteTile { p in
                                switch p {
                                case .image(let i): Task { await use(Media.check(i)) }
                                case .text: animate { told = MediaCheck.verdict("paste-text") }
                                case .problem(let v): animate { told = v }
                                }
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        if let told { VerdictCard(v: told) }
                        Text(L("الصور تبقى في جوالك")).lq(13, .regular, .mute)
                    }
                    .card()
                }
            }
            .padding(18)
        }
        .background(Color.page).titled(L("تسجيل قياس"), draft: true).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
        .onAppear { date = min(Day.date(model.day), Date()); load() }
        .onChange(of: kind) { _, _ in load() }
        .onChange(of: pick) { _, p in guard let p else { return }; pick = nil; Task { await use(Media.check(p)) } }
        .safeAreaInset(edge: .bottom) {
            Button(L("حفظ")) {
                let k = kind, v = k == .weight ? model.kilograms(value) : value, d = Day.key(date), p = k == .weight ? image.flatMap(model.savePhoto) : nil
                if model.change(L("انحفظ القياس"), { try $0.logMeasure(k, v, day: d, photo: p) }) { dismiss() }
            }
            .buttonStyle(.primary).padding(.horizontal, 18).padding(.bottom, 8)
        }
    }
    private func use(_ o: Media.Opened) async { animate { told = o.verdict; if let i = o.image { image = i } } }
    private func load() {
        let last = model.read([BodyMeasure]()) { try $0.measures(kind) }.last?.value
        value = kind == .weight ? (model.weightValue(last ?? model.profile.startWeightKg) * 10).rounded() / 10 : last ?? (kind == .bodyFat ? 25 : 80)
    }
}

struct DigestView: View {
    @Environment(AppModel.self) private var model
    var days: [String]
    var body: some View {
        let s = model.read([DaySummary]()) { try $0.summaries(days) }.filter { !$0.entries.isEmpty }
        let eaten = s.map(\.food.calories).reduce(0, +), goal = s.map(\.goal.target.calories).reduce(0, +)
        LQForm {
            Section(L("السعرات في الأيام المسجلة")) {
                LabeledContent(L("المأكول"), value: model.energy(eaten)); LabeledContent(L("الهدف"), value: model.energy(goal)); LabeledContent(eaten > goal ? L("الزيادة") : L("الباقي"), value: model.energy(abs(goal - eaten)))
                LabeledContent(L("حرق التمارين"), value: model.energy(s.map(\.exerciseCalories).reduce(0, +)))
            }
            ForEach([Nutrient.calories, .protein, .sugar, .sodium, .fiber]) { TopFoods(n: $0, days: days, limit: 5) }
        }
        .titled(L("التقرير الأسبوعي")).navigationBarTitleDisplayMode(.inline)
    }
}
struct TopFoods: View {
    @Environment(AppModel.self) private var model
    var n: Nutrient, days: [String], limit = 10
    var body: some View {
        let t = model.read([]) { try $0.topFoods(n, days, limit: limit) }, top = max(t.first?.amount ?? 1, 0.001)
        if !t.isEmpty {
            Section(L("أعلى الأصناف في \(n.name)")) {
                ForEach(t, id: \.name) { x in
                    VStack(spacing: 7) {
                        HStack { Text(x.name).font(.lq(15, .medium)); Spacer(); Text("\(Fmt.big(x.amount)) \(n.unit)").lq(14, .regular, .mute) }
                        Bar(value: x.amount, goal: top, color: n.color, height: 5)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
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
        LQForm {
            Section {
                Picker(L("القسم"), selection: $tab) { Text(L("السعرات")).tag(0); Text(L("العناصر")).tag(1); Text(L("الماكروز")).tag(2) }.pickerStyle(.segmented)
                Picker(L("المدة"), selection: $weekly) { Text(dayTitle(model.day)).tag(false); Text(L("متوسط 7 أيام")).tag(true) }
            }
            switch tab {
            case 0:
                Section {
                    if food.calories > 0 {
                        ForEach(Array(model.settings.mealNames.indices), id: \.self) { i in
                            let v = s.map { $0.mealTotal(i).calories }.reduce(0, +) * k
                            VStack(spacing: 7) {
                                HStack { Text(model.mealName(i)).font(.lq(15, .medium)); Spacer(); Text(model.energy(v)).font(.lq(15, .semi)); Text("\(Fmt.int(v / food.calories * 100))%").lq(13, .regular, .mute).frame(width: 44, alignment: .trailing) }
                                Bar(value: v, goal: food.calories, color: [Color.carbs, .brand, .protein, .fat, .water, .mute][min(i, 5)])
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    LabeledContent(L("المجموع"), value: model.energy(food.calories)); LabeledContent(L("الصافي بعد التمرين"), value: model.energy(s.map(\.netCalories).reduce(0, +) * k)); LabeledContent(L("الهدف"), value: model.energy(goal.calories))
                }
                TopFoods(n: .calories, days: days)
            case 1:
                Section {
                    ForEach(Nutrient.allCases.filter { $0 != .calories }) { n in
                        NavigationLink { LQForm { TopFoods(n: n, days: days) }.titled(n.name) } label: {
                            VStack(spacing: 7) {
                                let bad = n.isLimit && goal[n] > 0 && food[n] > goal[n]
                                HStack { Text(n.name).font(.lq(15, .medium)); Spacer(); Text("\(Fmt.int(food[n]))" + (goal[n] > 0 ? " / \(Fmt.int(goal[n]))" : "") + " \(n.unit)").lq(14, .regular, bad ? .over : .mute) }
                                Bar(value: food[n], goal: goal[n], color: bad ? .over : n.color)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                } footer: { Text(L("بعض المنتجات ما تذكر كل العناصر، فالمجموع الفعلي قد يكون أعلى")).font(.lq(13)) }
            default:
                Section {
                    MacroLine(n: food).padding(.vertical, 8)
                    let t = max(food.carbs * 4 + food.protein * 4 + food.fat * 9, 1)
                    ForEach([(Nutrient.carbs, 4.0, model.settings.split.carbs), (.protein, 4, model.settings.split.protein), (.fat, 9, model.settings.split.fat)], id: \.0) { n, c, g in
                        LabeledContent(n.name, value: "\(Fmt.int(food[n] * c / t * 100))%" + L("، ") + L("الهدف \(g)%"))
                    }
                }
                TopFoods(n: .protein, days: days)
            }
        }
        .titled(L("التغذية")).navigationBarTitleDisplayMode(.inline)
    }
}
