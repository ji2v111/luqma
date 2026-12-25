import SwiftUI
import LuqmaCore

struct FoodSearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var meal: Int
    /// When set, picking a food returns it (for meals and recipes) instead of logging it.
    var onPick: ((Portion) -> Void)?

    enum Scope: String, CaseIterable { case all = "الكل", meals = "وجباتي", recipes = "وصفاتي", foods = "أغذيتي" }
    @State private var scope = Scope.all
    @State private var text = ""
    @State private var results: [Food] = []
    @State private var online: [Food] = []
    @State private var searching = false
    @State private var netError: String?
    @State private var frequent = false
    @State private var detail: Portion?
    @State private var added = 0
    @State private var tool: Tool?
    @State private var editFood: Food?

    var body: some View {
        VStack(spacing: 0) {
            Picker("المصدر", selection: $scope) { ForEach(Scope.allCases.filter { onPick == nil || $0 != .meals }, id: \.self) { Text($0.rawValue).tag($0) } }
                .pickerStyle(.segmented).padding(.horizontal, 16).padding(.vertical, 8)
            List {
                switch scope {
                case .all: all
                case .meals: meals
                case .recipes: recipes
                case .foods: foods
                }
            }
            .listStyle(.plain)
        }
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "ابحث عن أكل")
        .autocorrectionDisabled()
        .onSubmit(of: .search) { Task { await searchOnline() } }
        .task(id: text) {
            online = []; netError = nil
            try? await Task.sleep(for: .milliseconds(120))
            if !Task.isCancelled { results = model.foods.search(text) }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(onPick == nil ? "" : "اختر مكونًا")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(added > 0 ? "تم (\(added))" : "إغلاق") { dismiss() } }
            if onPick == nil {
                ToolbarItem(placement: .principal) {
                    Menu { MealPicker(meal: $meal) } label: { HStack(spacing: 4) { Text(model.mealName(meal)).font(.headline); Image(systemName: "chevron.down").font(.caption) } }
                }
            }
        }
        .navigationDestination(item: $editFood) { CreateFoodView(editing: $0) }
        .navigationDestination(item: $tool) { t in
            switch t {
            case .barcode: BarcodeView(meal: meal)
            case .voice: VoiceView(meal: meal)
            case .scan: MealScanView(meal: meal)
            case .quick: QuickAddView(meal: meal)
            }
        }
        .sheet(item: $detail) { p in
            NavigationStack { FoodDetailView(portion: p, meal: meal, onPick: onPick.map { f in { f($0); dismiss() } }, onLogged: { added += 1 }) }
        }
    }

    private func matches(_ s: String) -> Bool { text.isEmpty || TextNorm.fold(s).contains(TextNorm.fold(text)) }
    private func quick(_ p: Portion) {
        if let onPick { onPick(p); dismiss() } else { model.log([p], meal: meal); added += 1 }
    }
    private func row(_ p: Portion) -> some View {
        Button { detail = p } label: { FoodRow(p) { quick(p) } }.foregroundStyle(.primary)
    }

    @ViewBuilder private var all: some View {
        if text.isEmpty {
            if onPick == nil {
                HStack(spacing: 8) {
                    tool(.barcode)
                    tool(.voice)
                    tool(.scan)
                    tool(.quick)
                }
                .listRowSeparator(.hidden)
            }
            let fav = model.read([Favorite]()) { try $0.store.all(Favorite.self) }
            if !fav.isEmpty { Section("المفضلة") { ForEach(fav) { row(Portion(food: $0.food)) } } }
            let h = model.read([Portion]()) { try $0.history(byFrequency: frequent) }
            Section {
                if h.isEmpty { Text("الأصناف اللي تسجلها تطلع هنا عشان تضيفها بضغطة.").foregroundStyle(.secondary) }
                ForEach(h, id: \.food.id) { row($0) }
            } header: {
                HStack { Text("السجل"); Spacer(); Picker("ترتيب", selection: $frequent) { Text("الأحدث").tag(false); Text("الأكثر").tag(true) }.pickerStyle(.menu) }
            }
        } else {
            let mine = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.filter { matches($0.food.name) }.map(\.food)
            let used = Dictionary(model.read([Portion]()) { try $0.history() }.map { ($0.food.id, $0) }, uniquingKeysWith: { a, _ in a })
            ForEach(mine + results) { f in row(used[f.id] ?? Portion(food: f)) }
            Section {
                ForEach(online) { row(Portion(food: $0)) }
                if searching { HStack { ProgressView(); Text("نبحث في Open Food Facts") } }
                else if let netError { Text(netError).foregroundStyle(.secondary) }
                Button("ابحث في الإنترنت عن \"\(text)\"", systemImage: "globe") { Task { await searchOnline() } }.disabled(searching)
                NavigationLink { CreateFoodView(name: text) { p in detail = p } } label: { Label("أضف صنفًا جديدًا", systemImage: "plus") }
            }
        }
    }
    private func tool(_ t: Tool) -> some View {
        Button { tool = t } label: {
            VStack(spacing: 6) { Image(systemName: t.icon).font(.title3); Text(t.rawValue).font(.caption.weight(.medium)) }
                .frame(maxWidth: .infinity, minHeight: 64).background(Color.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder private var meals: some View {
        let list = model.read([SavedMeal]()) { try $0.store.all(SavedMeal.self) }.filter { matches($0.name) }
        NavigationLink { SavedMealEditor(meal: SavedMeal(name: "", items: [])) } label: { Label("إنشاء وجبة", systemImage: "plus") }
        ForEach(list) { m in
            NavigationLink { SavedMealEditor(meal: m) } label: {
                FoodRow(name: m.name, detail: m.items.map(\.food.name).joined(separator: "، "), calories: m.nutrients.calories) { model.log(m.items, meal: meal); added += 1 }
            }
            .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(m) } } }
        }
    }
    @ViewBuilder private var recipes: some View {
        let list = model.read([Recipe]()) { try $0.store.all(Recipe.self) }.filter { matches($0.name) }
        NavigationLink { RecipeEditor(recipe: Recipe(name: "", servings: 1, ingredients: [])) } label: { Label("إنشاء وصفة", systemImage: "plus") }
        NavigationLink { RecipeImportView() } label: { Label("استيراد وصفة من رابط", systemImage: "link") }
        ForEach(list) { r in
            NavigationLink { RecipeEditor(recipe: r) } label: { FoodRow(Portion(food: r.asFood)) { quick(Portion(food: r.asFood)) } }
                .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(r) } } }
        }
    }
    @ViewBuilder private var foods: some View {
        let list = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.filter { matches($0.food.name) }
        NavigationLink { CreateFoodView(name: "") { p in detail = p } } label: { Label("إنشاء صنف", systemImage: "plus") }
        ForEach(list) { f in
            row(Portion(food: f.food)).swipeActions {
                Button("حذف", role: .destructive) { model.change { try $0.store.delete(f) } }
                Button("تعديل") { editFood = f.food }.tint(.brand)
            }
        }
    }

    private func searchOnline() async {
        guard !text.isEmpty, let r = OpenFoodFacts.searchRequest(text) else { return }
        let asked = text
        searching = true; netError = nil
        defer { searching = false }
        do {
            let (d, resp) = try await URLSession.shared.data(for: r)
            guard asked == text else { return }
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let have = Set(results.map(\.id))
            online = OpenFoodFacts.parseSearch(d).filter { !have.contains($0.id) }
            if online.isEmpty { netError = "ما لقينا نتائج إضافية." }
        } catch is CancellationError {} catch { if asked == text { netError = "تعذر البحث. تأكد من الإنترنت وحاول مرة ثانية." } }
    }
}

