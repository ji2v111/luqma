import SwiftUI
import LuqmaCore

struct DiaryView: View {
    @Environment(AppModel.self) private var model
    var focus: Int?
    @State private var editing: DiaryEntry?
    @State private var exercise: ExerciseEntry?
    @State private var selecting = false
    @State private var picked = Set<String>()
    @State private var naming: [DiaryEntry]?
    @State private var mealName = ""
    @State private var copying: Copying?
    struct Copying: Identifiable { let id = newID(); var entries: [DiaryEntry] }

    var body: some View {
        let s = model.summary()
        ScrollViewReader { proxy in
            LQForm {
                Section { equation(s) }
                ForEach(model.settings.mealNames.indices, id: \.self) { meal(s, $0, model.mealName($0)) }
                Section(L("التمارين")) {
                    ForEach(s.exercises) { e in
                        ExerciseRow(e: e, open: { exercise = e }, drop: { model.dropExercise(e) }).listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 8))
                    }
                    if s.stepCalories > 0 { LabeledContent(L("تعديل الخطوات"), value: "\u{200E}+\(model.energy(s.stepCalories))") }
                    Button(L("إضافة تمرين")) { model.sheet = .exercise }
                }
                Section(L("ملاحظات")) {
                    NoteField(title: L("ملاحظات الأكل"), day: model.day, path: \.foodNote).id("f" + model.day)
                    NoteField(title: L("ملاحظات التمرين"), day: model.day, path: \.exerciseNote).id("e" + model.day)
                }
            }
            .onAppear { if let focus, focus > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { animate { proxy.scrollTo("meal\(focus)", anchor: .top) } } } }
        }
        .titled(L("يوميات \(dayTitle(model.day))")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { animate { selecting.toggle(); picked = [] } } label: { Text(selecting ? L("تم") : L("تعديل")).font(.lq(15, .semi)) }
            }
        }
        .safeAreaInset(edge: .bottom) { if selecting { editBar(s.entries).transition(.move(edge: .bottom).combined(with: .opacity)) } }
        .popup(item: $editing) { e in FoodDetailView(portion: e.portion!, meal: e.meal, entry: e).feedback() }
        .popup(item: $exercise) { e in NavigationStack { ExerciseForm(e: e, old: true).toolbar { CloseButton() } }.font(.lq(16)).foregroundStyle(Color.ink).presentationCornerRadius(38).feedback() }
        .popup(item: $copying) { c in
            DayPicker(title: L("نسخ إلى يوم"), day: Date()) { to in
                let d = Day.key(to)
                model.change(L("انتسخ إلى \(dayTitle(d))")) { try $0.copy(c.entries, to: d) }
                animate { selecting = false; picked = [] }
            }
        }
        .alert(L("اسم الوجبة"), isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })) {
            TextField(L("مثال: فطور الدوام"), text: $mealName)
            Button(L("حفظ")) {
                let items = (naming ?? []).compactMap(\.portion), n = mealName.trimmingCharacters(in: .whitespaces)
                guard !items.isEmpty, !n.isEmpty else { model.alert = L("اختر أصنافًا واكتب اسمًا للوجبة"); return }
                model.change(L("انحفظت الوجبة")) { try $0.store.save(SavedMeal(name: n, items: items)) }
                animate { selecting = false; picked = [] }
            }
            Button(L("إلغاء"), role: .cancel) {}
        }
    }

    private func stop() { animate { selecting = false; picked = [] } }
    /// What can be done with the picked foods: move them to another meal, copy them to a day, keep them as a meal, or delete them.
    private func editBar(_ all: [DiaryEntry]) -> some View {
        let e = all.filter { picked.contains($0.id) }, full = !all.isEmpty && e.count == all.count
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(e.isEmpty ? L("اختر الأصناف اللي تبي تنقلها أو تحذفها") : L("اخترت \(e.count)")).lq(14, .semi, .ink).contentTransition(.numericText())
                Spacer(minLength: 0)
                if !all.isEmpty { Button { animate { picked = full ? [] : Set(all.map(\.id)) } } label: { Text(full ? L("إلغاء الكل") : L("اختر الكل")).lq(14, .semi, .brand).frame(minHeight: 32) }.buttonStyle(.press) }
            }
            .padding(.horizontal, 8)
            HStack(spacing: 8) {
                Menu {
                    ForEach(model.settings.mealNames.indices, id: \.self) { i in
                        Button(model.mealName(i)) { if model.change(L("انتقل إلى \(model.mealName(i))"), { try $0.move(e, to: i) }) { stop() } }
                    }
                } label: { act("arrows-left-right", L("نقل لوجبة")) }
                Button { copying = Copying(entries: e) } label: { act("copy", L("نسخ ليوم")) }
                Button { mealName = ""; naming = e } label: { act("book-open", L("حفظ كوجبة")) }
                Button { model.remove(e, L("انحذف \(e.count)")); stop() } label: { act("trash", L("حذف"), bad: true) }
            }
            .buttonStyle(.press).disabled(e.isEmpty).opacity(e.isEmpty ? 0.4 : 1).dynamicTypeSize(...DynamicTypeSize.large)
        }
        .padding(12).background(Color.card, in: RoundedRectangle(cornerRadius: 30, style: .continuous)).shadow(color: .black.opacity(0.16), radius: 17, y: 8).padding(.horizontal, 14)
    }
    private func act(_ icon: String, _ t: String, bad: Bool = false) -> some View {
        VStack(spacing: 5) { Icon(icon, 22); Text(t).font(.lq(13, .semi)).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(bad ? Color.over : .brand).padding(.horizontal, 3)
            .frame(maxWidth: .infinity, minHeight: 66).background(bad ? Color.over.opacity(0.12) : .brandSoft, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).contentShape(Rectangle())
    }

    private func equation(_ s: DaySummary) -> some View {
        HStack(spacing: 4) {
            part(s.goal.base.calories, L("الهدف")); Text("−"); part(s.food.calories, L("الأكل")); Text("+"); part(s.exerciseCalories, L("التمرين")); Text("=")
            part(model.settings.addExerciseCalories ? s.remaining : s.goal.base.calories - s.food.calories, L("الباقي"), bold: true)
        }
        .foregroundStyle(Color.mute).padding(.vertical, 4).accessibilityElement(children: .combine)
    }
    private func part(_ v: Double, _ t: String, bold: Bool = false) -> some View {
        VStack(spacing: 1) { Text(model.energy(v)).lq(16, .bold, v < 0 ? .over : bold ? .brand : .ink); Text(t).lq(12, .regular, .mute) }.frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.6)
    }

    private func meal(_ s: DaySummary, _ i: Int, _ name: String) -> some View {
        let e = s.meal(i), pct = model.settings.mealPercents, y = Day.add(model.day, -1)
        let previous = model.read([DiaryEntry]()) { try $0.store.on(DiaryEntry.self, day: y).filter { $0.meal == i } }
        return Section {
            ForEach(e) { x in
                Button {
                    if selecting { animate { if picked.remove(x.id) == nil { picked.insert(x.id) } } } else if x.portion != nil { editing = x }
                } label: {
                    HStack(spacing: 10) {
                        if selecting { Round(picked.contains(x.id) ? "check" : "plus", 30, fill: picked.contains(x.id) ? .brand : .line, tint: picked.contains(x.id) ? .onBrand : .clear) }
                        FoodRow(name: x.title, detail: x.subtitle + (model.settings.showTimestamps ? L("، ") + x.loggedAt.ar(.dateTime.hour().minute()) : ""), nutrients: x.nutrients, plate: .some(x.portion.flatMap { Dishes.kind($0.food) }))
                    }
                }
                .buttonStyle(Press(scale: 0.98)).accessibilityAddTraits(picked.contains(x.id) ? .isSelected : [])
                .listRowInsets(EdgeInsets(top: 2, leading: 14, bottom: 2, trailing: 16))
                .swipeActions { Button(L("حذف"), role: .destructive) { model.remove([x], L("انحذف \(x.title)")) } }
            }
            HStack {
                Button { model.sheet = .logFood(meal: i) } label: { HStack(spacing: 8) { Icon("plus", 18); Text(L("إضافة أكل")).font(.lq(15, .semi)) }.foregroundStyle(Color.brand).frame(minHeight: 40) }.buttonStyle(.press)
                Spacer()
                Menu {
                    Button(L("إضافة سريعة")) { model.sheet = .quickAdd(meal: i) }
                    if !previous.isEmpty { Button(L("نسخ من أمس")) { let d = model.day; model.change(L("انتسخت وجبة أمس")) { try $0.copy(previous, to: d) } } }
                    if !e.isEmpty {
                        Button(L("نسخ إلى يوم")) { copying = Copying(entries: e) }
                        Button(L("حفظ كوجبة")) { mealName = name; naming = e }
                    }
                } label: { Icon("dots-three", 24).foregroundStyle(Color.mute).frame(width: 44, height: 40) }.accessibilityLabel(L("خيارات \(name)"))
            }
        } header: {
            HStack {
                Text(name).lq(17, .semi, .ink)
                Spacer()
                let total = s.mealTotal(i).calories, split = pct.indices.contains(i) && pct.reduce(0, +) == 100
                Text(model.energy(total) + (split ? " / " + model.energy(s.goal.target.calories * Double(pct[i]) / 100) : "")).lq(15, .regular, .mute)
            }
            .id("meal\(i)")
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
        let t = text
        model.change { try $0.updateLog(day) { $0[keyPath: path] = t } }
    }
}

