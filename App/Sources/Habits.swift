import SwiftUI
import LuqmaCore

struct WaterView: View {
    @Environment(AppModel.self) private var model
    @State private var custom = 200.0
    @State private var level = 0.0
    var body: some View {
        let s = model.summary(), cup = model.settings.cupMl, goal = max(model.settings.waterGoalMl, 1), target = min(s.log.waterMl / goal, 1) * 0.86 + 0.04
        ZStack {
            Color(light: 0xDDF1FB, dark: 0x0F2733)
            Waves(level: level, amp: 12, front: [Color(light: 0x3FA6DE, dark: 0x1F7FB5), Color(light: 0x1C7FBC, dark: 0x103F5C)], back: Color(light: 0x8CCFEF, dark: 0x2A6E93))
            VStack(spacing: 14) {
                Spacer()
                VStack(spacing: 0) {
                    Text(Fmt.big(s.log.waterMl)).font(.lq(76, .bold)).tracking(-3).contentTransition(.numericText(value: s.log.waterMl)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(L("من \(Fmt.big(goal)) مل")).font(.lq(18, .medium)).opacity(0.85)
                }
                .foregroundStyle(level > 0.55 ? Color.white : Color(light: 0x0A3A57, dark: 0xE4F5FD)).accessibilityElement(children: .combine)
                Spacer()
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    ForEach([cup, 330, 500, 1000], id: \.self) { v in
                        Button { add(v) } label: { Text("+ \(Fmt.big(v)) \(L("مل"))").lq(17, .semi, Color(hex: 0x0A5C8C)).frame(maxWidth: .infinity, minHeight: 58).background(.white, in: Capsule()) }.buttonStyle(.press)
                    }
                }
                HStack(spacing: 10) {
                    NumberField(title: L("كمية أخرى"), value: $custom, unit: L("مل")).foregroundStyle(Color.ink).padding(.horizontal, 20).frame(minHeight: 56).background(Color.card, in: Capsule())
                    Button { add(custom) } label: { Round("plus", 56, fill: .white, tint: Color(hex: 0x0A5C8C)) }.buttonStyle(.press).disabled(custom <= 0).accessibilityLabel(L("أضف الكمية"))
                }
                Button(L("تصفير ماء اليوم")) { add(-s.log.waterMl) }.font(.lq(14, .semi)).foregroundStyle(.white).frame(minHeight: 44).opacity(s.log.waterMl > 0 ? 1 : 0).buttonStyle(.press)
            }
            .padding(20)
        }
        .ignoresSafeArea(edges: .bottom).sensoryFeedback(.impact(weight: .light), trigger: s.log.waterMl)
        .onAppear { animate(Motion.slow) { level = target } }.onChange(of: target) { _, t in animate(Motion.slow) { level = t } }
        .titled(L("الماء")).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
    }
    private func add(_ v: Double) { let d = model.day; animate { model.change { try $0.updateLog(d) { $0.waterMl = max(0, $0.waterMl + v) } } } }
}

