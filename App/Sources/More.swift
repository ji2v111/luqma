import SwiftUI
import UniformTypeIdentifiers
import LuqmaCore

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    NavigationLink { ProfileView() } label: {
                        HStack(spacing: 16) {
                            Text(String(model.profile.name.prefix(1))).font(.lq(30, .bold)).frame(width: 68, height: 68).background(.white.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 1) { Text(model.profile.name).font(.lq(22, .bold)).lineLimit(1); Text(L("الهدف \(model.weight(model.profile.goalWeightKg))")).font(.lq(14)).opacity(0.85) }
                            Spacer(); Icon(Icon.forward, 18)
                        }
                        .foregroundStyle(.white).padding(20).background(LinearGradient(colors: [Color.leaf, Color.forest], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                    }
                    .buttonStyle(.press).rise()
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                        tile("target", L("الأهداف"), 0) { GoalsView() }
                        tile("chart-pie-slice", L("التغذية"), 1) { NutritionView() }
                        tile("book-open", L("مكتبتي"), 2) { LibraryView() }
                        tile("chart-line-up", L("التقرير الأسبوعي"), 3) { DigestView(days: Day.last(7)) }
                    }
                    group {
                        link("heart", L("المفضلة")) { FavouritesView() }; hair
                        Button { sheet = .fasting } label: { row("timer", L("الصيام المتقطع")) }.buttonStyle(.press); hair
                        Button { sheet = .glp1 } label: { row("syringe", L("متابعة GLP-1")) }.buttonStyle(.press); hair
                        link("sneaker-move", L("الخطوات")) { StepsView() }; hair
                        link("bell", L("التذكيرات")) { RemindersView() }
                    }
                    group {
                        link("gear", L("الإعدادات")) { SettingsView() }; hair
                        link("export", L("التصدير والنسخ الاحتياطي")) { DataView() }; hair
                        link("info", L("عن التطبيق ومصادر البيانات")) { AboutView() }
                    }
                }
                .padding(18)
            }
            .background(Color.page).titled(L("المزيد")).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
            .popup(item: $sheet) { SheetView(sheet: $0) }
        }
        .font(.lq(16)).foregroundStyle(Color.ink).presentationCornerRadius(38).feedback()
    }
    private var hair: some View { Color.line.frame(height: 1).padding(.leading, 52) }
    private func group(@ViewBuilder _ c: () -> some View) -> some View { VStack(spacing: 0) { c() }.padding(.horizontal, 16).padding(.vertical, 6).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous)) }
    private func row(_ icon: String, _ t: String) -> some View { HStack(spacing: 12) { Round(icon, 40); Text(t).lq(16, .medium, .ink); Spacer(); Icon(Icon.forward, 15).foregroundStyle(Color.mute) }.padding(.vertical, 9).contentShape(Rectangle()) }
    private func link(_ icon: String, _ t: String, @ViewBuilder _ to: @escaping () -> some View) -> some View { NavigationLink { to() } label: { row(icon, t) }.buttonStyle(.press) }
    private func tile(_ icon: String, _ t: String, _ i: Int, @ViewBuilder _ to: @escaping () -> some View) -> some View {
        NavigationLink { to() } label: {
            VStack(alignment: .leading) { Round(icon, 46); Spacer(minLength: 10); Text(t).lq(16, .semi, .ink).multilineTextAlignment(.leading) }.padding(18).frame(maxWidth: .infinity, minHeight: 128, alignment: .leading).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press).rise(i + 1)
    }
}

struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var p = Profile()
    var body: some View {
        LQForm {
            TextField(L("الاسم"), text: $p.name)
            Picker(L("الجنس"), selection: $p.sex) { Text(L("ذكر")).tag(Sex.male); Text(L("أنثى")).tag(Sex.female) }
            DatePicker(L("تاريخ الميلاد"), selection: $p.birth, in: ...(Day.calendar.date(byAdding: .year, value: -18, to: Date()) ?? Date()), displayedComponents: .date)
            NumberField(title: L("الطول"), value: $p.heightCm, unit: L("سم"))
        }
        .titled(L("الملف الشخصي")).onAppear { p = model.profile }
        .onDisappear { if p != model.profile, (100...250).contains(p.heightCm), !p.name.isEmpty { let x = p; model.change { try $0.update(profile: x) } } }
    }
}

