import SwiftUI
import LuqmaCore

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var step = 0
    @State private var p = Profile()
    private let last = 7

    private var valid: Bool {
        switch step {
        case 0: !p.name.trimmingCharacters(in: .whitespaces).isEmpty
        case 1: !p.goals.isEmpty
        case 4: GoalMath.age(birth: p.birth) >= 18
        case 5: (100...250).contains(p.heightCm) && (30...350).contains(p.startWeightKg) && (30...350).contains(p.goalWeightKg)
        default: true
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button { step -= 1 } label: { Image(systemName: "chevron.backward").frame(width: 44, height: 44) }
                    .opacity(step > 0 ? 1 : 0).disabled(step == 0).accessibilityLabel("رجوع")
                ProgressView(value: Double(step + 1), total: Double(last + 1))
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 8)
            ScrollView { VStack(alignment: .leading, spacing: 20) { page }.frame(maxWidth: .infinity, alignment: .leading).padding(24) }
                .scrollDismissesKeyboard(.interactively)
            Button { next() } label: { Text(step == last ? "ابدأ التسجيل" : "التالي").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                .buttonStyle(.borderedProminent).disabled(!valid).padding(24)
        }
        .background(Color.page)
        .animation(.default, value: step)
    }

    private func next() {
        if step == 2 || step < last {
            step += 1
            if step == 6 { p.weeklyKg = p.goalWeightKg < p.startWeightKg ? -0.5 : p.goalWeightKg > p.startWeightKg ? 0.25 : 0 }
        } else {
            let done = p
            model.change { try $0.setUp(done) }
            Task { await Reminders.ask() }
        }
    }

    private func title(_ t: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 6) { Text(t).font(.title.bold()); Text(s).foregroundStyle(.secondary) }
    }
    private func choice(_ t: String, _ detail: String? = nil, on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.body.weight(.semibold))
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? Color.brand : .secondary)
            }
            .multilineTextAlignment(.leading).padding(16).frame(minHeight: 56)
            .background(on ? Color.brand.opacity(0.12) : Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func toggle(_ list: WritableKeyPath<Profile, [String]>, _ v: String, max: Int) {
        if let i = p[keyPath: list].firstIndex(of: v) { p[keyPath: list].remove(at: i) } else if p[keyPath: list].count < max { p[keyPath: list].append(v) }
    }

    @ViewBuilder private var page: some View {
        switch step {
        case 0:
            title("حياك في لقمة", "وش نسميك؟")
            TextField("اسمك", text: $p.name).textContentType(.givenName).font(.title3).padding(16)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        case 1:
            title("وش أهدافك؟", "اختر لين 3 أهداف")
            ForEach(["أنزل وزني", "أثبت وزني", "أزيد وزني", "أبني عضل", "أحسّن أكلي", "أخطط وجباتي", "أزيد حركتي"], id: \.self) { g in
                choice(g, on: p.goals.contains(g)) { toggle(\.goals, g, max: 3) }
            }
        case 2:
            title("وش اللي وقف طريقك قبل؟", "اختياري، ويساعدنا نرتب لك النصائح")
            ForEach(["ضيق الوقت", "صعوبة الالتزام", "الجوع والرغبة بالأكل", "العزايم والمطاعم", "أكل صحي ما يعجبني", "أول مرة أجرب"], id: \.self) { g in
                choice(g, on: p.barriers.contains(g)) { toggle(\.barriers, g, max: 6) }
            }
        case 3:
            title("كيف نشاطك اليومي؟", "بدون حساب التمارين")
            ForEach(Activity.allCases) { a in choice(a.name, a.detail, on: p.activity == a) { p.activity = a } }
        case 4:
            title("عنك شوي", "نستخدمها لحساب احتياجك من السعرات")
            Picker("الجنس", selection: $p.sex) { Text("ذكر").tag(Sex.male); Text("أنثى").tag(Sex.female) }.pickerStyle(.segmented)
            DatePicker("تاريخ الميلاد", selection: $p.birth, in: ...Date(), displayedComponents: .date).datePickerStyle(.wheel).labelsHidden()
            if !valid { Text("حساب السعرات هنا للبالغين 18 سنة وفوق.").foregroundStyle(Color.over) }
        case 5:
            title("طولك ووزنك", "تقدر تعدلها بعدين")
            Card { NumberField(title: "الطول", value: $p.heightCm, unit: "سم"); Divider()
                NumberField(title: "الوزن الحالي", value: $p.startWeightKg, unit: "كغ"); Divider()
                NumberField(title: "الوزن المستهدف", value: $p.goalWeightKg, unit: "كغ") }
        case 6:
            title("هدفك الأسبوعي", "التغيير الهادي أسهل في الاستمرار")
            ForEach(WeeklyRate.options(from: p.startWeightKg, to: p.goalWeightKg), id: \.self) { r in
                choice(WeeklyRate.name(r), r == -0.5 ? "المقترح" : nil, on: p.weeklyKg == r) { p.weeklyKg = r }
            }
        default:
            let kcal = GoalMath.calories(p, weightKg: p.startWeightKg), m = GoalMath.macros(calories: kcal, split: .standard)
            title("خطتك جاهزة يا \(p.name)", "هدفك الصافي في اليوم")
            Card {
                Text("\(Fmt.int(kcal)) سعرة").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(Color.brand).minimumScaleFactor(0.6)
                ForEach([Nutrient.carbs, .protein, .fat]) { n in
                    HStack { Text(n.name); Spacer(); Text("\(Fmt.int(m[n])) غ").monospacedDigit().foregroundStyle(n.color) }
                }
            }
            if p.weeklyKg != 0, (p.goalWeightKg - p.startWeightKg) / p.weeklyKg > 0 {
                let weeks = Int(((p.goalWeightKg - p.startWeightKg) / p.weeklyKg).rounded(.up))
                Text("على هالمعدل توصل \(Fmt.num(p.goalWeightKg)) كغ تقريبًا في \(Day.date(Day.add(Day.key(), weeks * 7)).ar(.dateTime.month(.wide).year())).")
            }
            Text("الأرقام تقدير عام وليست نصيحة طبية. بياناتك تنحفظ في جوالك فقط.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

enum WeeklyRate {
    static func options(from a: Double, to b: Double) -> [Double] { b < a ? [-0.25, -0.5, -0.75, -1, 0] : b > a ? [0.25, 0.5, 0] : [0, -0.25, 0.25] }
    static func name(_ r: Double) -> String { r == 0 ? "أثبت على وزني" : "\(r < 0 ? "أنزل" : "أزيد") \(Fmt.num(abs(r), 2)) كغ في الأسبوع" }
}