/// An exercise that can be changed by tapping it and deleted by its own button.
struct ExerciseRow: View {
    @Environment(AppModel.self) private var model
    var e: ExerciseEntry
    var open: () -> Void, drop: () -> Void
    /// Move it in a routine; the first cannot go up and the last cannot go down.
    var up: (() -> Void)? = nil, down: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: 4) {
            Button(action: open) {
                HStack(spacing: 12) {
                    Round("person-simple-run", 42, fill: .protein.opacity(0.13), tint: .protein)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tr(e.name)).lq(16, .semi, .ink).lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 6) { Text(doing).lineLimit(1).minimumScaleFactor(0.8); Icon("note-pencil", 15) }.font(.lq(13, .semi)).foregroundStyle(Color.brand).padding(.horizontal, 11).frame(minHeight: 28).background(Color.brandSoft, in: Capsule())
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 9).contentShape(Rectangle())
            }
            .buttonStyle(Press(scale: 0.98)).accessibilityLabel(L("عدّل \(tr(e.name))"))
            if up != nil || down != nil {
                VStack(spacing: 0) { arrow("caret-up", L("ارفع \(tr(e.name))"), up); arrow("caret-down", L("نزّل \(tr(e.name))"), down) }
            }
            BinButton(label: L("احذف \(tr(e.name))"), action: drop)
        }
    }
    private func arrow(_ icon: String, _ t: String, _ go: (() -> Void)?) -> some View {
        Button { animate { go?() } } label: { Icon(icon, 15).foregroundStyle(Color.brand).frame(width: 36, height: 28).contentShape(Rectangle()) }.buttonStyle(.press).disabled(go == nil).opacity(go == nil ? 0.25 : 1).accessibilityLabel(t)
    }
    /// How long it took and what it burned, or its sets.
    private var doing: String {
        if e.isCardio { return L("\(Fmt.int(e.minutes)) دقيقة") + (e.calories > 0 ? L("، ") + "\(model.energy(e.calories)) \(model.energyUnit)" : "") }
        return "\(e.sets) × \(e.reps)" + (e.weightKg > 0 ? L("، ") + model.weight(e.weightKg) : "")
    }
}
struct BinButton: View {
    var label: String, icon = "trash", tint = Color.over
    var action: () -> Void
    var body: some View { Button { animate { action() } } label: { Icon(icon, 19).foregroundStyle(tint).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.press).accessibilityLabel(label) }
}

