import SwiftUI
import LuqmaCore

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var showMore = false
    @State private var finished: Finish?
    @State private var path: [Page] = []
    enum Page: Hashable { case diary(Int?), nutrition }
    struct Finish: Identifiable { let id = 0; var weight: Double? }

    var body: some View {
        let s = model.summary()
        NavigationStack(path: $path) {
            SkyScroll {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    WeekStrip().padding(.vertical, 14).padding(.horizontal, -18)
                    Button { path.append(.nutrition) } label: { hero(s) }.buttonStyle(Press(scale: 0.98)).rise(1)
                    VStack(alignment: .leading, spacing: 12) {
                        if model.read(false, { try $0.needsRecalculation() }) { recalc }
                        PhotoJobs()
                        NutrientPager(s: s).rise(2)
                        if model.day == Day.key() { CoachCard().rise(2) }
                        Heading(L("وجباتك"), link: (L("اليوميات"), { path.append(.diary(nil)) }))
                        meals(s).rise(3)
                        Heading(L("عاداتك"))
                        habits(s).rise(4)
                        if model.settings.showFasting || model.read(nil, { try $0.activeFast() }) != nil { FastingCard() }
                        if model.settings.showGLP1 { GLP1Card() }
                        weight
                        completeButton(s)
                    }
                    .padding(.top, 16)
                }
                .padding(.top, 6).padding(.bottom, 116)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Page.self) { p in
                Group { switch p { case .diary(let i): DiaryView(focus: i); case .nutrition: NutritionView() } }.covers()
            }
            .popup(isPresented: $showMore) { MoreView() }
            .popup(item: $finished) { f in FinishView(weight: f.weight) }
        }
    }

    private var greeting: String {
        guard model.day == Day.key() else { return dayTitle(model.day) }
        switch Calendar.current.component(.hour, from: Date()) { case 4..<12: return L("صباح الخير"); case 12..<17: return L("نهارك سعيد"); default: return L("مساء الخير") }
    }
    private var header: some View {
        let n = model.read(0) { try $0.streak() }
        return VStack(spacing: 10) {
          HStack(spacing: 8) {
            Button { showMore = true } label: { Icon("user", 22).frame(width: 44, height: 44).glass(Circle()) }.buttonStyle(.press).accessibilityLabel(L("المزيد"))
            CloudButton()
            HStack(spacing: 5) { Icon("flame", 19).foregroundStyle(Color.flame); Text("\(n)").lq(15, .bold).contentTransition(.numericText()) }
                .padding(.horizontal, 12).frame(height: 44).glass(Capsule()).accessibilityElement(children: .ignore).accessibilityLabel(L("سلسلة التسجيل \(n) يوم"))
            Spacer(minLength: 4)
            LookButtons()
          }
          HStack(alignment: .firstTextBaseline) {
            Text(greeting).lq(25, .bold).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Text(Day.date(model.day).ar(.dateTime.weekday(.wide).day().month(.wide))).lq(13, .medium).opacity(0.8)
          }
          .lineLimit(1).minimumScaleFactor(0.6)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func hero(_ s: DaySummary) -> some View {
        let over = s.remaining < 0
        return VStack(spacing: 14) {
            Orb(eaten: s.food.calories, goal: s.goal.target.calories, number: model.energy(abs(s.remaining)), value: s.remaining,
                caption: over ? L("\(model.energyUnit) زيادة") : L("\(model.energyUnit) باقية"))
            HStack(spacing: 26) {
                figure(L("الهدف"), model.energy(s.goal.base.calories)); figure(L("الأكل"), model.energy(s.food.calories))
                figure(L("التمرين"), (model.settings.addExerciseCalories ? "\u{200E}+" : "") + model.energy(s.exerciseCalories))
            }
        }
        .frame(maxWidth: .infinity)
    }
    private func figure(_ t: String, _ v: String) -> some View {
        VStack(spacing: 1) { Text(v).lq(16, .semi).contentTransition(.numericText()).environment(\.layoutDirection, .leftToRight); Text(t).lq(13).opacity(0.75) }.accessibilityElement(children: .combine)
    }

    private var recalc: some View {
        Card(L("تغيّر وزنك")) {
            Text(L("تغير وزنك 4.5 كغ أو أكثر من آخر حساب. تبي نحدّث هدف السعرات؟")).lq(15, .regular, .mute)
            Button(L("حدّث الهدف")) { model.change(L("تحدّث هدفك")) { try $0.recalculate() } }.buttonStyle(Pill())
        }
    }

    private func meals(_ s: DaySummary) -> some View {
        VStack(spacing: 0) {
            ForEach(model.settings.mealNames.indices, id: \.self) { i in
                let e = s.meal(i), t = s.mealTotal(i), name = model.mealName(i)
                HStack(spacing: 12) {
                    Button { path.append(.diary(i)) } label: {
                        HStack(spacing: 12) {
                            Plate(e.filter { $0.portion != nil }.max { $0.nutrients.calories < $1.nutrients.calories }?.portion?.food, 62)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 8) { Text(name).lq(16, .semi, .ink); if !e.isEmpty { Text(model.energy(t.calories)).lq(15, .regular, .mute).contentTransition(.numericText()) } }
                                Text(e.isEmpty ? empty(s, i) : e.map(\.title).joined(separator: L("، "))).lq(13, .regular, .mute).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(Press(scale: 0.98))
                    Button { model.sheet = .logFood(meal: i) } label: { Round("plus") }.buttonStyle(Press(scale: 0.86)).accessibilityLabel(L("سجّل \(name)"))
                }
                .padding(.vertical, 9)
            }
        }
        .card(8, radius: 28).padding(.horizontal, 0)
        .animation(Motion.on ? Motion.spring : nil, value: s.entries.count)
    }
    private func empty(_ s: DaySummary, _ i: Int) -> String {
        model.day == Day.key() && i == model.mealNow && s.remaining > 0 ? L("باقي لك \(model.energy(s.remaining)) \(model.energyUnit)") : L("ما سجلت شي")
    }

    private func habits(_ s: DaySummary) -> some View {
        let mins = s.exercises.map(\.minutes).reduce(0, +)
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                WaterTile(ml: s.log.waterMl).gridCellColumns(1)
                VStack(spacing: 12) {
                    tile(L("الخطوات"), "sneaker-move", .carbs, Fmt.big(Double(s.log.steps)), nil) {
                        Bar(value: Double(s.log.steps), goal: Double(model.settings.stepGoal), color: .carbs)
                    }
                    Button { model.sheet = .exercise } label: {
                        tile(L("التمرين"), "person-simple-run", .protein, Fmt.int(mins), L("دقيقة")) {
                            Text(s.exercises.last.map { "\(tr($0.name))" + ($0.isCardio ? L("، ") + model.energy($0.calories) : "") } ?? L("سجّل تمرين")).lq(13, .regular, .mute).lineLimit(1)
                        }
                    }
                    .buttonStyle(.press)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private func tile(_ t: String, _ icon: String, _ c: Color, _ v: String, _ unit: String?, @ViewBuilder _ foot: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text(t).lq(15, .semi, .ink); Spacer(); Icon(icon, 21).foregroundStyle(c) }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 5) { Text(v).lq(24, .bold, .ink).contentTransition(.numericText()); if let unit { Text(unit).lq(13, .semi, .ink) } }.lineLimit(1).minimumScaleFactor(0.6)
            foot()
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).frame(height: 121).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var weight: some View {
        let w = model.read(0) { try $0.weight(on: model.day) }
        return Button { model.sheet = .weight } label: {
            HStack(spacing: 14) {
                Round("scales", 48)
                VStack(alignment: .leading, spacing: 1) { Text(L("الوزن")).lq(15, .semi, .ink); Text(L("الهدف \(model.weight(model.profile.goalWeightKg))")).lq(13, .regular, .mute) }
                Spacer()
                Text(model.weight(w)).lq(20, .bold, .ink).contentTransition(.numericText())
            }
            .card(16)
        }
        .buttonStyle(.press).accessibilityLabel(L("سجّل الوزن")).accessibilityValue(model.weight(w))
    }

    @ViewBuilder private func completeButton(_ s: DaySummary) -> some View {
        let d = model.day
        if s.log.isComplete {
            Button(L("اليوم مكتمل. إعادة فتحه")) { model.change { try $0.updateLog(d) { $0.isComplete = false } } }.buttonStyle(.soft)
        } else {
            Button(L("إكمال اليوم")) { var w: Double?; if model.change(nil, { w = try $0.complete(d) }) { finished = Finish(weight: w) } }.buttonStyle(.soft).disabled(s.entries.isEmpty)
        }
    }
}

struct FinishView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var weight: Double?
    @State private var pop = Motion.still
    var body: some View {
        VStack(spacing: 16) {
            Round("check", 92, fill: .brand, tint: .onBrand).scaleEffect(pop ? 1 : 0.4).opacity(pop ? 1 : 0)
                .background { Circle().stroke(Color.brand.opacity(pop ? 0 : 0.7), lineWidth: 5).scaleEffect(pop ? 2.1 : 0.8) }
            Text(L("اكتمل يومك")).lq(26, .bold)
            Text(weight.map { L("لو كل يوم مثل هاليوم، بيصير وزنك تقريبًا \(model.weight($0)) بعد 5 أسابيع") }
                 ?? L("انحفظ اليوم. سعراتك المسجلة أقل من 1000، فما نقدر نعطيك توقع. إذا هذا كل أكلك، حاول تاكل كفايتك")).lq(16, .regular, .mute).multilineTextAlignment(.center)
            Button(L("تمام")) { dismiss() }.buttonStyle(.primary).padding(.top, 8)
        }
        .padding(28).presentationDetents([.height(430)]).presentationCornerRadius(38).presentationBackground(Color.page)
        .onAppear { animate(.spring(response: 0.6, dampingFraction: 0.55).delay(0.15)) { pop = true } }.sensoryFeedback(.success, trigger: pop)
    }
}

/// Weeks you can swipe between; each day shows how full its goal is.
struct WeekStrip: View {
    @Environment(AppModel.self) private var model
    @State private var page: Int? = 0
    @State private var picking = false
    private func offset(_ d: String) -> Int {
        let a = Day.date(Day.week(of: Day.key())[0]), b = Day.date(Day.week(of: d)[0])
        return Int((b.timeIntervalSince(a) / 604_800).rounded())
    }
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(-104...8, id: \.self) { w in
                    HStack(spacing: 4) { ForEach(Day.week(of: Day.add(Day.key(), w * 7)), id: \.self) { day($0) } }.padding(.horizontal, 18).containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging).scrollPosition(id: $page).frame(height: 84).dynamicTypeSize(...DynamicTypeSize.large)
        .onAppear { page = offset(model.day) }
        .onChange(of: model.day) { _, d in animate { page = offset(d) } }
        .sensoryFeedback(.selection, trigger: model.day)
        .popup(isPresented: $picking) { DayPicker(title: L("اختر يوم"), day: Day.date(model.day)) { model.day = Day.key($0) } }
    }
    private func day(_ d: String) -> some View {
        let on = d == model.day, today = Day.key()
        let f = d > today ? 0 : model.read(0.0) { j in let g = j.goal(on: d).base.calories; return try j.store.on(DiaryEntry.self, day: d).map(\.nutrients.calories).reduce(0, +) / max(g, 1) }
        return Button { animate { model.day = d } } label: {
            VStack(spacing: 6) {
                Text(Day.date(d).ar(.dateTime.weekday(.narrow))).lq(13, on ? .semi : .regular).opacity(on ? 1 : 0.75)
                ZStack {
                    Circle().stroke(Color.ink.opacity(0.14), lineWidth: 3)
                    Circle().trim(from: 0, to: min(f, 1)).stroke(f > 1.05 ? Color.over : .brand, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(Day.date(d).ar(.dateTime.day())).lq(13, .semi).foregroundStyle(d == today && !on ? Color.brand : .ink)
                }
                .frame(width: 34, height: 34)
            }
            .padding(.vertical, 9).frame(maxWidth: .infinity)
            .background { if on { RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.card).shadow(color: .black.opacity(0.07), radius: 9, y: 6) } }
        }
        .buttonStyle(.press).accessibilityLabel(dayTitle(d)).accessibilityValue(f > 0 ? L("مسجل \(Int(f * 100))% من الهدف") : "").accessibilityAddTraits(on ? .isSelected : [])
        .contextMenu { Button(L("اختر يوم")) { picking = true }; Button(L("ارجع لليوم")) { model.day = today } }
    }
}