struct GoalsView: View {
    @Environment(AppModel.self) private var model
    @State private var goalW = 0.0
    @State private var kcal = 0.0
    @State private var c = 50
    @State private var p = 20
    @State private var f = 30
    var body: some View {
        let prof = model.profile, st = model.settings
        LQForm {
            weight(prof, st)
            Section {
                NumberField(title: L("السعرات اليومية"), value: $kcal, unit: L("سعرة"))
                if model.settings.customCalories != nil { Button(L("ارجع للحساب التلقائي (\(Fmt.int(model.journal.suggestedCalories)))")) { model.change { try $0.recalculate() }; kcal = model.journal.suggestedCalories } }
                if kcal > 0, kcal < GoalMath.minimum(prof.sex) { Text(L("أقل من \(Fmt.int(GoalMath.minimum(prof.sex))) سعرة ما ننصح به بدون إشراف طبي")).foregroundStyle(Color.over) }
            } header: { Text(L("السعرات")) }
            tuning(st)
            Section {
                stepper(L("كربوهيدرات"), $c, 4); stepper(L("بروتين"), $p, 4); stepper(L("دهون"), $f, 9)
                if c + p + f != 100 { Text(L("المجموع \(c + p + f)% ولازم يكون 100%")).foregroundStyle(Color.over) }
                Toggle(L("بروتين حسب وزني إذا أتمرن مقاومة"), isOn: Binding(get: { st.proteinByWeight ?? (st.split == .standard) }, set: { v in model.set { $0.proteinByWeight = v } }))
                if st.tunedProtein != nil { LabeledContent(L("هدف البروتين الآن"), value: Fmt.int(model.journal.goal(on: Day.key()).base[.protein]) + " " + L("غ")) }
            } header: { Text(L("الماكروز")) } footer: { Text(L("مع تمارين المقاومة نرفع البروتين إلى 1.6 غ لكل كيلو من وزنك، بحد أعلى 35% من السعرات")).font(.lq(13)) }
            Section {
                NavigationLink(L("أهداف مختلفة لكل يوم")) { WeekdayGoalsView() }
                NavigationLink(L("تقسيم السعرات على الوجبات")) { MealGoalsView() }
                NavigationLink(L("أهداف العناصر الأخرى")) { NutrientGoalsView() }
                Toggle(L("أضف سعرات التمرين للهدف"), isOn: bind(\.addExerciseCalories)); Toggle(L("احسب سعرات الخطوات"), isOn: bind(\.countStepCalories))
            } footer: { Text(L("الخطوات تنحسب بعد خصم اللي يغطيه مستوى نشاطك")) }
        }
        .titled(L("الأهداف"))
        .onAppear { showGoal(); kcal = model.settings.customCalories ?? model.journal.suggestedCalories; let s = model.settings.split; (c, p, f) = (s.carbs, s.protein, s.fat) }
        .onDisappear(perform: save)
    }
    private func weight(_ prof: Profile, _ st: AppSettings) -> some View {
        let now = model.read(prof.startWeightKg) { try $0.weight() }, way = WeightWay(rate: prof.weeklyKg)
        return Section(L("الوزن")) {
            Picker(L("هدف الوزن"), selection: Binding(get: { way }, set: { w in edit { $0.aim(w, now: now) }; showGoal() })) { ForEach(WeightWay.allCases) { Text($0.name).tag($0) } }
            LabeledContent(L("البداية"), value: model.weight(prof.startWeightKg)); LabeledContent(L("الحالي"), value: model.weight(now))
            if way != .keep {
                NumberField(title: L("المستهدف"), value: $goalW, unit: model.weightUnit).id(way)
                goalNote(way, now)
                Picker(L("الهدف الأسبوعي"), selection: Binding(get: { prof.weeklyKg }, set: { v in edit { $0.weeklyKg = v } })) {
                    ForEach(way.rates + (way.rates.contains(prof.weeklyKg) ? [] : [prof.weeklyKg]), id: \.self) { Text(WeeklyRate.name($0)).tag($0) } }
            }
            Picker(L("مستوى النشاط"), selection: Binding(get: { prof.activity }, set: { v in edit { $0.activity = v } })) { ForEach(Activity.allCases) { Text($0.name).tag($0) } }
            if let d = GoalMath.daysToGoal(prof, from: now, tuned: st.tunedCalories) { LabeledContent(L("الوصول المتوقع"), value: Day.date(Day.add(Day.key(), d)).ar(.dateTime.month(.wide).year())) }
        }
    }
    /// Says why a goal weight on the wrong side is not kept, or that the goal has been reached.
    @ViewBuilder private func goalNote(_ way: WeightWay, _ now: Double) -> some View {
        let g = model.kilograms(goalW)
        if (30...350).contains(g), !way.fits(g, now: now) {
            if abs(g - model.profile.goalWeightKg) <= 0.06 { Text(L("وصلت وزنك المستهدف. اكتب رقم جديد أو اختر أثبت وزني")).foregroundStyle(Color.brand) }
            else { Text(way == .lose ? L("هدفك تنزل وزنك، فلازم يكون المستهدف أقل من \(model.weight(now)). ما انحفظ الرقم") : L("هدفك تزيد وزنك، فلازم يكون المستهدف أكثر من \(model.weight(now)). ما انحفظ الرقم")).foregroundStyle(Color.over) }
        }
    }
    private func showGoal() { goalW = (model.weightValue(model.profile.goalWeightKg) * 10).rounded() / 10 }
    private func tuning(_ st: AppSettings) -> some View {
        let k = Int(st.tunedCalories)
        return Section {
            Toggle(L("صحّح السعرات من سجلي"), isOn: Binding(get: { st.useTuning }, set: { v in
                let auto = kcal == model.journal.suggestedCalories
                model.set { $0.useTuning = v }
                if auto { kcal = model.journal.suggestedCalories }
            }))
            if st.useTuning { LabeledContent(L("التصحيح الحالي"), value: k == 0 ? L("ما فيه بعد") : "\u{200E}" + (k > 0 ? "+" : "−") + "\(abs(k)) " + L("سعرة")) }
        } footer: { Text(L("كل أسبوع نقارن أكلك المسجل بتغيّر وزنك ونعدّل الهدف. يحتاج 14 يوم مسجل و4 قياسات وزن خلال 4 أسابيع")).font(.lq(13)) }
    }
    private func bind(_ k: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> { Binding(get: { model.settings[keyPath: k] }, set: { v in model.set { $0[keyPath: k] = v } }) }
    private func stepper(_ t: String, _ v: Binding<Int>, _ k: Double) -> some View {
        Stepper(value: v, in: 0...100, step: 5) { HStack { Text(t); Spacer(); Text(L("\(v.wrappedValue)%، \(Fmt.int(kcal * Double(v.wrappedValue) / 100 / k))غ")).lq(14, .regular, .mute) } }
    }
    /// Changing the plan goes back to the calculated calories.
    private func edit(_ change: (inout Profile) -> Void) {
        var x = model.profile; change(&x); let n = x
        model.change { try $0.update(profile: n); try $0.recalculate() }
        kcal = model.journal.suggestedCalories
    }
    private func save() {
        let s = MacroSplit(carbs: c, protein: p, fat: f), k = kcal, auto = model.journal.suggestedCalories, g = model.kilograms(goalW)
        if s.isValid, s != model.settings.split { model.set { $0.split = s } }
        if (800...10000).contains(k), k != (model.settings.customCalories ?? auto) { model.set { $0.customCalories = k == auto ? nil : k } }
        if (30...350).contains(g), abs(g - model.profile.goalWeightKg) > 0.06 {
            var x = model.profile
            let way = WeightWay(rate: x.weeklyKg), now = model.read(x.startWeightKg) { try $0.weight() }
            guard way != .keep, way.fits(g, now: now) else { return }
            x.goalWeightKg = g; let n = x; model.change { try $0.update(profile: n) }
        }
    }
}

struct WeekdayGoalsView: View {
    @Environment(AppModel.self) private var model
    private let names = [L("الأحد"), L("الاثنين"), L("الثلاثاء"), L("الأربعاء"), L("الخميس"), L("الجمعة"), L("السبت")]
    var body: some View {
        LQForm { ForEach(1...7, id: \.self) { d in
            let on = model.settings.weekdayGoals[d]
            Section {
                Toggle(names[d - 1], isOn: Binding(get: { on != nil }, set: { v in model.set { s in s.weekdayGoals[d] = v ? DailyGoal(calories: s.customCalories ?? model.journal.suggestedCalories, split: s.split) : nil } }))
                if let g = on { NumberField(title: L("السعرات"), value: Binding(get: { g.calories }, set: { v in if (800...10000).contains(v) { model.set { $0.weekdayGoals[d]?.calories = v } } }), unit: L("سعرة")) }
            }
        } }
        .titled(L("أهداف الأيام"))
    }
}

struct MealGoalsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let names = model.settings.mealNames, p = model.settings.mealPercents, on = p.count == names.count
        LQForm {
            Toggle(L("هدف لكل وجبة"), isOn: Binding(get: { on }, set: { v in model.set { $0.mealPercents = v ? Self.even(names.count) : [] } }))
            if on { Section { ForEach(names.indices, id: \.self) { i in Stepper(value: Binding(get: { p[i] }, set: { v in model.set { $0.mealPercents[i] = v } }), in: 0...100, step: 5) { LabeledContent(tr(names[i]), value: L("\(p[i])%")) } } }
                footer: { let t = p.reduce(0, +); Text(t == 100 ? L("يطلع هدف كل وجبة في اليوميات") : L("المجموع \(t)% ولازم يكون 100% عشان يطلع في اليوميات")) } }
        }
        .titled(L("أهداف الوجبات"))
    }
    static func even(_ n: Int) -> [Int] { switch n { case 4: [25, 35, 30, 10]; case 3: [30, 40, 30]; default: (0..<n).map { $0 == 0 ? 100 - (100 / n) * (n - 1) : 100 / n } } }
}