/// Finds an exercise and logs it. With `pick` it is handed over instead, for a routine.
struct ExerciseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var pick: ((ExerciseEntry) -> Void)?
    @State private var tab = 0
    @State private var text = ""
    @State private var editing: ExerciseEntry?
    @State private var routine: Routine?
    /// Names the user took off the recent ones, one a line.
    @AppStorage("exHidden") private var hidden = ""
    private func ok(_ s: String) -> Bool { text.isEmpty || TextNorm.fold(s).contains(TextNorm.fold(text)) || TextNorm.fold(tr(s)).contains(TextNorm.fold(text)) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) { Icon("magnifying-glass", 20).foregroundStyle(Color.mute); TextField(L("ابحث عن تمرين"), text: $text).autocorrectionDisabled() }.padding(.horizontal, 18).frame(minHeight: 54).background(Color.card, in: Capsule())
                if pick == nil, text.isEmpty { today }
                Chips(items: [(0, L("كارديو")), (1, L("مقاومة"))] + (pick == nil ? [(2, L("جداولي"))] : []), pick: $tab)
                if tab < 2 { lists } else { routines }
            }
            .padding(18)
        }
        .background(Color.page).scrollDismissesKeyboard(.immediately)
        .navigationDestination(item: $editing) { ExerciseForm(e: $0, old: true) }
        .navigationDestination(item: $routine) { RoutineEditor(r: $0) }
        .titled(pick == nil ? L("تسجيل تمرين") : L("اختر تمرينًا")).navigationBarTitleDisplayMode(.inline).toolbar { if pick == nil { CloseButton() } }
    }
    @ViewBuilder private var today: some View {
        let list = model.summary().exercises
        if !list.isEmpty {
            Heading(L("تمارين \(dayTitle(model.day))"))
            Rows(list) { e in ExerciseRow(e: e, open: { editing = e }, drop: { model.dropExercise(e) }) }
        }
    }
    @ViewBuilder private var lists: some View {
        let recent = recents(tab == 0)
        if text.isEmpty, !recent.isEmpty {
            Heading(L("آخر تمارينك"))
            Rows(recent) { e in
                HStack(spacing: 0) {
                    NavigationLink { form(e) } label: { line(e.name, e.isCardio ? L("\(Fmt.int(e.minutes)) دقيقة") : "\(e.sets) × \(e.reps)") }.buttonStyle(.press)
                    BinButton(label: L("شيل \(tr(e.name)) من آخر تمارينك"), icon: "x", tint: .mute) {
                        let was = hidden
                        hidden += e.name + "\n"
                        model.show(L("ما عاد يطلع في آخر تمارينك"), undo: { hidden = was; model.toast = nil })
                    }
                }
            }
        }
        Heading(L("كل التمارين"))
        NavigationLink { fresh(text) } label: { line(L("تمرين مخصص"), nil, "plus").card(8) }.buttonStyle(.press)
        if tab == 0 { Rows(Exercises.cardio.filter { ok($0.name) }) { a in NavigationLink { fresh(a.name) } label: { line(a.name, nil) }.buttonStyle(.press) } }
        else { Rows(Exercises.strength.filter(ok), id: \.self) { n in NavigationLink { fresh(n) } label: { line(n, nil) }.buttonStyle(.press) } }
    }
    private func line(_ t: String, _ sub: String?, _ icon: String? = nil) -> some View {
        HStack(spacing: 12) {
            Round(icon ?? "person-simple-run", 38, fill: .protein.opacity(0.13), tint: .protein)
            Text(tr(t)).lq(15, .semi, .ink).multilineTextAlignment(.leading); Spacer()
            if let sub { Text(sub).lq(13, .regular, .mute) }
            Icon(Icon.forward, 14).foregroundStyle(Color.mute)
        }
        .padding(.vertical, 8).contentShape(Rectangle())
    }
    private func form(_ e: ExerciseEntry) -> some View { ExerciseForm(e: e, give: pick) { if pick == nil { dismiss() } } }
    private func fresh(_ n: String) -> some View {
        let cardio = tab == 0
        return form(ExerciseEntry(date: model.day, name: n, isCardio: cardio, minutes: cardio ? 30 : 0, sets: cardio ? 0 : 3, reps: cardio ? 0 : 10))
    }
    private func recents(_ cardio: Bool) -> [ExerciseEntry] {
        var seen = Set(hidden.split(separator: "\n").map(String.init))
        return Array(model.read([ExerciseEntry]()) { try $0.store.all(ExerciseEntry.self) }.reversed().filter { $0.isCardio == cardio && seen.insert($0.name).inserted }.prefix(6))
    }
    @ViewBuilder private var routines: some View {
        let list = model.read([Routine]()) { try $0.store.all(Routine.self) }.filter { ok($0.name) }, done = model.summary().exercises
        if list.isEmpty { Empty(icon: "list", title: L("ما عندك جداول"), text: L("الجدول مجموعة تمارين تسجلها كلها بضغطة. سوّ واحد جديد، أو احفظ تمارين يومك")).card(0) }
        ForEach(list) { r in card(r).transition(.scale(scale: 0.94).combined(with: .opacity)) }
        Button { routine = Routine(name: "", exercises: []) } label: { HStack(spacing: 8) { Icon("plus", 19); Text(L("جدول جديد")) } }.buttonStyle(list.isEmpty ? .primary : .soft)
        if !done.isEmpty {
            Button(L("احفظ تمارين اليوم كجدول")) { routine = Routine(name: L("جدول \((Day.date(model.day) ?? Date()).ar(.dateTime.weekday(.wide)))"), exercises: done) }.buttonStyle(.soft)
        }
    }
    private func card(_ r: Routine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                Button { routine = r } label: { VStack(alignment: .leading, spacing: 1) { Text(r.name).lq(17, .semi, .ink).lineLimit(2).multilineTextAlignment(.leading); Text(r.size).lq(13, .regular, .mute) }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.press)
                BinButton(label: L("عدّل \(r.name)"), icon: "note-pencil", tint: .brand) { routine = r }
                BinButton(label: L("احذف \(r.name)")) { model.remove([r], L("انحذف \(r.name)")) }
            }
            Flow(spacing: 6) { ForEach(r.exercises) { e in Text(tr(e.name)).lq(13, .medium, .ink).padding(.horizontal, 12).frame(minHeight: 28).background(Color.protein.opacity(0.11), in: Capsule()) } }
            Button {
                let d = model.day
                if model.change(L("انضاف ليومك: \(r.name)"), { j in try j.store.save(all: r.exercises.map { var e = $0; e.id = newID(); e.date = d; return e }) }) { dismiss() }
            } label: { HStack(spacing: 8) { Icon("plus", 18); Text(L("سجّله كله")) } }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 48))
        }
        .card()
    }
}
extension Routine {
    @MainActor var size: String { let min = exercises.map(\.minutes).reduce(0, +); return L("التمارين: \(exercises.count)") + (min > 0 ? L("، ") + L("\(Fmt.int(min)) دقيقة") : "") }
}
extension AppModel {
    func dropExercise(_ e: ExerciseEntry) { remove([e], L("انحذف \(tr(e.name))")) }
}