struct QuickAddView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var meal: Int?
    @State private var ask: Pending?
    @State private var kcal = 200.0
    @State private var c = 0.0
    @State private var p = 0.0
    @State private var f = 0.0
    var body: some View {
        let calc = c * 4 + p * 4 + f * 9
        ScrollView {
            VStack(spacing: 20) {
                RulerField(value: $kcal, range: 0...5000, step: 10, unit: L("سعرة"), label: L("السعرات"), places: 0).padding(.vertical, 12)
                VStack(spacing: 14) {
                    NumberField(title: L("الكربوهيدرات"), value: $c, unit: L("غ")); Color.line.frame(height: 1)
                    NumberField(title: L("البروتين"), value: $p, unit: L("غ")); Color.line.frame(height: 1)
                    NumberField(title: L("الدهون"), value: $f, unit: L("غ"))
                }
                .card()
                if calc > 0, abs(calc - kcal) > 20 { Button(L("استخدم مجموع الماكروز: \(Fmt.int(calc)) سعرة")) { animate { kcal = calc.rounded() } }.buttonStyle(.soft) }
            }
            .padding(18)
        }
        .scrollDismissesKeyboard(.interactively).background(Color.page)
        .safeAreaInset(edge: .bottom) {
            Button(meal.map { L("أضف إلى \(model.mealName($0))") } ?? L("إضافة")) {
                let n = Nutrients(calories: kcal, carbs: c, fat: f, protein: p), d = model.day
                let add = { (m: Int) in if model.change(L("انضافت السعرات"), { try $0.store.save(DiaryEntry(date: d, meal: m, quick: n)) }) { dismiss() } }
                if let meal { add(meal) } else { ask = Pending(name: L("إضافة سريعة"), kcal: kcal, add: add) }
            }
            .buttonStyle(.primary).disabled(kcal <= 0).padding(.horizontal, 18).padding(.bottom, 8)
        }
        .asksMeal($ask)
        .titled(L("إضافة سريعة"), draft: true).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
    }
}

struct MealPicker: View {
    @Environment(AppModel.self) private var model
    @Binding var meal: Int
    var body: some View {
        Picker(L("الوجبة"), selection: $meal) { ForEach(model.settings.mealNames.indices, id: \.self) { Text(model.mealName($0)).tag($0) } }
    }
}
struct MealChips: View {
    @Environment(AppModel.self) private var model
    @Binding var meal: Int
    var body: some View { Chips(items: model.settings.mealNames.indices.map { ($0, model.mealName($0)) }, pick: $meal) }
}
