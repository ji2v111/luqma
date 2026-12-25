import SwiftUI
import LuqmaCore

struct DiaryView: View {
    @Environment(AppModel.self) private var model
    var focus: Int?
    @State private var editing: DiaryEntry?
    @State private var selecting = false
    @State private var picked = Set<String>()
    @State private var naming: [DiaryEntry]?
    @State private var mealName = ""
    @State private var copying: [DiaryEntry]?
    @State private var copyDate = Date()

    var body: some View {
        let s = model.summary()
        ScrollViewReader { proxy in
            List {
                Section { equation(s) }
                ForEach(Array(model.settings.mealNames.enumerated()), id: \.offset) { i, name in meal(s, i, name) }
                Section("التمارين") {
                    ForEach(s.exercises) { e in
                        LabeledContent {
                            if e.isCardio { Text("+\(model.energy(e.calories))").monospacedDigit() }
                        } label: { Text(e.name); Text(e.isCardio ? "\(Fmt.int(e.minutes)) دقيقة" : "\(e.sets) × \(e.reps) · \(model.weight(e.weightKg))") }
                        .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(e) } } }
                    }
                    if s.stepCalories > 0 { LabeledContent("تعديل الخطوات", value: "+\(model.energy(s.stepCalories))") }
                    Button("إضافة تمرين") { model.sheet = .exercise }
                }
                Section("ملاحظات") {
                    NoteField(title: "ملاحظات الأكل", day: model.day, path: \.foodNote).id("f" + model.day)
                    NoteField(title: "ملاحظات التمرين", day: model.day, path: \.exerciseNote).id("e" + model.day)
                }
            }
            .onAppear { if let focus { proxy.scrollTo("meal\(focus)", anchor: .top) } }
        }
        .navigationTitle("يوميات \(dayTitle(model.day))").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button(selecting ? "تم" : "تحديد") { selecting.toggle(); picked = [] } }
            if selecting {
                ToolbarItemGroup(placement: .bottomBar) {
                    let e = s.entries.filter { picked.contains($0.id) }
                    Button("نسخ") { copyDate = Date(); copying = e }.disabled(e.isEmpty)
                    Spacer()
                    Button("حفظ كوجبة") { mealName = ""; naming = e }.disabled(e.isEmpty)
                    Spacer()
                    Button("حذف", role: .destructive) { model.change { j in for x in e { try j.store.delete(x) } }; selecting = false; picked = [] }
                }
            }
        }
        .toolbar(selecting ? .hidden : .automatic, for: .tabBar)
        .sheet(item: $editing) { e in NavigationStack { FoodDetailView(portion: e.portion!, meal: e.meal, entry: e) } }
        .alert("اسم الوجبة", isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })) {
            TextField("مثال: فطور الدوام", text: $mealName)
            Button("حفظ") {
                let items = (naming ?? []).compactMap(\.portion), n = mealName.trimmingCharacters(in: .whitespaces)
                guard !items.isEmpty, !n.isEmpty else { model.alert = "اختر أصنافًا واكتب اسمًا للوجبة."; return }
                model.change("انحفظت الوجبة") { try $0.store.save(SavedMeal(name: n, items: items)) }
                selecting = false; picked = []
            }
            Button("إلغاء", role: .cancel) {}
        }
        .sheet(isPresented: Binding(get: { copying != nil }, set: { if !$0 { copying = nil } })) {
            NavigationStack {
                DatePicker("إلى يوم", selection: $copyDate, displayedComponents: .date).datePickerStyle(.graphical).padding()
                    .navigationTitle("نسخ إلى").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("نسخ") {
                        let e = copying ?? [], d = Day.key(copyDate)
                        model.change("انتسخ إلى \(dayTitle(d))") { try $0.copy(e, to: d) }
                        copying = nil; selecting = false; picked = []
                    } } }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func equation(_ s: DaySummary) -> some View {
        HStack {
            part(s.goal.base.calories, "الهدف"); Text("−"); part(s.food.calories, "الأكل"); Text("+"); part(s.exerciseCalories, "التمرين"); Text("=")
            part(model.settings.addExerciseCalories ? s.remaining : s.goal.base.calories - s.food.calories, "الباقي", bold: true)
        }
        .foregroundStyle(.secondary).accessibilityElement(children: .combine)
    }
    private func part(_ v: Double, _ t: String, bold: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(model.energy(v)).font(.subheadline.weight(bold ? .bold : .semibold).monospacedDigit()).foregroundStyle(v < 0 ? Color.over : bold ? .brand : .primary)
            Text(t).font(.caption)
        }
        .frame(maxWidth: .infinity)
    }

    private func meal(_ s: DaySummary, _ i: Int, _ name: String) -> some View {
        let e = s.meal(i), pct = model.settings.mealPercents
        let y = Day.add(model.day, -1)
        let previous = model.read([DiaryEntry]()) { try $0.store.on(DiaryEntry.self, day: y).filter { $0.meal == i } }
        return Section {
            ForEach(e) { x in
                Button {
                    if selecting { if picked.remove(x.id) == nil { picked.insert(x.id) } } else if x.portion != nil { editing = x }
                } label: { HStack {
                    if selecting { Image(systemName: picked.contains(x.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(Color.brand) }
                    FoodRow(name: x.title, detail: x.subtitle + (model.settings.showTimestamps ? " · " + x.loggedAt.ar(.dateTime.hour().minute()) : ""), calories: x.nutrients.calories)
                } }
                .foregroundStyle(.primary).accessibilityAddTraits(picked.contains(x.id) ? .isSelected : [])
                .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(x) } } }
            }
            HStack {
                Button("إضافة أكل") { model.sheet = .logFood(meal: i) }.buttonStyle(.borderless)
                Spacer()
                Menu {
                    Button("إضافة سريعة", systemImage: "bolt") { model.sheet = .quickAdd(meal: i) }
                    if !previous.isEmpty { Button("نسخ من أمس", systemImage: "doc.on.doc") { let d = model.day; model.change("انتسخت وجبة أمس") { try $0.copy(previous, to: d) } } }
                    if !e.isEmpty {
                        Button("نسخ إلى يوم", systemImage: "calendar") { copyDate = Date(); copying = e }
                        Button("حفظ كوجبة", systemImage: "square.and.arrow.down") { mealName = name; naming = e }
                    }
                } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 32) }.accessibilityLabel("خيارات \(name)")
            }
        } header: {
            HStack {
                Text(name)
                Spacer()
                let total = s.mealTotal(i).calories
                if pct.indices.contains(i), pct.reduce(0, +) == 100 { Text("\(model.energy(total)) / \(model.energy(s.goal.target.calories * Double(pct[i]) / 100))") }
                else { Text(model.energy(total)) }
            }
            .monospacedDigit().id("meal\(i)")
        }
    }
}