/// A set of exercises that is logged together: its name, what is in it, and their order.
struct RoutineEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var r: Routine
    @State private var editing: ExerciseEntry?
    @State private var adding = false
    private var name: String { r.name.trimmingCharacters(in: .whitespaces) }
    var body: some View {
        let old = model.read(nil as Routine?) { try $0.store.get(Routine.self, r.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                TextField(L("اسم الجدول، مثل: يوم الصدر"), text: $r.name).font(.lq(20, .semi)).multilineTextAlignment(.center).padding(.horizontal, 20).frame(minHeight: 58).background(Color.card, in: Capsule())
                Heading(r.exercises.isEmpty ? L("تمارين الجدول") : r.size)
                if r.exercises.isEmpty { Empty(icon: "person-simple-run", title: L("الجدول فاضي"), text: L("أضف تمارينك بالترتيب اللي تلعبها فيه")).card(0) } else {
                    Rows(r.exercises) { e in
                        let i = r.exercises.firstIndex { $0.id == e.id } ?? 0
                        ExerciseRow(e: e, open: { editing = e }, drop: { r.exercises.removeAll { $0.id == e.id } },
                                    up: i > 0 ? { r.exercises.swapAt(i, i - 1) } : nil, down: i < r.exercises.count - 1 ? { r.exercises.swapAt(i, i + 1) } : nil)
                    }
                }
                Button { adding = true } label: { HStack(spacing: 8) { Icon("plus", 19); Text(L("أضف تمرين")) } }.buttonStyle(.soft)
                if let old { Button { model.remove([old], L("انحذف \(old.name)")); dismiss() } label: { HStack(spacing: 8) { Icon("trash", 19); Text(L("احذف الجدول")) } }.buttonStyle(.danger) }
            }
            .padding(18)
        }
        .background(Color.page).scrollDismissesKeyboard(.interactively)
        .titled(old == nil ? L("جدول جديد") : L("تعديل الجدول"), draft: true).navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $adding) { ExerciseView(pick: { e in animate { r.exercises.append(e) }; adding = false }) }
        .navigationDestination(item: $editing) { e in
            ExerciseForm(e: e, old: true, give: { x in if let i = r.exercises.firstIndex(where: { $0.id == x.id }) { r.exercises[i] = x } }, drop: { animate { r.exercises.removeAll { $0.id == e.id } } })
        }
        .safeAreaInset(edge: .bottom) {
            Button(L("احفظ الجدول")) {
                var x = r; x.name = name
                let new = x
                if model.change(L("انحفظ الجدول"), { try $0.store.save(new) }) { dismiss() }
            }
            .buttonStyle(.primary).disabled(name.isEmpty || r.exercises.isEmpty).padding(.horizontal, 18).padding(.bottom, 8)
        }
    }
}

