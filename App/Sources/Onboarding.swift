import SwiftUI
import LuqmaCore

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var step = 0
    @State private var ahead = true
    @State private var p = Profile()
    @State private var age = 28.0
    @State private var aimed = false
    private let last = 9
    private var way: WeightWay? { WeightWay(goals: p.goals) }

    private var valid: Bool {
        switch step {
        case 0: !p.name.trimmingCharacters(in: .whitespaces).isEmpty
        case 1: way != nil
        default: true
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.page.ignoresSafeArea()
            Sky(hour: 6.4 + Double(step) * 0.55).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button { move(-1) } label: { Icon(Icon.back, 20).frame(width: 44, height: 44) }.buttonStyle(.press).opacity(step > 0 ? 1 : 0).disabled(step == 0).accessibilityLabel(L("رجوع"))
                    HStack(spacing: 6) { ForEach(0...last, id: \.self) { i in Capsule().fill(i <= step ? Color.brand : .brand.opacity(0.18)).frame(height: 5) } }
                        .accessibilityElement().accessibilityLabel(L("خطوة \(step + 1) من \(last + 1)"))
                    LookButtons(draft: step > 0)
                }
                .padding(.horizontal, 12)
                ScrollView { VStack(alignment: .leading, spacing: 14) { page }.frame(maxWidth: .infinity, alignment: .leading).padding(24) }
                    .scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize)
                    .id(step)
                    .transition(.asymmetric(insertion: .move(edge: ahead ? .trailing : .leading).combined(with: .opacity), removal: .move(edge: ahead ? .leading : .trailing).combined(with: .opacity)))
                Button(step == last ? L("ابدأ التسجيل") : L("التالي")) { next() }.buttonStyle(Primary(height: 60)).disabled(!valid).padding(.horizontal, 24).padding(.bottom, 12)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: step)
    }

    private func move(_ d: Int) {
        var s = step + d
        while way == .keep, s == 7 || s == 8 { s += d }   // keeping the weight needs no goal weight and no rate
        ahead = d > 0; animate(.spring(response: 0.5, dampingFraction: 0.88)) { step = s }
    }
    private func next() {
        guard step == last else {
            if step == 6, let way { if !aimed { p.goalWeightKg = p.startWeightKg }; p.aim(way, now: p.startWeightKg) }
            if step == 4 { p.birth = Day.calendar.date(byAdding: .year, value: -Int(age), to: Date())! }
            return move(1)
        }
        let done = p
        model.change { try $0.setUp(done) }
        Task { _ = await Reminders.ask() }
    }

    private func title(_ t: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(t).lq(31, .bold).accessibilityAddTraits(.isHeader); Text(s).lq(16, .regular, .mute) }.padding(.bottom, 12)
    }
    private func choice(_ i: Int, _ t: String, _ detail: String? = nil, on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button { animate { tap() } } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(t).lq(16, .semi, on ? .onBrand : .ink)
                    if let detail { Text(detail).lq(13, .regular, on ? .onBrand.opacity(0.85) : .mute) }
                }
                Spacer()
                Icon("check", 20).foregroundStyle(Color.onBrand).opacity(on ? 1 : 0).scaleEffect(on ? 1 : 0.3)
            }
            .multilineTextAlignment(.leading).padding(.horizontal, 20).padding(.vertical, 14).frame(minHeight: 60)
            .background(on ? Color.brand : .card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).rise(i)
    }
    private func toggle(_ list: WritableKeyPath<Profile, [String]>, _ v: String, max: Int) {
        if let i = p[keyPath: list].firstIndex(of: v) { p[keyPath: list].remove(at: i) } else if p[keyPath: list].count < max { p[keyPath: list].append(v) }
    }
    private static let goals = ["أبني عضل", "أحسّن أكلي", "أخطط وجباتي", "أزيد حركتي"]
    private static let barriers = ["ضيق الوقت", "صعوبة الالتزام", "الجوع والرغبة بالأكل", "العزايم والمطاعم", "أكل صحي ما يعجبني", "أول مرة أجرب"]

    @ViewBuilder private var page: some View {
        switch step {
        case 0:
            HStack { Spacer(); Plate("kabsa", 210).rise(); Spacer() }.padding(.vertical, 6)
            title(L("حياك في لقمة"), L("وش نسميك؟"))
            TextField(L("اسمك"), text: $p.name).textContentType(.givenName).font(.lq(20, .semi)).submitLabel(.next).padding(.horizontal, 22).frame(minHeight: 60).background(Color.card, in: Capsule())
            RestoreButton(title: L("عندي نسخة محفوظة"), replacing: false).frame(maxWidth: .infinity, minHeight: 48)
        case 1:
            title(L("وش هدفك؟"), L("اختر واحد لوزنك"))
            HStack(alignment: .top, spacing: 10) { ForEach(WeightWay.allCases) { w in wayTile(w) } }.fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: 8) { Text(L("وش تبي بعد؟")).lq(20, .bold); Text(L("اختياري")).lq(14, .regular, .mute) }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader).padding(.top, 14)
            ForEach(Array(Self.goals.enumerated()), id: \.1) { i, g in choice(i + 3, tr(g), on: p.goals.contains(g)) { toggle(\.goals, g, max: 5) } }
        case 2:
            title(L("وش اللي وقف طريقك قبل؟"), L("اختياري، تقدر تتخطاه"))
            ForEach(Array(Self.barriers.enumerated()), id: \.1) { i, g in choice(i, tr(g), on: p.barriers.contains(g)) { toggle(\.barriers, g, max: 6) } }
        case 3:
            title(L("كيف نشاطك اليومي؟"), L("بدون حساب التمارين"))
            ForEach(Array(Activity.allCases.enumerated()), id: \.1) { i, a in choice(i, a.name, a.detail, on: p.activity == a) { p.activity = a } }
        case 4:
            title(L("عنك شوي"), L("نستخدمها لحساب احتياجك من السعرات"))
            HStack(spacing: 10) { choice(0, L("ذكر"), on: p.sex == .male) { p.sex = .male }; choice(1, L("أنثى"), on: p.sex == .female) { p.sex = .female } }
            RulerField(value: $age, range: 18...95, step: 1, unit: L("سنة"), label: L("العمر"), places: 0).padding(.top, 30).padding(.horizontal, -24)
        case 5: ruler(L("كم طولك؟"), $p.heightCm, 120...220, L("سنتيمتر"), 0.5)
        case 6: ruler(L("كم وزنك الآن؟"), $p.startWeightKg, 30...250, L("كيلوغرام"), 0.1)
        case 7: goalWeight
        case 8:
            title(L("هدفك الأسبوعي"), L("التغيير الهادي أسهل في الاستمرار"))
            ForEach(Array((way ?? .keep).rates.enumerated()), id: \.1) { i, r in
                choice(i, WeeklyRate.name(r), r == way?.suggested ? L("المقترح") : nil, on: p.weeklyKg == r) { p.weeklyKg = r }
            }
        default:
            let kcal = GoalMath.calories(p, weightKg: p.startWeightKg), m = GoalMath.macros(calories: kcal, split: .standard, proteinG: p.goals.contains(GoalMath.muscle) ? (p.startWeightKg * GoalMath.proteinPerKg).rounded() : 0)
            title(L("خطتك جاهزة يا \(p.name)"), L("هدفك الصافي في اليوم"))
            Orb(eaten: 62, goal: 100, number: Fmt.big(kcal), value: kcal, caption: L("سعرة")).frame(maxWidth: .infinity).padding(.vertical, 12)
            HStack(spacing: 10) {
                ForEach([Nutrient.carbs, .protein, .fat]) { n in
                    VStack(spacing: 2) { Text("\(Fmt.int(m[n])) \(n.unit)").lq(20, .bold, n.color); Text(n.short).lq(13, .regular, .mute) }.padding(.vertical, 16).frame(maxWidth: .infinity).background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
            }
            if let days = GoalMath.daysToGoal(p, from: p.startWeightKg) {
                Text(L("على هالمعدل توصل \(Fmt.num(p.goalWeightKg)) كغ تقريبًا في \(Day.date(Day.add(Day.key(), days)).ar(.dateTime.month(.wide).year()))")).lq(15).card(16)
            }
            Text(L("الأرقام تقدير عام وليست نصيحة طبية. بياناتك تنحفظ في جوالك")).lq(13, .regular, .mute)
        }
    }
    private func wayTile(_ w: WeightWay) -> some View {
        let on = way == w
        return Button { animate { p.goals = [w.goal] + p.goals.filter { Self.goals.contains($0) } } } label: {
            VStack(spacing: 10) {
                Icon(w.icon, 26).foregroundStyle(on ? Color.onBrand : .brand).frame(width: 56, height: 56)
                    .background(on ? Color.onBrand.opacity(0.18) : .brandSoft, in: Circle()).scaleEffect(on ? 1.08 : 1)
                Text(w.name).lq(16, .semi, on ? .onBrand : .ink).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 8).padding(.vertical, 18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(on ? Color.brand : .card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).rise(w.rawValue + 1)
    }
    /// The ruler stops at today's weight, so the goal can only lie on the side the user chose.
    @ViewBuilder private var goalWeight: some View {
        let now = p.startWeightKg, lose = way == .lose
        let edge = ((now + (lose ? -0.1 : 0.1)) * 10).rounded() / 10
        let v = Binding(get: { p.goalWeightKg }, set: { p.goalWeightKg = $0; aimed = true })
        ruler(L("كم الوزن اللي تبيه؟"), v, lose ? 25...edge : edge...300, L("كيلوغرام"), 0.1,
              lose ? L("لازم يكون أقل من وزنك الآن، \(Fmt.num(now)) كغ") : L("لازم يكون أكثر من وزنك الآن، \(Fmt.num(now)) كغ"))
        HStack(spacing: 8) {
            Icon(lose ? "arrow-down" : "arrow-up", 20)
            Text(lose ? L("تنزل \(Fmt.num(now - p.goalWeightKg)) كغ") : L("تزيد \(Fmt.num(p.goalWeightKg - now)) كغ")).font(.lq(16, .semi)).monospacedDigit()
        }
        .foregroundStyle(Color.brand).padding(.horizontal, 20).padding(.vertical, 10).background(Color.card, in: Capsule()).frame(maxWidth: .infinity).padding(.top, 8)
    }
    @ViewBuilder private func ruler(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ unit: String, _ s: Double, _ sub: String = L("اسحب المسطرة، وتقدر تعدله بعدين")) -> some View {
        title(t, sub)
        RulerField(value: v, range: r, step: s, unit: unit, label: t, size: 92).padding(.top, 44).padding(.horizontal, -24)
    }
}

extension WeightWay {
    var name: String { tr(goal) }
    var icon: String { switch self { case .lose: "arrow-down"; case .keep: "scales"; case .gain: "arrow-up" } }
}

enum WeeklyRate {
    static func name(_ r: Double) -> String { r < 0 ? L("أنزل \(Fmt.num(-r, 2)) كغ في الأسبوع") : L("أزيد \(Fmt.num(r, 2)) كغ في الأسبوع") }
}