struct DayPicker: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    @State var day: Date
    var done: (Date) -> Void
    var body: some View {
        VStack(spacing: 12) {
            Text(title).lq(18, .semi)
            DatePicker(title, selection: $day, displayedComponents: .date).datePickerStyle(.graphical).labelsHidden()
            Button(L("تم")) { done(day); dismiss() }.buttonStyle(.primary)
        }
        .padding(20).presentationDetents([.height(560)]).presentationCornerRadius(38).presentationBackground(Color.page)
    }
}

/// Macros, heart-healthy and carb-conscious sets. Swipe for the next set; tap for eaten, remaining or percent.
struct NutrientPager: View {
    @Environment(AppModel.self) private var model
    var s: DaySummary
    @AppStorage("macroMode") private var mode = 0
    @State private var page: Int? = 0
    private let sets: [[Nutrient]] = [[.carbs, .protein, .fat], [.sodium, .cholesterol, .saturatedFat], [.carbs, .sugar, .fiber]]
    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { i in
                        HStack(spacing: 16) { ForEach(sets[i]) { NutrientCell(n: $0, food: s.food, goal: s.goal.target, mode: mode) } }.padding(.horizontal, 18).containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging).scrollPosition(id: $page).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in Capsule().fill(i == page ? Color.brand : .line).frame(width: i == page ? 16 : 6, height: 6) } }
                .animation(Motion.on ? Motion.spring : nil, value: page).accessibilityHidden(true)
        }
        .padding(.top, 16).padding(.bottom, 12).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .contentShape(Rectangle()).onTapGesture { animate { mode = (mode + 1) % 3 } }
        .accessibilityHint(L("اضغط للتبديل بين المأكول والباقي والنسبة"))
    }
}