struct ExerciseForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var e: ExerciseEntry
    /// It is there already: saving changes it, and it can be deleted.
    var old = false
    /// Hands the result over instead of logging it.
    var give: ((ExerciseEntry) -> Void)?
    var drop: (() -> Void)?
    var done: () -> Void = {}
    @State private var name = ""
    @State private var sets = 3.0
    @State private var reps = 10.0
    @State private var load = 0.0
    @State private var ready = false
    @AppStorage("exHidden") private var hidden = ""
    private var met: Double? { Exercises.cardio.first { $0.name == e.name }?.met }
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                TextField(L("اسم التمرين"), text: $name).font(.lq(20, .semi)).multilineTextAlignment(.center).padding(.horizontal, 20).frame(minHeight: 58).background(Color.card, in: Capsule())
                if e.isCardio {
                    RulerField(value: $e.minutes, range: 1...600, step: 1, unit: L("دقيقة"), label: L("المدة"), places: 0).padding(.vertical, 14).padding(.horizontal, -18)
                    NumberField(title: L("السعرات المحروقة"), value: $e.calories, unit: L("سعرة")).card()
                    if met != nil { Text(L("السعرات محسوبة من وزنك والمدة، وتقدر تعدلها حسب جهازك")).lq(13, .regular, .mute) }
                } else {
                    mini(L("المجموعات"), $sets, 1...30, 1, ""); mini(L("التكرارات"), $reps, 1...200, 1, ""); mini(L("الوزن"), $load, 0...500, model.settings.usePounds ? 5 : 2.5, model.weightUnit)
                    Text(L("تمارين المقاومة ما تزيد هدف السعرات")).lq(13, .regular, .mute)
                }
                if old { Button { if let drop { drop() } else { model.dropExercise(e) }; dismiss() } label: { HStack(spacing: 8) { Icon("trash", 19); Text(L("احذف التمرين")) } }.buttonStyle(.danger) }
            }
            .padding(18)
        }
        .background(Color.page).scrollDismissesKeyboard(.interactively)
        .titled(old ? L("تعديل التمرين") : e.isCardio ? L("كارديو") : L("مقاومة"), draft: true).navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !ready else { return }
            ready = true; name = tr(e.name); if !e.isCardio { sets = Double(max(e.sets, 1)); reps = Double(max(e.reps, 1)) }; load = model.weightValue(e.weightKg); if e.calories == 0 { estimate() }
        }
        .onChange(of: e.minutes) { _, _ in estimate() }
        .safeAreaInset(edge: .bottom) {
            Button(old ? L("احفظ التعديل") : give != nil ? L("أضفه للجدول") : L("احفظ التمرين")) { save() }
                .buttonStyle(.primary).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty).padding(.horizontal, 18).padding(.bottom, 8)
        }
    }
    private func save() {
        var x = e
        if name != tr(e.name) { x.name = name.trimmingCharacters(in: .whitespaces) }
        if !old { x.id = newID(); x.date = model.day }
        x.sets = e.isCardio ? 0 : Int(sets); x.reps = e.isCardio ? 0 : Int(reps); x.weightKg = e.isCardio ? 0 : model.kilograms(load)
        let new = x
        if let give { give(new) } else {
            hidden = hidden.split(separator: "\n").filter { $0 != new.name }.map { $0 + "\n" }.joined()
            guard model.change(old ? L("انحفظ التعديل") : L("انحفظ التمرين"), { try $0.store.save(new) }) else { return }
        }
        if old { dismiss() } else { done() }
    }
    private func mini(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ s: Double, _ u: String) -> some View {
        VStack(spacing: 8) {
            HStack { Text(t).lq(16, .semi); Spacer(); Text("\(Fmt.num(v.wrappedValue)) \(u)").lq(24, .bold, .brand).contentTransition(.numericText()) }
            Ruler(value: v, range: r, step: s, label: t, major: 5, spacing: 14, height: 66, unit: u)
        }
        .card()
    }
    private func estimate() {
        guard let met else { return }
        e.calories = GoalMath.exerciseCalories(met: met, weightKg: model.read(70) { try $0.weight(on: model.day) }, minutes: e.minutes).rounded()
    }
}

// MARK: Fasting

