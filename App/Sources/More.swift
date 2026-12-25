import SwiftUI
import UniformTypeIdentifiers
import LuqmaCore

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section { NavigationLink { ProfileView() } label: { Label { VStack(alignment: .leading) { Text(model.profile.name).font(.headline); Text("الملف الشخصي").font(.subheadline).foregroundStyle(.secondary) } } icon: { Image(systemName: "person.crop.circle.fill") } } }
                Section {
                    NavigationLink { GoalsView() } label: { Label("الأهداف", systemImage: "target") }
                    NavigationLink { NutritionView() } label: { Label("التغذية", systemImage: "chart.pie") }
                    NavigationLink { LibraryView() } label: { Label("وجباتي ووصفاتي وأغذيتي", systemImage: "book") }
                    NavigationLink { DigestView(days: Day.last(7)) } label: { Label("التقرير الأسبوعي", systemImage: "doc.text.magnifyingglass") }
                }
                Section {
                    NavigationLink { FastingView() } label: { Label("الصيام المتقطع", systemImage: "timer") }
                    NavigationLink { GLP1View() } label: { Label("متابعة GLP-1", systemImage: "syringe") }
                    NavigationLink { StepsView() } label: { Label("الخطوات", systemImage: "shoeprints.fill") }
                    NavigationLink { RemindersView() } label: { Label("التذكيرات", systemImage: "bell") }
                }
                Section {
                    NavigationLink { SettingsView() } label: { Label("الإعدادات", systemImage: "gearshape") }
                    NavigationLink { DataView() } label: { Label("التصدير والنسخ الاحتياطي", systemImage: "square.and.arrow.up") }
                    NavigationLink { AboutView() } label: { Label("عن التطبيق ومصادر البيانات", systemImage: "info.circle") }
                }
            }
            .navigationTitle("المزيد").toolbar { CloseButton(dismiss: dismiss) }
        }
        .feedback()
    }
}

struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var p = Profile()
    var body: some View {
        Form {
            TextField("الاسم", text: $p.name)
            Picker("الجنس", selection: $p.sex) { Text("ذكر").tag(Sex.male); Text("أنثى").tag(Sex.female) }
            DatePicker("تاريخ الميلاد", selection: $p.birth, in: ...(Day.calendar.date(byAdding: .year, value: -18, to: Date()) ?? Date()), displayedComponents: .date)
            NumberField(title: "الطول", value: $p.heightCm, unit: "سم")
        }
        .navigationTitle("الملف الشخصي").onAppear { p = model.profile }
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
        let prof = model.profile, now = model.read(prof.startWeightKg) { try $0.weight() }
        Form {
            Section("الوزن") {
                LabeledContent("البداية", value: model.weight(prof.startWeightKg)); LabeledContent("الحالي", value: model.weight(now))
                NumberField(title: "المستهدف", value: $goalW, unit: model.weightUnit)
                Picker("الهدف الأسبوعي", selection: Binding(get: { prof.weeklyKg }, set: { v in edit { $0.weeklyKg = v } })) {
                    ForEach(Array(Set(WeeklyRate.options(from: now, to: prof.goalWeightKg) + [prof.weeklyKg])).sorted(), id: \.self) { Text(WeeklyRate.name($0)).tag($0) } }
                Picker("مستوى النشاط", selection: Binding(get: { prof.activity }, set: { v in edit { $0.activity = v } })) { ForEach(Activity.allCases) { Text($0.name).tag($0) } }
            }
            Section {
                NumberField(title: "السعرات اليومية", value: $kcal, unit: "سعرة")
                if model.settings.customCalories != nil { Button("ارجع للحساب التلقائي (\(Fmt.int(model.journal.suggestedCalories)))") { model.change { try $0.recalculate() }; kcal = model.journal.suggestedCalories } }
                if kcal > 0, kcal < GoalMath.minimum(prof.sex) { Text("أقل من \(Fmt.int(GoalMath.minimum(prof.sex))) سعرة ما ننصح به بدون إشراف طبي.").foregroundStyle(Color.over) }
            } header: { Text("السعرات") }
            Section {
                stepper("كربوهيدرات", $c, 4); stepper("بروتين", $p, 4); stepper("دهون", $f, 9)
                if c + p + f != 100 { Text("المجموع \(c + p + f)٪ ولازم يكون 100٪").foregroundStyle(Color.over) }
            } header: { Text("الماكروز") }
            Section {
                NavigationLink("أهداف مختلفة لكل يوم") { WeekdayGoalsView() }
                NavigationLink("تقسيم السعرات على الوجبات") { MealGoalsView() }
                NavigationLink("أهداف العناصر الأخرى") { NutrientGoalsView() }
                Toggle("أضف سعرات التمرين للهدف", isOn: bind(\.addExerciseCalories)); Toggle("احسب سعرات الخطوات", isOn: bind(\.countStepCalories))
            } footer: { Text("الخطوات تنحسب بعد خصم اللي يغطيه مستوى نشاطك.") }
        }
        .navigationTitle("الأهداف")
        .onAppear { goalW = (model.weightValue(prof.goalWeightKg) * 10).rounded() / 10; kcal = model.settings.customCalories ?? model.journal.suggestedCalories; let s = model.settings.split; (c, p, f) = (s.carbs, s.protein, s.fat) }
        .onDisappear(perform: save)
    }
    private func bind(_ k: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> { Binding(get: { model.settings[keyPath: k] }, set: { v in model.set { $0[keyPath: k] = v } }) }
    private func stepper(_ t: String, _ v: Binding<Int>, _ k: Double) -> some View {
        Stepper(value: v, in: 0...100, step: 5) { HStack { Text(t); Spacer(); Text("\(v.wrappedValue)٪ · \(Fmt.int(kcal * Double(v.wrappedValue) / 100 / k))غ").monospacedDigit().foregroundStyle(.secondary) } }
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
        if (30...350).contains(g), abs(g - model.profile.goalWeightKg) > 0.06 { var x = model.profile; x.goalWeightKg = g
            let now = model.read(x.startWeightKg) { try $0.weight() }, flipped = (g - now) * x.weeklyKg < 0   // the old rate would move away from the new goal
            if flipped { x.weeklyKg = g < now ? -0.5 : 0.25 }
            let n = x; model.change { try $0.update(profile: n); if flipped { try $0.recalculate() } } }
    }
}

struct WeekdayGoalsView: View {
    @Environment(AppModel.self) private var model
    private let names = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
    var body: some View {
        Form { ForEach(1...7, id: \.self) { d in
            let on = model.settings.weekdayGoals[d]
            Section {
                Toggle(names[d - 1], isOn: Binding(get: { on != nil }, set: { v in model.set { s in s.weekdayGoals[d] = v ? DailyGoal(calories: s.customCalories ?? model.journal.suggestedCalories, split: s.split) : nil } }))
                if let g = on { NumberField(title: "السعرات", value: Binding(get: { g.calories }, set: { v in if (800...10000).contains(v) { model.set { $0.weekdayGoals[d]?.calories = v } } }), unit: "سعرة") }
            }
        } }
        .navigationTitle("أهداف الأيام")
    }
}

struct MealGoalsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let names = model.settings.mealNames, p = model.settings.mealPercents, on = p.count == names.count
        Form {
            Toggle("هدف لكل وجبة", isOn: Binding(get: { on }, set: { v in model.set { $0.mealPercents = v ? Self.even(names.count) : [] } }))
            if on { Section { ForEach(names.indices, id: \.self) { i in Stepper(value: Binding(get: { p[i] }, set: { v in model.set { $0.mealPercents[i] = v } }), in: 0...100, step: 5) { LabeledContent(names[i], value: "\(p[i])٪") } } }
                footer: { let t = p.reduce(0, +); Text(t == 100 ? "يطلع هدف كل وجبة في اليوميات." : "المجموع \(t)٪ ولازم يكون 100٪ عشان يطلع في اليوميات.") } }
        }
        .navigationTitle("أهداف الوجبات")
    }
    static func even(_ n: Int) -> [Int] { switch n { case 4: [25, 35, 30, 10]; case 3: [30, 40, 30]; default: (0..<n).map { $0 == 0 ? 100 - (100 / n) * (n - 1) : 100 / n } } }
}