struct NutrientGoalsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let g = model.journal.goal(on: Day.key()).base
        LQForm {
            Section { ForEach(Nutrient.allCases.filter { ![.calories, .carbs, .protein, .fat].contains($0) }) { n in
                NumberField(title: n.name, value: Binding(get: { g[n] }, set: { v in if abs(v - g[n]) > 0.01 { model.set { $0.nutrientGoals[n.rawValue] = v } } }), unit: n.unit) } }
            Button(L("ارجع للقيم الأصلية")) { model.set { $0.nutrientGoals = [:] } }.action().disabled(model.settings.nutrientGoals.isEmpty)
        }
        .titled(L("أهداف العناصر"))
    }
}

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        LQForm {
            Section(L("وجباتي")) { ForEach(model.read([SavedMeal]()) { try $0.store.all(SavedMeal.self) }) { m in NavigationLink(m.name) { SavedMealEditor(meal: m) }.swipeActions { del(m) } }
                NavigationLink { SavedMealEditor(meal: SavedMeal(name: "", items: [])) } label: { Label(L("وجبة جديدة"), image: "icon-plus") } }
            Section(L("وصفاتي")) { ForEach(model.read([Recipe]()) { try $0.store.all(Recipe.self) }) { r in NavigationLink(r.name) { if r.by == Ask.chat { RecipeDetail(item: CatalogRecipe(own: r)).covers() } else { RecipeEditor(recipe: r) } }.swipeActions { del(r) } }
                NavigationLink { RecipeEditor(recipe: Recipe(name: "", servings: 1, ingredients: [])) } label: { Label(L("وصفة جديدة"), image: "icon-plus") }
                NavigationLink { RecipeImportView() } label: { Label(L("استيراد من رابط"), image: "icon-link") } }
            Section(L("أغذيتي")) { ForEach(model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }) { f in NavigationLink(f.food.name) { CreateFoodView(editing: f.food) }.swipeActions { del(f) } }
                NavigationLink { CreateFoodView() } label: { Label(L("صنف جديد"), image: "icon-plus") } }
            Section(L("جداول التمارين")) { ForEach(model.read([Routine]()) { try $0.store.all(Routine.self) }) { r in NavigationLink(r.name) { RoutineEditor(r: r) }.swipeActions { del(r) } }
                NavigationLink { RoutineEditor(r: Routine(name: "", exercises: [])) } label: { Label(L("جدول جديد"), image: "icon-plus") } }
        }
        .titled(L("مكتبتي"))
    }
    private func del<T: Record>(_ r: T) -> some View { Button(L("حذف"), role: .destructive) { model.change { try $0.store.delete(r) } } }
}