struct WaterTile: View {
    @Environment(AppModel.self) private var model
    var ml: Double
    @State private var level = 0.0
    private var target: Double { 0.1 + min(ml / max(model.settings.waterGoalMl, 1), 1) * 0.72 }
    var body: some View {
        ZStack {
            Color(light: 0xCBE9F8, dark: 0x12303F)
            Waves(level: level, amp: 7, front: [Color(light: 0x2391CF, dark: 0x1F7FB5), Color(light: 0x1C7FBC, dark: 0x155F8C)], back: Color(light: 0x6CC0EA, dark: 0x2A6E93))
            VStack(alignment: .leading, spacing: 0) {
                HStack { Text(L("الماء")).lq(15, .semi); Spacer(); Icon("drop", 22) }.foregroundStyle(Color(light: 0x0A3A57, dark: 0xD8F0FC))
                Spacer()
                Group {
                    Text(Fmt.big(ml)).lq(32, .bold).contentTransition(.numericText(value: ml)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(L("من \(Fmt.big(model.settings.waterGoalMl)) مل")).lq(13)
                }
                .foregroundStyle(ml / max(model.settings.waterGoalMl, 1) > 0.4 ? Color.white : Color(light: 0x0A3A57, dark: 0xFFFFFF))
                Button { let d = model.day, c = model.settings.cupMl; animate { model.change { try $0.updateLog(d) { $0.waterMl += c } } } } label: {
                    Text(L("+ كوب")).lq(15, .semi, Color(hex: 0x0A5C8C)).frame(maxWidth: .infinity, minHeight: 44).background(.white, in: Capsule())
                }
                .buttonStyle(.press).padding(.top, 12).sensoryFeedback(.impact(weight: .light), trigger: ml)
            }
            .padding(18)
        }
        .frame(height: 254).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 28)).onTapGesture { model.sheet = .water }
        .onAppear { animate(Motion.slow) { level = target } }.onChange(of: target) { _, t in animate(Motion.slow) { level = t } }
    }
}