struct NutrientGoalsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let g = model.journal.goal(on: Day.key()).base
        Form {
            Section { ForEach(Nutrient.allCases.filter { ![.calories, .carbs, .protein, .fat].contains($0) }) { n in
                NumberField(title: n.name, value: Binding(get: { g[n] }, set: { v in if abs(v - g[n]) > 0.01 { model.set { $0.nutrientGoals[n.rawValue] = v } } }), unit: n.unit) } }
            Button("ارجع للقيم الأصلية") { model.set { $0.nutrientGoals = [:] } }.disabled(model.settings.nutrientGoals.isEmpty)
        }
        .navigationTitle("أهداف العناصر")
    }
}

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        List {
            Section("وجباتي") { ForEach(model.read([SavedMeal]()) { try $0.store.all(SavedMeal.self) }) { m in NavigationLink(m.name) { SavedMealEditor(meal: m) }.swipeActions { del(m) } }
                NavigationLink { SavedMealEditor(meal: SavedMeal(name: "", items: [])) } label: { Label("وجبة جديدة", systemImage: "plus") } }
            Section("وصفاتي") { ForEach(model.read([Recipe]()) { try $0.store.all(Recipe.self) }) { r in NavigationLink(r.name) { RecipeEditor(recipe: r) }.swipeActions { del(r) } }
                NavigationLink { RecipeEditor(recipe: Recipe(name: "", servings: 1, ingredients: [])) } label: { Label("وصفة جديدة", systemImage: "plus") }
                NavigationLink { RecipeImportView() } label: { Label("استيراد من رابط", systemImage: "link") } }
            Section("أغذيتي") { ForEach(model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }) { f in NavigationLink(f.food.name) { CreateFoodView(editing: f.food) }.swipeActions { del(f) } }
                NavigationLink { CreateFoodView() } label: { Label("صنف جديد", systemImage: "plus") } }
        }
        .navigationTitle("مكتبتي")
    }
    private func del<T: Record>(_ r: T) -> some View { Button("حذف", role: .destructive) { model.change { try $0.store.delete(r) } } }
}

struct StepsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Form {
            NumberField(title: "هدف الخطوات", value: Binding(get: { Double(model.settings.stepGoal) }, set: { v in if (100...100000).contains(v) { model.set { $0.stepGoal = Int(v) } } }))
            if Steps.shared.denied { Text("الوصول للحركة مقفل. فعّله من إعدادات الآيفون ثم لقمة.").foregroundStyle(Color.over) }
            Section("آخر 7 أيام") { ForEach(Day.last(7).reversed(), id: \.self) { d in LabeledContent(dayTitle(d), value: "\(model.summary(d).log.steps)") } }
        }
        .navigationTitle("الخطوات").refreshable { await Steps.shared.sync(model) }
    }
}

