import SwiftUI
import LuqmaCore

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var step = 0
    @State private var ahead = true
    @State private var p = Profile()
    @State private var age = 28.0
    private let last = 9

    private var valid: Bool {
        switch step {
        case 0: !p.name.trimmingCharacters(in: .whitespaces).isEmpty
        case 1: !p.goals.isEmpty
        default: true
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.page.ignoresSafeArea()
            Sky(kind: step == last ? .coach : .morning).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Button { move(-1) } label: { Icon(Icon.back, 20).frame(width: 44, height: 44) }.buttonStyle(.press).opacity(step > 0 ? 1 : 0).disabled(step == 0).accessibilityLabel(L("رجوع"))
                    HStack(spacing: 6) { ForEach(0...last, id: \.self) { i in Capsule().fill(i <= step ? Color.brand : .brand.opacity(0.18)).frame(height: 5) } }
                        .accessibilityElement().accessibilityLabel(L("خطوة \(step + 1) من \(last + 1)"))
                    Button { Prefs.setLanguage(Lang.isEnglish ? "ar" : "en") } label: { Text(Lang.isEnglish ? "ع" : "EN").lq(15, .semi).frame(width: 44, height: 44) }.buttonStyle(.press).opacity(step == 0 ? 1 : 0).disabled(step != 0).accessibilityLabel(Lang.isEnglish ? "العربية" : "English")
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

    private func move(_ d: Int) { ahead = d > 0; animate(.spring(response: 0.5, dampingFraction: 0.88)) { step += d } }
    private func next() {
        guard step == last else {
            if step == 7 { p.weeklyKg = p.goalWeightKg < p.startWeightKg ? -0.5 : p.goalWeightKg > p.startWeightKg ? 0.25 : 0 }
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
    private static let goals = ["أنزل وزني", "أثبت وزني", "أزيد وزني", "أبني عضل", "أحسّن أكلي", "أخطط وجباتي", "أزيد حركتي"]
    private static let barriers = ["ضيق الوقت", "صعوبة الالتزام", "الجوع والرغبة بالأكل", "العزايم والمطاعم", "أكل صحي ما يعجبني", "أول مرة أجرب"]

    @ViewBuilder private var page: some View {
        switch step {
        case 0:
            HStack { Spacer(); Plate("kabsa", 210).rise(); Spacer() }.padding(.vertical, 6)
            title(L("حياك في لقمة"), L("وش نسميك؟"))
            TextField(L("اسمك"), text: $p.name).textContentType(.givenName).font(.lq(20, .semi)).submitLabel(.next).padding(.horizontal, 22).frame(minHeight: 60).background(Color.card, in: Capsule())
        case 1:
            title(L("وش أهدافك؟"), L("اختر لين 3 أهداف"))
            ForEach(Array(Self.goals.enumerated()), id: \.1) { i, g in choice(i, tr(g), on: p.goals.contains(g)) { toggle(\.goals, g, max: 3) } }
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
        case 7: ruler(L("كم الوزن اللي تبيه؟"), $p.goalWeightKg, 30...250, L("كيلوغرام"), 0.1)
        case 8:
            title(L("هدفك الأسبوعي"), L("التغيير الهادي أسهل في الاستمرار"))
            ForEach(Array(WeeklyRate.options(from: p.startWeightKg, to: p.goalWeightKg).enumerated()), id: \.1) { i, r in
                choice(i, WeeklyRate.name(r), r == -0.5 ? L("المقترح") : nil, on: p.weeklyKg == r) { p.weeklyKg = r }
            }
        default:
            let kcal = GoalMath.calories(p, weightKg: p.startWeightKg), m = GoalMath.macros(calories: kcal, split: .standard)
            title(L("خطتك جاهزة يا \(p.name)"), L("هدفك الصافي في اليوم"))
            Orb(eaten: 62, goal: 100, number: Fmt.big(kcal), value: kcal, caption: L("سعرة")).frame(maxWidth: .infinity).padding(.vertical, 12)
            HStack(spacing: 10) {
                ForEach([Nutrient.carbs, .protein, .fat]) { n in
                    VStack(spacing: 2) { Text("\(Fmt.int(m[n])) \(n.unit)").lq(20, .bold, n.color); Text(n.short).lq(13, .regular, .mute) }.padding(.vertical, 16).frame(maxWidth: .infinity).background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
            }
            if p.weeklyKg != 0, (p.goalWeightKg - p.startWeightKg) / p.weeklyKg > 0 {
                let weeks = Int(((p.goalWeightKg - p.startWeightKg) / p.weeklyKg).rounded(.up))
                Text(L("على هالمعدل توصل \(Fmt.num(p.goalWeightKg)) كغ تقريبًا في \(Day.date(Day.add(Day.key(), weeks * 7)).ar(.dateTime.month(.wide).year())).")).lq(15).card(16)
            }
            Text(L("الأرقام تقدير عام وليست نصيحة طبية. بياناتك تنحفظ في جوالك.")).lq(13, .regular, .mute)
        }
    }
    @ViewBuilder private func ruler(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ unit: String, _ s: Double) -> some View {
        title(t, L("اسحب المسطرة، وتقدر تعدله بعدين"))
        RulerField(value: v, range: r, step: s, unit: unit, label: t, size: 92).padding(.top, 44).padding(.horizontal, -24)
    }
}

enum WeeklyRate {
    static func options(from a: Double, to b: Double) -> [Double] { b < a ? [-0.25, -0.5, -0.75, -1, 0] : b > a ? [0.25, 0.5, 0] : [0, -0.25, 0.25] }
    static func name(_ r: Double) -> String { r == 0 ? L("أثبت على وزني") : r < 0 ? L("أنزل \(Fmt.num(-r, 2)) كغ في الأسبوع") : L("أزيد \(Fmt.num(r, 2)) كغ في الأسبوع") }
}