struct StepsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        LQForm {
            NumberField(title: L("هدف الخطوات"), value: Binding(get: { Double(model.settings.stepGoal) }, set: { v in if (100...100000).contains(v) { model.set { $0.stepGoal = Int(v) } } }))
            if Steps.shared.denied { Text(L("الوصول للحركة مقفل. فعّله من إعدادات الآيفون ثم لقمة")).foregroundStyle(Color.over) }
            Section {
                NavigationLink { ShortcutGuide() } label: { VStack(alignment: .leading, spacing: 2) { Text(L("طريقة تجهيز الاختصار")); Text(L("خطوة بخطوة بالصور")).lq(14, .regular, .mute) } }
            } header: { Text(L("خطوات الساعة من صحتي")) } footer: { Text(L("خطوات الآيفون تنقرأ لحالها. إذا تلبس ساعة سوّ اختصارًا مرة وحدة، وبعدها توصل خطواتها كل ما فتحت لقمة")).font(.lq(13)) }
            Section(L("آخر 7 أيام")) { ForEach(Day.last(7).reversed(), id: \.self) { d in LabeledContent(dayTitle(d), value: "\(model.summary(d).log.steps)") } }
        }
        .titled(L("الخطوات")).refreshable { await Steps.shared.sync(model) }
    }
}