/// The fast as a thick arc from amber to green with a dot at the current time.
struct FastRing: View {
    var progress: Double, width: CGFloat = 22
    @State private var shown = 0.0
    var body: some View {
        let f = min(max(shown, 0.001), 1)
        GeometryReader { g in
            let r = (min(g.size.width, g.size.height) - width) / 2, a = Angle.degrees(f * 360 - 90).radians
            ZStack {
                Circle().stroke(.white.opacity(0.1), lineWidth: width).padding(width / 2)
                Circle().trim(from: 0, to: f).stroke(AngularGradient(colors: [Color.saffron, Color(hex: 0x5FD3A8)], center: .center, startAngle: .zero, endAngle: .degrees(360 * f)), style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90)).padding(width / 2)
                Circle().fill(.white).frame(width: width * 1.5, height: width * 1.5).shadow(color: .black.opacity(0.25), radius: 4).position(x: g.size.width / 2 + cos(a) * r, y: g.size.height / 2 + sin(a) * r)
            }
        }
        .environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
        .onAppear { animate(Motion.slow) { shown = progress } }.onChange(of: progress) { _, p in shown = p }
    }
}

struct FastingCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let f = model.read(nil) { try $0.activeFast() }
        Button { model.sheet = .fasting } label: {
            HStack(spacing: 16) {
                TimelineView(.periodic(from: .now, by: 60)) { t in
                    HStack(spacing: 16) {
                        FastRing(progress: f.map { $0.hours(now: t.date) / max($0.goalHours, 1) } ?? 0, width: 9).frame(width: 64, height: 64)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L("الصيام المتقطع")).font(.lq(16, .semi))
                            Text(f.map { L("صايم من \(Fmt.num($0.hours(now: t.date))) ساعة، الهدف \(Fmt.num($0.goalHours))") } ?? L("ما فيه صيام شغال")).font(.lq(13)).opacity(0.8)
                        }
                    }
                }
                Spacer(); Icon(Icon.forward, 16)
            }
            .foregroundStyle(.white).padding(18).background(LinearGradient(colors: [Color.lagoon, Color.night], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press)
    }
}