struct NoteField: View {
    @Environment(AppModel.self) private var model
    var title: String, day: String, path: WritableKeyPath<DayLog, String>
    @State private var text = ""
    @FocusState private var on: Bool
    var body: some View {
        TextField(title, text: $text, axis: .vertical).focused($on)
            .onAppear { text = model.summary(day).log[keyPath: path] }
            .onChange(of: on) { _, f in if !f { save() } }
            .onDisappear(perform: save)
    }
    private func save() {
        guard model.summary(day).log[keyPath: path] != text else { return }
        model.change { try $0.updateLog(day) { $0[keyPath: path] = text } }
    }
}

struct QuickAddView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var meal: Int
    @State private var kcal = 0.0
    @State private var c = 0.0
    @State private var p = 0.0
    @State private var f = 0.0
    var body: some View {
        Form {
            MealPicker(meal: $meal)
            Section { NumberField(title: "السعرات", value: $kcal, unit: "سعرة") }
            Section("اختياري") { NumberField(title: "الكربوهيدرات", value: $c, unit: "غ"); NumberField(title: "البروتين", value: $p, unit: "غ"); NumberField(title: "الدهون", value: $f, unit: "غ") }
            let calc = c * 4 + p * 4 + f * 9
            if calc > 0, abs(calc - kcal) > 20 { Button("استخدم مجموع الماكروز: \(Fmt.int(calc)) سعرة") { kcal = calc.rounded() } }
        }
        .navigationTitle("إضافة سريعة").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            CloseButton(dismiss: dismiss)
            ToolbarItem(placement: .confirmationAction) {
                Button("حفظ") {
                    let n = Nutrients(calories: kcal, carbs: c, fat: f, protein: p), d = model.day, m = meal
                    if model.change("انضافت السعرات", { try $0.store.save(DiaryEntry(date: d, meal: m, quick: n)) }) { dismiss() }
                }
                .disabled(kcal <= 0 || kcal > 10000)
            }
        }
    }
}

struct MealPicker: View {
    @Environment(AppModel.self) private var model
    @Binding var meal: Int
    var body: some View {
        Picker("الوجبة", selection: $meal) { ForEach(model.settings.mealNames.indices, id: \.self) { Text(model.mealName($0)).tag($0) } }
    }
}
