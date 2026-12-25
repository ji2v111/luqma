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
        Form {
            Section { TextField("اسم الصنف", text: $name); TextField("الشركة (اختياري)", text: $brand); TextField("الباركود (اختياري)", text: $barcode).keyboardType(.numberPad) }
            Section { TextField("وصف الحصة، مثل: كوب", text: $serving); NumberField(title: "وزن الحصة (اختياري)", value: $grams, unit: "غ") } footer: { Text("اكتب الوزن إذا تبي تسجل بالغرام.") }
            Section("القيم لكل حصة") { ForEach([Nutrient.calories, .fat, .carbs, .protein]) { field($0) } }
            Section("اختياري") { ForEach(Nutrient.allCases.filter { ![.calories, .fat, .carbs, .protein].contains($0) }) { field($0) } }
        }
        .navigationTitle(editing == nil ? "صنف جديد" : "تعديل الصنف").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("حفظ", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || values[.calories] == nil) } }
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
        if model.change("انحفظ الصنف", { try $0.store.save(CustomFood(food: f)) }) { dismiss(); onSaved?(Portion(food: f)) }
    }
}

/// The ingredient rows shared by saved meals and recipes.
struct PortionsSection: View {
    var title: String
    @Binding var items: [Portion]
    @State private var picking = false
    @State private var editing: Portion?
    var body: some View {
        Section(title) {
            ForEach(items) { p in Button { editing = p } label: { FoodRow(p) }.foregroundStyle(.primary) }.onDelete { items.remove(atOffsets: $0) }
            Button("إضافة صنف", systemImage: "plus") { picking = true }
        }
        .sheet(isPresented: $picking) { NavigationStack { FoodSearchView(meal: 0) { p in items.append(Portion(food: p.food, servingIndex: p.servingIndex, quantity: p.quantity)) } } }
        .sheet(item: $editing) { p in NavigationStack { FoodDetailView(portion: p, meal: 0, onPick: { new in if let i = items.firstIndex(where: { $0.id == p.id }) { items[i] = new } }) } }
    }
}

struct SavedMealEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var meal: SavedMeal
    var body: some View {
        Form {
            TextField("اسم الوجبة", text: $meal.name)
            PortionsSection(title: "الأصناف", items: $meal.items)
            Section("المجموع") { MacroLine(n: meal.nutrients) }
        }
        .navigationTitle("وجبة محفوظة").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("حفظ") { let m = meal; if model.change("انحفظت الوجبة", { try $0.store.save(m) }) { dismiss() } }
            .disabled(meal.name.trimmingCharacters(in: .whitespaces).isEmpty || meal.items.isEmpty) } }
    }
}

struct MacroLine: View {
    @Environment(AppModel.self) private var model
    var n: Nutrients
    var body: some View {
        HStack { MacroDonut(n: n).frame(width: 84, height: 84)
            ForEach([Nutrient.carbs, .protein, .fat]) { k in VStack { Text("\(Fmt.int(n[k])) غ").font(.headline.monospacedDigit()).foregroundStyle(k.color); Text(k == .carbs ? "كارب" : k.name).font(.footnote).foregroundStyle(.secondary) }.frame(maxWidth: .infinity) } }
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
        Form {
            Section { TextField("اسم الوصفة", text: $recipe.name); NumberField(title: "عدد الحصص", value: $recipe.servings) }
            PortionsSection(title: "المكونات", items: $recipe.ingredients)
            if !unmatched.isEmpty { Section("مكونات ما لقيناها، أضفها يدويًا") { ForEach(unmatched, id: \.self) { Text($0) } } }
            Section("لكل حصة") { MacroLine(n: recipe.perServing) }
            Section("الطريقة") { TextField("كل خطوة في سطر", text: $steps, axis: .vertical).lineLimit(3...) }
            if let u = recipe.url.flatMap(URL.init(string:)) { Link("فتح المصدر", destination: u) }
        }
        .onAppear { steps = recipe.steps.joined(separator: "\n") }
        .navigationTitle("وصفة").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("حفظ") {
            var r = recipe; r.steps = steps.split(whereSeparator: \.isNewline).map(String.init)
            if model.change("انحفظت الوصفة", { try $0.store.save(r) }) { dismiss() }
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
            Form {
                Section { TextField("https://", text: $link).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().environment(\.layoutDirection, .leftToRight) }
                    footer: { Text("نقرأ المكونات من صفحة الوصفة ونطابقها مع الأغذية. راجع الكميات قبل الحفظ.") }
                if let error { Text(error).foregroundStyle(Color.over) }
                Button { Task { await load() } } label: { if busy { ProgressView() } else { Text("استيراد") } }.disabled(busy || link.isEmpty)
            }
            .navigationTitle("استيراد وصفة").navigationBarTitleDisplayMode(.inline)
        }
    }
    private func load() async {
        let s = link.trimmingCharacters(in: .whitespaces)
        guard let u = URL(string: s.contains("://") ? s : "https://" + s), u.scheme == "https", u.host() != nil else { error = "اكتب رابطًا يبدأ بـ https"; return }
        busy = true; error = nil
        defer { busy = false }
        do {
            let (d, _) = try await URLSession.shared.data(from: u)
            guard let page = RecipeImporter.parse(html: String(decoding: d, as: UTF8.self)) else { error = "ما لقينا وصفة مقروءة في هالصفحة."; return }
            let parser = PhraseParser()
            var items: [Portion] = [], miss: [String] = []
            for l in page.ingredients { if let p = parser.line(l)?.resolve(in: model.foods) { items.append(p) } else { miss.append(l) } }
            result = (Recipe(name: page.name, servings: page.servings, ingredients: items, steps: page.steps, url: u.absoluteString), miss)
        } catch { self.error = "تعذر فتح الصفحة." }
    }
}