struct FastingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    var body: some View {
        let active = model.read(nil) { try $0.activeFast() }
        let past = Array(model.read([Fast]()) { try $0.store.all(Fast.self) }.filter { $0.end != nil }.reversed())
        ZStack(alignment: .top) {
            Color(hex: 0x0C1514).ignoresSafeArea()
            Sky(hour: 23).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Button { dismiss() } label: { Icon("x", 20).frame(width: 44, height: 44).glass(Circle()) }.buttonStyle(.press).accessibilityLabel(L("إغلاق"))
                        Spacer(); Text(L("الصيام المتقطع")).font(.lq(18, .semi)); Spacer()
                        LookButtons()
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        let secs = active.map { Int(max(0, t.date.timeIntervalSince($0.start))) } ?? 0, goal = active?.goalHours ?? model.settings.fastingHours, left = max(0, Int(goal * 3600) - secs)
                        ZStack {
                            FastRing(progress: Double(secs) / 3600 / max(goal, 1))
                            VStack(spacing: 2) {
                                Text(active == nil ? L("جاهز تبدأ؟") : L("صايم من")).font(.lq(15)).opacity(0.7)
                                Text(active == nil ? "\(Fmt.int(goal)):\(Fmt.int(24 - goal))" : String(format: "%d:%02d:%02d", secs / 3600, secs / 60 % 60, secs % 60)).font(.lq(50, .bold)).monospacedDigit().tracking(-1).environment(\.layoutDirection, .leftToRight).lineLimit(1).minimumScaleFactor(0.6)
                                Text(active == nil ? L("\(Fmt.int(goal)) ساعة صيام") : left == 0 ? L("وصلت هدفك") : L("باقي \(left / 3600) س و\(left / 60 % 60) د")).font(.lq(15, .semi)).foregroundStyle(Color(hex: 0x5FD3A8))
                            }
                            .padding(44)
                        }
                        .frame(width: 300, height: 300)
                    }
                    .padding(.vertical, 24)
                    if let f = active {
                        HStack(spacing: 12) {
                            Button { editing = true } label: { box(L("البداية، اضغط للتعديل"), f.start) }.buttonStyle(.press)
                            box(L("النهاية"), f.start.addingTimeInterval(f.goalHours * 3600))
                        }
                        Button(L("إنهاء الصيام")) { var x = f; x.end = Date(); save(x) }.buttonStyle(.primary)
                    } else {
                        Chips(items: [12.0, 14, 16, 18, 20].map { ($0, "\(Fmt.num($0)):\(Fmt.num(24 - $0))") }, pick: Binding(get: { model.settings.fastingHours }, set: { v in model.set { $0.fastingHours = v } }))
                        Button(L("ابدأ الصيام الآن")) { save(Fast(start: Date(), goalHours: model.settings.fastingHours)); model.set { $0.showFasting = true } }.buttonStyle(.primary)
                        Text(L("الصيام ما يناسب الحوامل والمرضعات ومرضى السكري ومن عنده اضطراب أكل إلا بعد استشارة الطبيب")).font(.lq(13)).opacity(0.7)
                    }
                    if !past.isEmpty { history(past) }
                }
                .padding(18)
            }
        }
        .foregroundStyle(Color.ink).environment(\.colorScheme, .dark).toolbar(.hidden, for: .navigationBar)
        .popup(isPresented: $editing) {
            if let f = active { StartPicker(start: f.start) { d in var x = f; x.start = d; save(x) } }
        }
    }
    private func box(_ t: String, _ d: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(t).lq(13, .regular, .mute).lineLimit(1).minimumScaleFactor(0.7); Text(d.ar(.dateTime.hour().minute())).lq(21, .bold); Text(dayTitle(Day.key(d))).lq(12, .regular, .mute) }.card()
    }
    private func history(_ past: [Fast]) -> some View {
        let last = Array(past.prefix(7).reversed()), top = max(last.map { $0.hours() }.max() ?? 1, 1), hit = last.filter { $0.reached(now: $0.end!) }.count
        return VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Text(L("آخر \(last.count) مرات")).lq(16, .semi); Spacer(); Text(L("\(hit) وصلت الهدف")).lq(13, .regular, .mute) }
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(last) { f in RoundedRectangle(cornerRadius: 10).fill(f.reached(now: f.end!) ? Color.brand : .white.opacity(0.14)).frame(height: max(8, 62 * f.hours() / top)) }
                }
                .frame(height: 62, alignment: .bottom)
            }
            .card()
            Rows(Array(past.prefix(30))) { f in
                HStack { Text(f.start.ar(.dateTime.weekday(.wide).day().month())).lq(15); Spacer(); Text(L("\(Fmt.num(f.hours())) ساعة")).lq(15, .semi, f.reached(now: f.end!) ? .brand : .mute) }.padding(.vertical, 11).contentShape(Rectangle())
                    .contextMenu { Button(L("حذف"), role: .destructive) { model.change { try $0.store.delete(f) } } }
            }
        }
    }
    private func save(_ f: Fast) {
        if model.change(nil, { try $0.store.save(f) }) { Reminders.fast(endsAt: f.end == nil ? f.start.addingTimeInterval(f.goalHours * 3600) : nil) }
    }
}
struct StartPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State var start: Date
    var done: (Date) -> Void
    var body: some View {
        VStack(spacing: 16) {
            Text(L("بداية الصيام")).lq(18, .semi)
            DatePicker(L("بداية الصيام"), selection: $start, in: ...Date()).datePickerStyle(.wheel).labelsHidden()
            Button(L("تم")) { done(start); dismiss() }.buttonStyle(.primary)
        }
        .padding(24).presentationDetents([.height(400)]).presentationCornerRadius(38).presentationBackground(Color.page)
    }
}

// MARK: GLP-1

