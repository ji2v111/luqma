import SwiftUI
import LuqmaCore

struct CreateFoodView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var editing: Food?
    var onSaved: ((Portion) -> Void)?
    @State private var name: String
    @State private var brand: String
    @State private var barcode: String
    @State private var serving: String
    @State private var grams: Double
    @State private var values: [Nutrient: Double]

    init(name: String = "", barcode: String = "", onSaved: ((Portion) -> Void)? = nil) {
        self.onSaved = onSaved
        _name = State(initialValue: name); _brand = State(initialValue: ""); _barcode = State(initialValue: barcode)
        _serving = State(initialValue: "حصة"); _grams = State(initialValue: 0); _values = State(initialValue: [:])
    }
    init(editing f: Food) {
        editing = f
        _name = State(initialValue: f.name); _brand = State(initialValue: f.brand ?? ""); _barcode = State(initialValue: f.barcode ?? "")
        _serving = State(initialValue: f.servings.first?.label ?? "حصة")
        _grams = State(initialValue: f.gramServingIndex.map { 1 / f.servings[$0].multiplier } ?? 0)
        _values = State(initialValue: f.nutrients.values)
    }

    var body: some View {
        LQForm {
            Section { TextField(L("اسم الصنف"), text: $name); TextField(L("الشركة (اختياري)"), text: $brand); TextField(L("الباركود (اختياري)"), text: $barcode).keyboardType(.numberPad) }
            Section { TextField(L("وصف الحصة، مثل: كوب"), text: $serving); NumberField(title: L("وزن الحصة (اختياري)"), value: $grams, unit: L("غ")) } footer: { Text(L("اكتب الوزن إذا تبي تسجل بالغرام.")) }
            Section(L("القيم لكل حصة")) { ForEach([Nutrient.calories, .fat, .carbs, .protein]) { field($0) } }
            Section(L("اختياري")) { ForEach(Nutrient.allCases.filter { ![.calories, .fat, .carbs, .protein].contains($0) }) { field($0) } }
        }
        .titled(editing == nil ? L("صنف جديد") : L("تعديل الصنف"), draft: true).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("حفظ"), action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || values[.calories] == nil) } }
    }
    private func field(_ n: Nutrient) -> some View {
        NumberField(title: n.name, value: Binding(get: { values[n] ?? 0 }, set: { v in if v != 0 || values[n] != nil { values[n] = v } }), unit: n.unit)
    }
    private func save() {
        var s = [Serving(label: serving.isEmpty ? "حصة" : serving, multiplier: 1)]
        if grams > 0 { s += [Serving(label: "100 غ", multiplier: 100 / grams), Serving(label: "غرام", multiplier: 1 / grams)] }
        let code = FoodDatabase.normalizeBarcode(barcode)
        let f = Food(id: editing?.id ?? "my:" + newID(), name: name.trimmingCharacters(in: .whitespaces), brand: brand.isEmpty ? nil : brand, barcode: code.isEmpty ? nil : code,
                     nutrients: Nutrients(values), servings: s, source: .custom)
        if model.change(L("انحفظ الصنف"), { try $0.store.save(CustomFood(food: f)) }) { dismiss(); onSaved?(Portion(food: f)) }
    }
}

/// The ingredient rows shared by saved meals and recipes.
struct PortionsSection: View {
    var title: String
    @Binding var items: [Portion]
    @State private var picking = false
    @State private var editing: Portion?
    var body: some View {
        Section {
            ForEach(items) { p in Button { editing = p } label: { FoodRow(edit: p) }.buttonStyle(Press(scale: 0.98)).accessibilityLabel(L("عدّل كمية \(p.food.title)")).accessibilityValue(p.amountText) }.onDelete { items.remove(atOffsets: $0) }
            Button(L("إضافة صنف"), image: ImageResource(name: "icon-plus", bundle: .main)) { picking = true }
        } header: { Text(title) } footer: { if !items.isEmpty { Text(L("اضغط الصنف لتعديل كميته، واسحبه على جنب لحذفه.")) } }
        .popup(isPresented: $picking) { NavigationStack { FoodSearchView { p in items.append(Portion(food: p.food, servingIndex: p.servingIndex, quantity: p.quantity)) } } }
        .popup(item: $editing) { p in FoodDetailView(portion: p, change: true, onPick: { new in if let i = items.firstIndex(where: { $0.id == p.id }) { items[i] = new } }).feedback() }
    }
}