struct RemindersView: View {
    @Environment(AppModel.self) private var model
    @State private var title = L("سجّل وجبتك")
    @State private var time = Date()
    @State private var weekday = 0
    @State private var denied = false
    var body: some View {
        LQForm {
            Section(L("تذكير جديد")) {
                TextField(L("النص"), text: $title); DatePicker(L("الوقت"), selection: $time, displayedComponents: .hourAndMinute)
                Picker(L("التكرار"), selection: $weekday) { Text(L("كل يوم")).tag(0); ForEach(Array([L("الأحد"), L("الاثنين"), L("الثلاثاء"), L("الأربعاء"), L("الخميس"), L("الجمعة"), L("السبت")].enumerated()), id: \.offset) { Text(L("كل \($1)")).tag($0 + 1) } }
                Button(L("إضافة")) { Task {
                    guard await Reminders.ask() else { denied = true; return }
                    let c = Calendar.current.dateComponents([.hour, .minute], from: time)
                    update { $0.append(Reminder(title: title, hour: c.hour ?? 9, minute: c.minute ?? 0, weekday: weekday == 0 ? nil : weekday)) }
                } }.action().disabled(title.isEmpty)
                if denied { Text(L("الإشعارات مقفلة. فعّلها من إعدادات الآيفون")).foregroundStyle(Color.over) }
            }
            Section { ForEach(model.settings.reminders) { r in
                Toggle(isOn: Binding(get: { r.enabled }, set: { v in update { l in if let i = l.firstIndex(where: { $0.id == r.id }) { l[i].enabled = v } } })) {
                    VStack(alignment: .leading) { Text(tr(r.title)); Text(String(format: "%02d:%02d", r.hour, r.minute)).lq(14, .regular, .mute) } }
            }.onDelete { i in update { $0.remove(atOffsets: i) } } }
        }
        .titled(L("التذكيرات"))
    }
    private func update(_ f: (inout [Reminder]) -> Void) { model.set { f(&$0.reminders) }; Reminders.schedule(model.settings.reminders) }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var names: [String] = []
    @AppStorage("lang") private var lang = Prefs.systemLanguage
    @AppStorage("theme") private var theme = 0
    /// The names as they were first shown; the language may change before they are saved.
    @State private var shown: [String] = []
    var body: some View {
        LQForm {
            Section(L("المظهر واللغة")) {
                Picker(L("اللغة"), selection: Binding(get: { lang }, set: { l in save(); Prefs.setLanguage(l) })) { Text("العربية").tag("ar"); Text("English").tag("en") }.pickerStyle(.segmented)
                Picker(L("المظهر"), selection: $theme) { Text(L("تلقائي")).tag(0); Text(L("فاتح")).tag(1); Text(L("داكن")).tag(2) }.pickerStyle(.segmented)
            }
            Section {
                ForEach(names.indices, id: \.self) { i in TextField(L("وجبة \(i + 1)"), text: Binding(get: { names.indices.contains(i) ? names[i] : "" }, set: { if names.indices.contains(i) { names[i] = $0 } })) }
                if names.count < 6 { Button(L("إضافة وجبة"), image: ImageResource(name: "icon-plus", bundle: .main)) { names.append(L("وجبة \(names.count + 1)")) }.action() }
                if names.count > 4 { Button(L("حذف آخر وجبة"), role: .destructive) { names.removeLast() }.action(.over) }
            } header: { Text(L("أسماء الوجبات")) } footer: { Text(L("من 4 إلى 6 وجبات")) }
            Section(L("اليوميات")) { toggle(L("إظهار وقت التسجيل"), \.showTimestamps); toggle(L("صافي الكارب بدل الكارب"), \.netCarbs); toggle(L("إظهار الصيام في اليوم"), \.showFasting); toggle(L("إظهار GLP-1 في اليوم"), \.showGLP1) }
            Section(L("الماء")) { number(L("الهدف اليومي"), \.waterGoalMl, 250...10000); number(L("حجم الكوب"), \.cupMl, 50...2000) }
            Section(L("الوحدات")) { toggle(L("الوزن بالرطل"), \.usePounds); toggle(L("الطاقة بالكيلوجول"), \.useKilojoules) }
            Section {
                Toggle(L("شارك وصفات المدرب اللي أضيفها"), isOn: Binding(get: { model.shared.gives }, set: { model.shared.give($0) }))
                Toggle(L("جيب وصفات جديدة كل يوم"), isOn: Binding(get: { model.shared.takes }, set: { model.shared.take($0) }))
            } header: { Text(L("وصفات الناس")) } footer: { Text(L("الوصفة تنرسل لحالها: اسمها ومقاديرها وخطواتها. ما ينرسل اسمك ولا حسابك ولا أي شي من يومياتك، والوصفات اللي تكتبها بنفسك ما تنرسل")) }
            Section {
                NavigationLink { AdvancedView() } label: { HStack(spacing: 12) { Round("link", 38); VStack(alignment: .leading, spacing: 1) { Text(L("إعدادات متقدمة")).font(.lq(16, .semi)); Text(L("ربط Claude ومزودو الذكاء الاصطناعي")).lq(13, .regular, .mute) } } }
            }
        }
        .titled(L("الإعدادات"))
        .onAppear { names = model.settings.mealNames.map(tr); shown = names }
        .onDisappear(perform: save)
    }
    private func save() {
        // Names left as shown keep their stored form, so the default ones still follow the language.
        let old = model.settings.mealNames
        let n = names.enumerated().map { i, t in old.indices.contains(i) && shown.indices.contains(i) && t == shown[i] ? old[i] : t.trimmingCharacters(in: .whitespaces).isEmpty ? L("وجبة \(i + 1)") : t }
        if !n.isEmpty, n != old { model.set { $0.mealNames = n; if $0.mealPercents.count != n.count { $0.mealPercents = [] } } }
    }
    private func toggle(_ t: String, _ k: WritableKeyPath<AppSettings, Bool>) -> some View { Toggle(t, isOn: Binding(get: { model.settings[keyPath: k] }, set: { v in model.set { $0[keyPath: k] = v } })) }
    private func number(_ t: String, _ k: WritableKeyPath<AppSettings, Double>, _ r: ClosedRange<Double>) -> some View {
        NumberField(title: t, value: Binding(get: { model.settings[keyPath: k] }, set: { v in if r.contains(v), v != model.settings[keyPath: k] { model.set { $0[keyPath: k] = v } } }), unit: L("مل"))
    }
}