struct RemindersView: View {
    @Environment(AppModel.self) private var model
    @State private var title = "سجّل وجبتك"
    @State private var time = Date()
    @State private var weekday = 0
    @State private var denied = false
    var body: some View {
        Form {
            Section("تذكير جديد") {
                TextField("النص", text: $title); DatePicker("الوقت", selection: $time, displayedComponents: .hourAndMinute)
                Picker("التكرار", selection: $weekday) { Text("كل يوم").tag(0); ForEach(Array(["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"].enumerated()), id: \.offset) { Text("كل \($1)").tag($0 + 1) } }
                Button("إضافة") { Task {
                    guard await Reminders.ask() else { denied = true; return }
                    let c = Calendar.current.dateComponents([.hour, .minute], from: time)
                    update { $0.append(Reminder(title: title, hour: c.hour ?? 9, minute: c.minute ?? 0, weekday: weekday == 0 ? nil : weekday)) }
                } }.disabled(title.isEmpty)
                if denied { Text("الإشعارات مقفلة. فعّلها من إعدادات الآيفون.").foregroundStyle(Color.over) }
            }
            Section { ForEach(model.settings.reminders) { r in
                Toggle(isOn: Binding(get: { r.enabled }, set: { v in update { l in if let i = l.firstIndex(where: { $0.id == r.id }) { l[i].enabled = v } } })) {
                    VStack(alignment: .leading) { Text(r.title); Text(String(format: "%02d:%02d", r.hour, r.minute)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary) } }
            }.onDelete { i in update { $0.remove(atOffsets: i) } } }
        }
        .navigationTitle("التذكيرات")
    }
    private func update(_ f: (inout [Reminder]) -> Void) { model.set { f(&$0.reminders) }; Reminders.schedule(model.settings.reminders) }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var names: [String] = []
    @State private var key = ""
    @State private var hasKey = Keychain.get() != nil
    var body: some View {
        Form {
            Section {
                ForEach(names.indices, id: \.self) { i in TextField("وجبة \(i + 1)", text: Binding(get: { names.indices.contains(i) ? names[i] : "" }, set: { if names.indices.contains(i) { names[i] = $0 } })) }
                if names.count < 6 { Button("إضافة وجبة", systemImage: "plus") { names.append("وجبة \(names.count + 1)") } }
                if names.count > 4 { Button("حذف آخر وجبة", role: .destructive) { names.removeLast() } }
            } header: { Text("أسماء الوجبات") } footer: { Text("من 4 إلى 6 وجبات.") }
            Section("اليوميات") { toggle("إظهار وقت التسجيل", \.showTimestamps); toggle("صافي الكارب بدل الكارب", \.netCarbs); toggle("إظهار الصيام في اليوم", \.showFasting); toggle("إظهار GLP-1 في اليوم", \.showGLP1) }
            Section("الماء") { number("الهدف اليومي", \.waterGoalMl, 250...10000); number("حجم الكوب", \.cupMl, 50...2000) }
            Section("الوحدات") { toggle("الوزن بالرطل", \.usePounds); toggle("الطاقة بالكيلوجول", \.useKilojoules) }
            Section {
                if hasKey { LabeledContent("مفتاح Claude", value: "محفوظ"); Button("حذف المفتاح", role: .destructive) { Keychain.set(nil); hasKey = false } }
                else { SecureField("مفتاح Claude API", text: $key); Button("حفظ المفتاح") { if Keychain.set(key.trimmingCharacters(in: .whitespacesAndNewlines)) { key = ""; hasKey = true } else { model.alert = "ما قدرنا نحفظ المفتاح." } }.disabled(key.isEmpty) }
            } header: { Text("الذكاء الاصطناعي (اختياري)") } footer: { Text("يشغّل تقدير الوجبة من الصورة وسؤال المدرب. الاستخدام مدفوع على حسابك في Anthropic، ولا يُرسل شي إلا لما تطلب أنت. ما يحتاجه باقي التطبيق.") }
        }
        .navigationTitle("الإعدادات")
        .onAppear { names = model.settings.mealNames }
        .onDisappear {
            let n = names.enumerated().map { $1.trimmingCharacters(in: .whitespaces).isEmpty ? "وجبة \($0 + 1)" : $1 }
            if !n.isEmpty, n != model.settings.mealNames { model.set { $0.mealNames = n; if $0.mealPercents.count != n.count { $0.mealPercents = [] } } }
        }
    }
    private func toggle(_ t: String, _ k: WritableKeyPath<AppSettings, Bool>) -> some View { Toggle(t, isOn: Binding(get: { model.settings[keyPath: k] }, set: { v in model.set { $0[keyPath: k] = v } })) }
    private func number(_ t: String, _ k: WritableKeyPath<AppSettings, Double>, _ r: ClosedRange<Double>) -> some View {
        NumberField(title: t, value: Binding(get: { model.settings[keyPath: k] }, set: { v in if r.contains(v), v != model.settings[keyPath: k] { model.set { $0[keyPath: k] = v } } }), unit: "مل")
    }
}