struct SavedMealEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var meal: SavedMeal
    var body: some View {
        LQForm {
            TextField(L("اسم الوجبة"), text: $meal.name)
            PortionsSection(title: L("الأصناف"), items: $meal.items)
            Section(L("المجموع")) { MacroLine(n: meal.nutrients) }
        }
        .titled(L("وجبة محفوظة"), draft: true).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("حفظ")) { let m = meal; if model.change(L("انحفظت الوجبة"), { try $0.store.save(m) }) { dismiss() } }
            .disabled(meal.name.trimmingCharacters(in: .whitespaces).isEmpty || meal.items.isEmpty) } }
    }
}

struct RecipeEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var recipe: Recipe
    /// Lines from an imported page that matched no food.
    var unmatched: [String] = []
    @State private var steps = ""
    var body: some View {
        LQForm {
            Section { TextField(L("اسم الوصفة"), text: $recipe.name); NumberField(title: L("عدد الحصص"), value: $recipe.servings) }
            PortionsSection(title: L("المكونات"), items: $recipe.ingredients)
            if !unmatched.isEmpty { Section(L("مكونات ما لقيناها، أضفها يدويًا")) { ForEach(unmatched, id: \.self) { Text($0) } } }
            Section(L("لكل حصة")) { MacroLine(n: recipe.perServing) }
            Section(L("الطريقة")) { TextField(L("كل خطوة في سطر"), text: $steps, axis: .vertical).lineLimit(3...) }
            if let u = recipe.url.flatMap(URL.init(string:)) { Link(L("فتح المصدر"), destination: u) }
        }
        .onAppear { steps = recipe.steps.joined(separator: "\n") }
        .titled(L("وصفة"), draft: true).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("حفظ")) {
            var r = recipe; r.steps = steps.split(whereSeparator: \.isNewline).map(String.init)
            if model.change(L("انحفظت الوصفة"), { try $0.store.save(r) }) { dismiss() }
        }.disabled(recipe.name.trimmingCharacters(in: .whitespaces).isEmpty || recipe.ingredients.isEmpty || recipe.servings <= 0) } }
    }
}

struct RecipeImportView: View {
    @Environment(AppModel.self) private var model
    @State private var link = ""
    @State private var busy = false
    @State private var error: String?
    @State private var result: (recipe: Recipe, unmatched: [String])?
    var body: some View {
        if let result { RecipeEditor(recipe: result.recipe, unmatched: result.unmatched) } else {
            LQForm {
                Section { TextField("https://", text: $link).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().environment(\.layoutDirection, .leftToRight) }
                    footer: { Text(L("نقرأ المكونات من صفحة الوصفة ونطابقها مع الأغذية. راجع الكميات قبل الحفظ.")) }
                if let error { Text(error).foregroundStyle(Color.over) }
                Button { Task { await load() } } label: { if busy { ProgressView() } else { Text(L("استيراد")) } }.disabled(busy || link.isEmpty)
            }
            .titled(L("استيراد وصفة")).navigationBarTitleDisplayMode(.inline)
        }
    }
    private func load() async {
        let s = link.trimmingCharacters(in: .whitespaces)
        guard let u = URL(string: s.contains("://") ? s : "https://" + s), u.scheme == "https", u.host() != nil else { error = L("اكتب رابطًا يبدأ بـ https"); return }
        busy = true; error = nil
        defer { busy = false }
        do {
            let (d, _) = try await URLSession.shared.data(from: u)
            guard let page = RecipeImporter.parse(html: String(decoding: d, as: UTF8.self)) else { error = L("ما لقينا وصفة مقروءة في هالصفحة."); return }
            let parser = PhraseParser()
            var items: [Portion] = [], miss: [String] = []
            for l in page.ingredients { if let p = parser.line(l)?.resolve(in: model.foods) { items.append(p) } else { miss.append(l) } }
            result = (Recipe(name: page.name, servings: page.servings, ingredients: items, steps: page.steps, url: u.absoluteString), miss)
        } catch { self.error = L("تعذر فتح الصفحة.") }
    }
}