/// The connector, the server and the AI services: everything that leaves the phone starts here.
struct AdvancedView: View {
    @Environment(AppModel.self) private var model
    @State private var address = ""
    @State private var busy = false
    @State private var leaving = false
    @State private var asking = false
    @State private var code = ""
    @State private var secret = ""
    var body: some View {
        let c = model.cloud
        LQForm {
            if let l = c.link {
                Section {
                    HStack(spacing: 14) { Round("check", 46, fill: .brand, tint: .onBrand); VStack(alignment: .leading, spacing: 1) { Text(L("السيرفر مربوط")).font(.lq(17, .semi)); Text(URL(string: l.base)?.host ?? l.base).lq(13, .regular, .mute) } }.padding(.vertical, 4)
                    Button { UIPasteboard.general.string = l.connector; model.show(L("انتسخ رابط الموصل")) } label: { HStack { Icon("copy", 19); Text(L("انسخ رابط الموصل")).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) }
                    Link(destination: URL(string: "https://claude.ai/customize/connectors")!) { HStack { Icon("sparkle", 19); Text(L("افتح موصلات Claude")).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) }
                    Button(L("زامن الآن")) { Task { await c.sync() } }.action().disabled(c.syncing || !c.online)
                    if let e = c.error { Text(e).lq(14, .regular, .over) }
                    if c.locked { Button(L("اكتب رمزك السري")) { asking = true }.action() }
                    Button(L("فصل السيرفر"), role: .destructive) { leaving = true }.action(.over)
                } header: { Text(L("الربط مع Claude")) } footer: { Text(L("باقي خطوة: انسخ الرابط، وفي Claude اضغط Add ثم Add custom connector والصقه. الرابط سري: أي شخص معه يقدر يقرأ يومياتك")).font(.lq(13)) }
                Section(L("وش يطلع من الجوال")) {
                    fact("clock", L("آخر 7 أيام فقط من الأكل والتمارين والماء والصيام والوزن")); fact("image", L("الصور تنحذف أول ما يقراها Claude أو بعد 24 ساعة")); fact("trash", L("السيرفر يمسح كل شي إذا ما استخدمته أسبوع")); fact("user", L("صور التقدم وإبر GLP-1 ما تطلع من جوالك أبدًا"))
                }
            } else {
                Section {
                    field(1, L("عنوان سيرفرك")) { TextField("", text: $address, prompt: Text(verbatim: "luqma.your-name.workers.dev").foregroundStyle(Color.mute)).keyboardType(.URL).textContentType(.URL).accessibilityLabel(L("عنوان سيرفرك")) }
                    field(2, L("رمزك السري")) { SecureField("", text: $secret, prompt: Text(verbatim: "OWNER_CODE").foregroundStyle(Color.mute)).textContentType(.password).accessibilityLabel(L("رمزك السري")) }
                    if let e = c.error { Text(e).lq(14, .regular, .over) }
                    Button { connect(address, secret.trimmingCharacters(in: .whitespacesAndNewlines)) } label: { HStack(spacing: 9) { if busy { Loader(size: 24) } else { Icon("link", 19) }; Text(busy ? L("نتأكد من السيرفر") : L("اربط السيرفر")).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) }.disabled(busy || address.isEmpty)
                } header: { Text(L("اربط سيرفرك مع Claude")) } footer: { Text(L("الرمز السري هو اللي حطيته في Cloudflare باسم OWNER_CODE. بعد الربط يطلع لك رابط الموصل، تنسخه وتلصقه في Claude")).font(.lq(13)) }
                Section { Link(L("ما عندك سيرفر؟ سوّه بالخطوات"), destination: URL(string: "https://github.com/ji2v111/luqma/blob/main/docs/DEPLOY-CLOUDFLARE\(Lang.isEnglish ? ".en" : "").md")!).action() } footer: { Text(L("السيرفر مجاني على حسابك في Cloudflare. بدون الربط كل شي يشتغل ويبقى في جهازك")).font(.lq(13)) }
                Section(L("عندك جهاز ثاني مربوط؟")) { Text(L("الصق رابط الموصل حقه في خانة العنوان، وتطلع نفس اليوميات على الجهازين. ينتقل آخر 7 أيام")).lq(14, .regular, .mute) }
            }
            Section {
                NavigationLink { AIView() } label: {
                    HStack(spacing: 12) {
                        if let a = model.ai.active { AIBadge(id: a.id, size: 38) } else { Round("sparkle", 38) }
                        VStack(alignment: .leading, spacing: 1) { Text(L("مزودو الذكاء الاصطناعي")).font(.lq(16, .semi)); Text(model.ai.active?.title ?? L("لا يوجد")).lq(13, .regular, .mute) }
                    }
                }
            } header: { Text(L("الذكاء الاصطناعي داخل التطبيق")) } footer: { Text(L("يشغّل سؤال المدرب وقراءة صور الوجبات والملصقات فورًا، بمفتاحك من أي مزود")).font(.lq(13)) }
        }
        .titled(L("إعدادات متقدمة")).navigationBarTitleDisplayMode(.inline)
        .alert(L("اكتب رمزك السري"), isPresented: $asking) {
            SecureField(L("الرمز السري"), text: $code)
            Button(L("اربط")) { let t = code.trimmingCharacters(in: .whitespacesAndNewlines); code = ""; if !t.isEmpty { connect(c.link?.connector ?? address, t) } }
            Button(L("إلغاء"), role: .cancel) { code = "" }
        } message: { Text(L("نفس الرمز السري اللي حطيته في Cloudflare باسم OWNER_CODE. تكتبه مرة وحدة لكل جهاز")) }
        .confirmationDialog(L("نفصل السيرفر ونمسح بياناتك منه؟ يومياتك تبقى في جوالك"), isPresented: $leaving, titleVisibility: .visible) {
            Button(L("افصل وامسح"), role: .destructive) { Task { if await !c.disconnect() { model.alert = L("انفصل الجوال، بس ما وصلنا للسيرفر عشان نمسح. ينمسح لحاله بعد أسبوع") } } }
        }
    }
    private func field(_ n: Int, _ t: String, @ViewBuilder _ input: () -> some View) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: "\(n)").lq(14, .bold, .brand).frame(width: 30, height: 30).background(Color.brandSoft, in: Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) { Text(t).lq(13, .semi, .mute).accessibilityHidden(true); input().textInputAutocapitalization(.never).autocorrectionDisabled().environment(\.layoutDirection, .leftToRight) }
        }
        .padding(.vertical, 4)
    }
    private func connect(_ text: String, _ code: String = "") {
        busy = true
        Task {
            if await model.cloud.connect(text, code: code) { model.show(L("انربط السيرفر")); address = ""; secret = "" }
            busy = false
        }
    }
    private func fact(_ icon: String, _ t: String) -> some View { HStack(spacing: 12) { Icon(icon, 20).foregroundStyle(Color.brand); Text(t).font(.lq(14)) } }
}