struct GLP1Card: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let d = model.read([Dose]()) { try $0.store.all(Dose.self) }.max { $0.at < $1.at }
        Button { model.sheet = .glp1 } label: {
            HStack(spacing: 14) {
                Round("syringe", 48)
                VStack(alignment: .leading, spacing: 1) { Text(L("إبر GLP-1")).lq(15, .semi, .ink); Text(d.map { "\($0.medication) \($0.amount)" + L("، ") + $0.at.ar(.dateTime.weekday(.wide).day().month()) } ?? L("ما سجلت جرعات")).lq(13, .regular, .mute) }
                Spacer(); Icon(Icon.forward, 16).foregroundStyle(Color.mute)
            }
            .card(16)
        }
        .buttonStyle(.press)
    }
}

struct GLP1View: View {
    @Environment(AppModel.self) private var model
    @State private var at = Date()
    @State private var med = ""
    @State private var amount = ""
    @State private var site = "البطن"
    @State private var symptom = "غثيان"
    @State private var severity = 1
    private static let sites = ["البطن", "الفخذ", "أعلى الذراع"], symptoms = ["غثيان", "إمساك", "إسهال", "حموضة", "تعب", "صداع", "فقدان شهية"]
    private static func level(_ i: Int) -> String { ["", L("خفيف"), L("متوسط"), L("شديد")][min(max(i, 0), 3)] }
    var body: some View {
        let doses = model.read([Dose]()) { try $0.store.all(Dose.self) }.sorted { $0.at > $1.at }
        let sym = Array(model.read([Symptom]()) { try $0.store.between(Symptom.self, Day.add(Day.key(), -30), Day.key()) }.reversed())
        LQForm {
            Section {
                TextField(L("اسم الدواء"), text: $med); TextField(L("الجرعة كما وصفها الطبيب"), text: $amount)
                Picker(L("مكان الحقن"), selection: $site) { ForEach(Self.sites, id: \.self) { Text(tr($0)) } }
                DatePicker(L("الوقت"), selection: $at)
                Button(L("تسجيل الجرعة")) { let d = Dose(at: at, medication: med, amount: amount, site: site); model.change(L("انحفظت الجرعة")) { try $0.store.save(d) } }.font(.lq(16, .semi)).foregroundStyle(Color.brand).disabled(med.isEmpty)
            } footer: { Text(L("للتسجيل فقط. التطبيق ما يتحقق من الدواء ولا الجرعة ولا ينبه على التداخلات. هالصفحة تبقى في جوالك وما تتزامن مع أي سيرفر")).font(.lq(13)) }
            Section(L("كيف تحس اليوم؟")) {
                Picker(L("العرض"), selection: $symptom) { ForEach(Self.symptoms, id: \.self) { Text(tr($0)) } }
                Picker(L("الشدة"), selection: $severity) { ForEach(1...3, id: \.self) { Text(Self.level($0)).tag($0) } }.pickerStyle(.segmented)
                Button(L("تسجيل العرض")) { let s = Symptom(date: Day.key(), name: symptom, severity: severity); model.change(L("انحفظ العرض")) { try $0.store.save(s) } }.font(.lq(16, .semi)).foregroundStyle(Color.brand)
            }
            if !doses.isEmpty { Section(L("الجرعات")) { ForEach(doses) { d in LabeledContent("\(d.medication) \(d.amount)", value: d.at.ar(.dateTime.day().month().hour().minute()))
                .swipeActions { Button(L("حذف"), role: .destructive) { model.change { try $0.store.delete(d) } } } } } }
            if !sym.isEmpty { Section(L("أعراض آخر 30 يوم")) { ForEach(sym) { s in LabeledContent(tr(s.name), value: Self.level(s.severity) + L("، ") + dayTitle(s.date))
                .swipeActions { Button(L("حذف"), role: .destructive) { model.change { try $0.store.delete(s) } } } } } }
        }
        .onAppear { if let l = doses.first { med = l.medication; amount = l.amount; site = l.site } }
        .titled(L("متابعة GLP-1")).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
    }
}