// MARK: Connection

/// Shows whether there is internet. Tapping opens the sync details.
struct CloudButton: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let c = model.cloud
        Button { model.sheet = .sync } label: {
            Icon(c.online ? "cloud-check" : "cloud-slash", 23).foregroundStyle(c.online ? Color.ink : .over)
                .pulse(c.syncing).frame(width: 44, height: 44).glass(Circle())
                .overlay(alignment: .topTrailing) {
                    if c.pending > 0 { Text("\(min(c.pending, 99))").lq(12, .bold, .white).padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20).background(Color(hex: 0xD93A58), in: Capsule()).offset(x: 4, y: -3) }
                }
        }
        .buttonStyle(.press).accessibilityLabel(c.online ? L("متصل بالإنترنت") : L("ما فيه إنترنت")).accessibilityValue(c.pending > 0 ? L("\(c.pending) بانتظار المزامنة") : "")
    }
}
private extension View {
    /// A gentle pulse while something is being sent.
    func pulse(_ spin: Bool) -> some View { opacity(spin ? 0.45 : 1).animation(spin && Motion.on ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : .default, value: spin) }
}

struct SyncSheet: View {
    @Environment(AppModel.self) private var model
    @State private var turn = 0.0
    var body: some View {
        let c = model.cloud, linked = c.link != nil
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    Round(c.online ? "cloud-check" : "cloud-slash", 64, fill: c.online ? .brandSoft : .carbs.opacity(0.2), tint: c.online ? .brand : .carbs)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title(c, linked)).lq(21, .semi)
                        Text(detail(c, linked)).lq(15, .regular, .mute)
                    }
                    Spacer(minLength: 0)
                    LookButtons()
                }
                VStack(spacing: 0) {
                    line(L("الإنترنت"), c.online ? L("متصل") : L("غير متصل")); Color.line.frame(height: 1)
                    if linked {
                        line(L("بانتظار المزامنة"), c.pending == 0 ? L("لا شيء") : L("\(c.pending) تسجيلات")); Color.line.frame(height: 1)
                        line(L("آخر مزامنة"), c.last.map { $0.ar(.dateTime.weekday(.wide).hour().minute()) } ?? L("ولا مرة"))
                    } else { line(L("بياناتك"), L("في جوالك فقط")) }
                }
                .padding(.horizontal, 18).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                if let e = c.error { Notice(text: e) }
                if linked {
                    Button { withAnimation(Motion.on ? .easeInOut(duration: 0.9) : nil) { turn += 360 }; Task { await c.sync() } } label: {
                        HStack(spacing: 10) { Icon("arrows-clockwise", 21).rotationEffect(.degrees(turn)); Text(c.syncing ? L("نزامن الآن") : c.online ? L("زامن الآن") : L("بانتظار الإنترنت")) }
                    }
                    .buttonStyle(.primary).disabled(c.syncing || !c.online)
                    Text(c.online ? L("المزامنة تلقائية، والتسجيل يشتغل بدون نت دائمًا") : L("تتزامن لحالها أول ما يرجع النت")).lq(13, .regular, .mute).frame(maxWidth: .infinity)
                } else {
                    Text(L("اربط سيرفرك إذا تبي Claude يقرأ يومياتك ويسجل لك، أو تبي نفس اليوميات على جهاز ثاني")).lq(14, .regular, .mute)
                    NavigationLink { AdvancedView() } label: { Text(L("إعدادات متقدمة")) }.buttonStyle(.soft)
                }
            }
            .padding(20).padding(.top, 14)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
    private func title(_ c: Cloud, _ linked: Bool) -> String { !c.online ? L("ما فيه إنترنت") : !linked ? L("كل شي محفوظ") : c.pending == 0 ? L("كل شي متزامن") : L("باقي \(c.pending) ما تزامنت") }
    private func detail(_ c: Cloud, _ linked: Bool) -> String { !c.online ? L("كمّل تسجيلك، ينحفظ في جوالك") : linked ? L("المزامنة مع سيرفرك") : L("التطبيق ما يحتاج حساب ولا سيرفر") }
    private func line(_ a: String, _ b: String) -> some View { HStack { Text(a).foregroundStyle(Color.mute); Spacer(); Text(b).font(.lq(15, .semi)) }.padding(.vertical, 14).accessibilityElement(children: .combine) }
}