struct DataView: View {
    @Environment(AppModel.self) private var model
    @State private var from = Day.date(Day.add(Day.key(), -30))
    @State private var to = Date()
    @State private var files: [URL] = []
    @State private var backup: URL?
    @State private var importing = false
    @State private var pending: Data?
    @State private var erase = false
    var body: some View {
        Form {
            Section("تصدير CSV") { DatePicker("من", selection: $from, displayedComponents: .date); DatePicker("إلى", selection: $to, displayedComponents: .date)
                Button("تجهيز الملفات") { files = write((try? model.journal.csv(from: Day.key(from), to: Day.key(to))) ?? []) }
                if !files.isEmpty { ShareLink("مشاركة الملفات", items: files) } }
            Section { Button("تجهيز نسخة احتياطية") { backup = (try? model.journal.store.backup()).flatMap { d in put("luqma-\(Day.key()).json", d) } }
                if let backup { ShareLink("حفظ النسخة", item: backup) }
                Button("استعادة من نسخة") { importing = true } } header: { Text("نسخة احتياطية") }
                footer: { Text("النسخة فيها كل بياناتك ما عدا صور التقدم ومفتاح Claude. احفظها في iCloud Drive قبل ما تحذف التطبيق.") }
            Button("حذف كل البيانات", role: .destructive) { erase = true }
        }
        .navigationTitle("بياناتك")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
            guard let u = try? r.get() else { return }
            let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
            pending = try? Data(contentsOf: u)
        }
        .confirmationDialog("الاستعادة تستبدل كل بياناتك الحالية", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible, presenting: pending) { d in
            Button("استبدال", role: .destructive) { model.change("رجعت بياناتك") { try $0.store.restore(d); try $0.reload() }; Reminders.schedule(model.settings.reminders) } }
        .confirmationDialog("ينحذف كل شي نهائيًا", isPresented: $erase, titleVisibility: .visible) { Button("حذف الكل", role: .destructive) {
            try? FileManager.default.removeItem(at: AppModel.photoFolder); Keychain.set(nil); Reminders.schedule([]); Reminders.fast(endsAt: nil)
            model.change { try $0.store.eraseAll(); try $0.reload() } } }
    }
    private func put(_ n: String, _ d: Data) -> URL? { let u = URL.temporaryDirectory.appending(path: n); do { try d.write(to: u); return u } catch { model.alert = "ما قدرنا نجهز الملف."; return nil } }
    private func write(_ f: [(name: String, text: String)]) -> [URL] { f.compactMap { put($0.name, Data($0.text.utf8)) } }
}

struct AboutView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        List {
            Section("مصادر الأغذية") {
                Text("\(model.foods.count) صنف محفوظ في الجوال.")
                Link("USDA FoodData Central (ملكية عامة)", destination: URL(string: "https://fdc.nal.usda.gov")!)
                Link("Open Food Facts (رخصة ODbL)", destination: URL(string: "https://openfoodfacts.org")!)
                Text("الأطباق المعلّمة \"تقديري\" محسوبة من وصفات منزلية شائعة، والرقم الفعلي يختلف حسب الطبخ.")
            }
            Section { Text("لقمة تطبيق شخصي مستقل، وما له علاقة بشركة MyFitnessPal. الأرقام للمتابعة العامة وليست نصيحة طبية.") }
        }
        .navigationTitle("عن التطبيق")
    }
}