enum Tool: String, Hashable {
    case barcode = "باركود", voice = "صوت", scan = "تصوير", quick = "سريعة"
    var icon: String { switch self { case .barcode: "barcode.viewfinder"; case .voice: "mic"; case .scan: "camera"; case .quick: "bolt" } }
}

struct FoodDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var portion: Portion
    @State var meal: Int
    var entry: DiaryEntry?
    var onPick: ((Portion) -> Void)?
    var onLogged: (() -> Void)?
    @State private var time = Date()

    var body: some View {
        let n = portion.nutrients, f = portion.food
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(f.name).font(.title2.bold())
                    if let e = f.nameEn { Text(e).font(.subheadline).foregroundStyle(.secondary).environment(\.layoutDirection, .leftToRight) }
                    Text([f.brand, "المصدر: \(f.source.label)"].compactMap { $0 }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                Picker("حجم الحصة", selection: $portion.servingIndex) { ForEach(f.servings.indices, id: \.self) { Text(f.servings[$0].label).tag($0) } }
                NumberField(title: "عدد الحصص", value: $portion.quantity)
                if onPick == nil { MealPicker(meal: $meal); DatePicker("الوقت", selection: $time, displayedComponents: .hourAndMinute) }
            }
            Section {
                HStack(spacing: 20) {
                    MacroDonut(n: n).frame(width: 96, height: 96)
                    ForEach([Nutrient.carbs, .protein, .fat]) { k in
                        VStack(spacing: 4) {
                            Text("\(Fmt.num(n[k])) غ").font(.body.weight(.semibold).monospacedDigit()).foregroundStyle(k.color)
                            Text(k == .carbs ? "كارب" : k.name).font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                let g = model.journal.goal(on: model.day).base.calories
                Text("\(Fmt.int(n.calories / max(g, 1) * 100))٪ من هدف سعراتك اليوم").font(.subheadline).foregroundStyle(.secondary)
            }
            Section("القيم الغذائية") {
                ForEach(Nutrient.allCases) { k in
                    LabeledContent(k.name) { Text(n.reported(k).map { "\(Fmt.num($0)) \(k.unit)" } ?? "غير متوفر").monospacedDigit() }
                }
            }
        }
        .feedback()
        .navigationTitle(entry == nil ? "تفاصيل الصنف" : "تعديل").navigationBarTitleDisplayMode(.inline)
        .onAppear { if let entry { time = entry.loggedAt } }
        .toolbar {
            CloseButton(dismiss: dismiss)
            ToolbarItem(placement: .topBarTrailing) {
                let fav = model.read(false) { try $0.store.get(Favorite.self, f.id) != nil }
                Button { model.change { try fav ? $0.store.delete(Favorite(food: f)) : $0.store.save(Favorite(food: f)) } } label: { Image(systemName: fav ? "heart.fill" : "heart") }
                    .accessibilityLabel(fav ? "إزالة من المفضلة" : "إضافة للمفضلة")
            }
            ToolbarItem(placement: .confirmationAction) { Button(entry == nil ? "إضافة" : "حفظ", action: save).disabled(portion.quantity <= 0) }
        }
    }

    private func save() {
        if let onPick { dismiss(); onPick(portion); return }
        let base = Day.date(entry?.date ?? model.day), hm = Calendar.current.dateComponents([.hour, .minute], from: time)
        let at = Day.calendar.date(bySettingHour: hm.hour ?? 12, minute: hm.minute ?? 0, second: 0, of: base) ?? time
        if var e = entry {
            e.portion = portion; e.meal = meal; e.loggedAt = at
            if model.change("انحفظ التعديل", { try $0.store.save(e) }) { dismiss() }
        } else { model.log([portion], meal: meal, at: at); onLogged?(); dismiss() }
    }
}

struct MacroDonut: View {
    @Environment(AppModel.self) private var model
    var n: Nutrients
    var body: some View {
        let parts = [(n.carbs * 4, Color.carbs), (n.protein * 4, Color.protein), (n.fat * 9, Color.fat)], t = max(parts.map(\.0).reduce(0, +), 0.001)
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 10)
            ForEach(0..<3, id: \.self) { i in
                let a = parts[..<i].map(\.0).reduce(0, +) / t
                Circle().trim(from: a, to: a + parts[i].0 / t).stroke(parts[i].1, lineWidth: 10).rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) { Text(model.energy(n.calories)).font(.headline.monospacedDigit()); Text(model.energyUnit).font(.caption2).foregroundStyle(.secondary) }
        }
        .padding(5).accessibilityElement(children: .combine)
    }
}