/// Photos waiting for Claude to read them.
struct PhotoJobs: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var open
    var body: some View {
        let jobs = model.cloud.jobs
        if !jobs.isEmpty {
            Card(L("صور بانتظار Claude")) {
                ForEach(jobs) { j in
                    HStack(spacing: 12) {
                        Round(j.kind == "product" ? "barcode" : "camera", fill: j.state == .failed ? .over.opacity(0.14) : .brandSoft, tint: j.state == .failed ? .over : .brand)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(j.note.isEmpty ? (j.kind == "product" ? L("منتج") : L("وجبة")) + L("، ") + model.mealName(j.meal) : j.note).lq(15, .semi, .ink).lineLimit(1)
                            Text(j.state == .waiting ? L("تنرسل أول ما يتوفر نت") : j.state == .sent ? L("وصلت للسيرفر، افتح Claude يقراها") : j.message?.undotted ?? L("ما قدر يقراها")).lq(13, .regular, .mute)
                        }
                        Spacer(minLength: 0)
                        Button { model.cloud.remove(j) } label: { Icon("x", 16).foregroundStyle(Color.mute).frame(width: 44, height: 44) }.buttonStyle(.press).accessibilityLabel(L("حذف"))
                    }
                }
                if jobs.contains(where: { $0.state == .sent }) {
                    Button { UIPasteboard.general.string = L("اقرأ صور لقمة المنتظرة وسجّلها"); model.show(L("انتسخ الطلب، الصقه في Claude")); open(Cloud.openClaude) } label: { HStack { Icon("sparkle", 18); Text(L("افتح Claude")) } }.buttonStyle(.soft)
                }
            }
        }
    }
}