/// Opens a saved copy. Used in the settings and on the first screen of a new install.
struct RestoreButton: View {
    @Environment(AppModel.self) private var model
    var title: String
    /// There is data here already, so ask before replacing it.
    var replacing = true
    @State private var importing = false
    @State private var pending: Data?
    var body: some View {
        Button { importing = true } label: { HStack { Icon("arrows-clockwise", 19); Text(title).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
                guard let u = try? r.get() else { return }
                let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
                guard let d = try? Data(contentsOf: u) else { model.alert = L("ما قدرنا نفتح الملف"); return }
                if replacing { pending = d } else { model.restore(d) }
            }
            .confirmationDialog(L("الاستعادة تستبدل كل بياناتك الحالية"), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible, presenting: pending) { d in
                Button(L("استبدال"), role: .destructive) { model.restore(d) }
            }
    }
}
/// Makes the copy, then hands it to the share sheet, where Files is one of the choices.
struct BackupButton: View {
    @Environment(AppModel.self) private var model
    var done: () -> Void = {}
    @State private var file: URL?
    @State private var saving = false
    @State private var saved = false
    var body: some View {
        Button {
            let u = URL.temporaryDirectory.appending(path: "luqma-\(Day.key()).json")
            do { try model.backup().write(to: u, options: .atomic); file = u; saving = true } catch { model.alert = sentences(L("ما قدرنا نجهز الملف"), error.localizedDescription) }
        } label: { HStack { Icon(saved ? "check" : "export", 19); Text(saved ? L("انحفظت النسخة") : L("حفظ النسخة")).font(.lq(16, .semi)) }.foregroundStyle(Color.brand) }
            .fileMover(isPresented: $saving, file: file) { r in if case .success = r { saved = true; done() } }
    }
}

struct DataView: View {
    @Environment(AppModel.self) private var model
    @State private var from = Day.date(Day.add(Day.key(), -30))
    @State private var to = Date()
    @State private var files: [URL] = []
    var body: some View {
        LQForm {
            Section { BackupButton(); RestoreButton(title: L("استعادة من نسخة")) } header: { Text(L("نسخة احتياطية")) }
                footer: { Text(L("ملف واحد فيه كل بياناتك وصور تقدمك، يفتح في لقمة على الويب وعلى الآيفون. احفظه في iCloud Drive قبل ما تحذف التطبيق")).font(.lq(13)) }
            Section {
                DatePicker(L("من"), selection: $from, displayedComponents: .date); DatePicker(L("إلى"), selection: $to, displayedComponents: .date)
                Button(L("تجهيز الملفات")) { files = write((try? model.journal.csv(from: Day.key(from), to: Day.key(to))) ?? []) }.action()
                if !files.isEmpty { ShareLink(L("مشاركة الملفات"), items: files).action() }
            } header: { Text(L("تصدير CSV")) } footer: { Text(L("جداول تفتح في Excel. للعرض فقط، ما ترجع للتطبيق")).font(.lq(13)) }
            Section { NavigationLink { EraseView() } label: { HStack { Icon("trash", 19); Text(L("حذف بياناتك من الجهاز")).font(.lq(16, .semi)) }.foregroundStyle(Color.over) } }
        }
        .titled(L("بياناتك"))
    }
    private func write(_ f: [(name: String, text: String)]) -> [URL] {
        f.compactMap { f in let u = URL.temporaryDirectory.appending(path: f.name); do { try Data(f.text.utf8).write(to: u); return u } catch { model.alert = L("ما قدرنا نجهز الملف"); return nil } }
    }
}

/// Save a copy, then delete everything from this phone.
struct EraseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var saved = false
    @State private var asking = false
    @State private var busy = false
    var body: some View {
        let e = model.read([DiaryEntry]()) { try $0.store.all(DiaryEntry.self) }, m = model.read([BodyMeasure]()) { try $0.store.all(BodyMeasure.self) }
        let own = model.read(0) { try $0.store.all(Recipe.self).count + $0.store.all(SavedMeal.self).count + $0.store.all(CustomFood.self).count }
        LQForm {
            Section(L("وش ينحذف")) {
                line("fork-knife", L("الأكل المسجل"), L("\(Fmt.int(Double(e.count))) تسجيل في \(Fmt.int(Double(Set(e.map(\.date)).count))) يوم"))
                line("scales", L("القياسات وصور التقدم"), L("\(Fmt.int(Double(m.count))) قياس و\(Fmt.int(Double(m.filter { $0.photo != nil }.count))) صورة"))
                line("book-open", L("وصفاتك ووجباتك وأصنافك"), "\(own)")
                HStack(spacing: 14) { Round("link", 40); Text(L("المفاتيح والربط والإعدادات")).lq(15, .semi) }
            }
            Section { BackupButton { saved = true } } header: { Text(L("1. احفظ نسخة")) } footer: { Text(L("ملف واحد فيه كل شي ما عدا مفاتيح الذكاء الاصطناعي. لقمة تقرأه وترجّع لك بياناتك على أي جهاز")).font(.lq(13)) }
            Section { Button { asking = true } label: { HStack { if busy { Loader(size: 24, look: .plain(.over)) } else { Icon("trash", 19) }; Text(L("حذف نهائي")).font(.lq(16, .semi)) }.foregroundStyle(Color.over) }.disabled(busy) }
                header: { Text(L("2. احذف من الجهاز")) } footer: { Text(L("التطبيق نفسه يبقى، ويرجع كأنه جديد")).font(.lq(13)) }
        }
        .titled(L("حذف بياناتك")).navigationBarTitleDisplayMode(.inline)
        .alert(L("ينحذف كل شي من هالجهاز نهائيًا"), isPresented: $asking) {
            Button(L("حذف نهائي"), role: .destructive) { busy = true; Task { await model.eraseEverything(); busy = false } }
            Button(L("إلغاء"), role: .cancel) {}
        } message: { Text(saved ? L("ترجعه بأي وقت من ملف النسخة اللي حفظته") : L("ما حفظت نسخة. بعد الحذف ما نقدر نرجع شي")) }
    }
    private func line(_ icon: String, _ a: String, _ b: String) -> some View {
        HStack(spacing: 14) { Round(icon, 40); VStack(alignment: .leading, spacing: 1) { Text(a).lq(15, .semi); Text(b).lq(13, .regular, .mute) } }.accessibilityElement(children: .combine)
    }
}

struct AboutView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        LQForm {
            VStack(spacing: 10) { Image("Logo").resizable().frame(width: 128, height: 128).accessibilityHidden(true); Text(L("يوميات أكلك، لقمة لقمة")).lq(19, .semi) }
                .frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden)
            Section(L("مصادر الأغذية")) {
                Text(L("\(model.foods.count) صنف محفوظ في الجوال"))
                Link(L("USDA FoodData Central (ملكية عامة)"), destination: URL(string: "https://fdc.nal.usda.gov")!).action()
                Link(L("Open Food Facts (رخصة ODbL)"), destination: URL(string: "https://openfoodfacts.org")!).action()
                Text(L("الأطباق المعلّمة «تقديري» محسوبة من وصفات منزلية شائعة، والرقم الفعلي يختلف حسب الطبخ"))
            }
            Section { Text(L("لقمة تطبيق شخصي مستقل. الأرقام للمتابعة العامة وليست نصيحة طبية")) }
        }
        .titled(L("عن التطبيق"))
    }
}
