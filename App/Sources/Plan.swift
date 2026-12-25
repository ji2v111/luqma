import SwiftUI
import LuqmaCore

struct PlanView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = 0
    @State private var tag: RecipeTag?
    @State private var text = ""
    @AppStorage("planVeg") private var veg = false
    @AppStorage("planQuick") private var quick = false
    @AppStorage("groceriesDone") private var done = ""
    @State private var confirm = false

    var body: some View {
        let days = (0..<7).map { Day.add(Day.key(), $0) }
        let plan = model.read([PlannedMeal]()) { try $0.store.between(PlannedMeal.self, days[0], days[6]) }
        NavigationStack {
            List {
                Picker("القسم", selection: $tab) { Text("الوصفات").tag(0); Text("خطتي").tag(1); Text("المقاضي").tag(2) }.pickerStyle(.segmented).listRowSeparator(.hidden)
                switch tab {
                case 0: recipes
                case 1: week(days, plan)
                default: groceries(plan)
                }
            }
            .navigationTitle("الخطة")
            .searchable(text: $text, prompt: "ابحث في الوصفات")
            .confirmationDialog("خطة جديدة تستبدل الخطة الحالية", isPresented: $confirm, titleVisibility: .visible) { Button("استبدال", role: .destructive) { make(days, plan) } }
        }
    }

    @ViewBuilder private var recipes: some View {
        let fav = Set(model.read([Favorite]()) { try $0.store.all(Favorite.self) }.map(\.id))
        Picker("النوع", selection: $tag) { Text("كل الأنواع").tag(RecipeTag?.none); ForEach(RecipeTag.allCases) { Text($0.rawValue).tag(RecipeTag?.some($0)) } }
        let list = model.catalog.filter { (tag == nil || $0.tags.contains(tag!)) && (text.isEmpty || TextNorm.fold($0.recipe.name).contains(TextNorm.fold(text))) }
            .sorted { fav.contains("recipe:" + $0.id) && !fav.contains("recipe:" + $1.id) }
        ForEach(list) { c in
            NavigationLink { RecipeDetail(item: c) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(c.recipe.name).font(.body.weight(.semibold)); if fav.contains("recipe:" + c.id) { Image(systemName: "heart.fill").font(.caption).foregroundStyle(Color.protein) } }
                    Text("\(model.energy(c.recipe.perServing.calories)) \(model.energyUnit) · بروتين \(Fmt.int(c.recipe.perServing.protein))غ · \(c.minutes) دقيقة").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private func week(_ days: [String], _ plan: [PlannedMeal]) -> some View {
        Section {
            Toggle("نباتي", isOn: $veg); Toggle("وصفات سريعة فقط", isOn: $quick)
            Button(plan.isEmpty ? "أنشئ خطة 7 أيام" : "أنشئ خطة جديدة", systemImage: "wand.and.stars") { if plan.isEmpty { make(days, plan) } else { confirm = true } }
        } footer: { Text("نختار الوجبات والكميات حسب هدف سعراتك وبروتينك.") }
        ForEach(days, id: \.self) { d in
            let m = plan.filter { $0.date == d }
            if !m.isEmpty { Section {
                ForEach(m) { p in
                    HStack {
                        NavigationLink { RecipeDetail(item: CatalogRecipe(recipe: p.recipe, tags: [], minutes: 0)) } label: {
                            VStack(alignment: .leading, spacing: 2) { Text(p.recipe.name); Text("\(model.mealName(p.meal)) · \(Fmt.num(p.servings, 2)) حصة · \(model.energy(p.recipe.perServing.calories * p.servings))").font(.footnote).foregroundStyle(.secondary) }
                        }
                        Button(p.logged ? "مسجلة" : "سجّل") {
                            var x = p; x.logged = true
                            model.change("انضافت لليوميات") { try $0.add([Portion(food: p.recipe.asFood, quantity: p.servings)], day: p.date, meal: min(p.meal, $0.settings.mealNames.count - 1)); try $0.store.save(x) }
                        }.buttonStyle(.bordered).disabled(p.logged)
                    }
                    .swipeActions { Button("حذف", role: .destructive) { model.change { try $0.store.delete(p) } }
                        Button("بدّل") { swap(p) }.tint(.brand) }
                }
            } header: { HStack { Text(dayTitle(d)); Spacer(); Text(model.energy(m.map { $0.recipe.perServing.calories * $0.servings }.reduce(0, +))) } } }
        }
    }

    @ViewBuilder private func groceries(_ plan: [PlannedMeal]) -> some View {
        let list = Planner.groceries(plan.filter { !$0.logged }), checked = Set(done.split(separator: "|").map(String.init))
        if list.isEmpty { Empty(icon: "cart", title: "القائمة فاضية", text: "أنشئ خطة وتطلع لك المقاضي هنا.") }
        ForEach(list, id: \.name) { g in
            let on = checked.contains(g.name)
            Button { var c = checked; if on { c.remove(g.name) } else { c.insert(g.name) }; done = c.sorted().joined(separator: "|") } label: {
                HStack { Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? Color.brand : .secondary); Text(g.name).strikethrough(on); Spacer()
                    Text(g.grams >= 1000 ? "\(Fmt.num(g.grams / 1000, 2)) كغ" : "\(Fmt.int(g.grams)) غ").monospacedDigit().foregroundStyle(.secondary) }.contentShape(Rectangle())
            }.foregroundStyle(.primary).accessibilityAddTraits(on ? .isSelected : [])
        }
        if !list.isEmpty { ShareLink("مشاركة القائمة", item: list.map { "• \($0.name): \(Fmt.int($0.grams)) غ" }.joined(separator: "\n")) }
    }

    private func make(_ days: [String], _ old: [PlannedMeal]) {
        var o = PlanOptions(); o.vegetarian = veg; o.quickOnly = quick
        let new = Planner.plan(days: days, goal: { model.journal.goal(on: $0).base }, catalog: model.catalog, options: o, seed: .random(in: 0 ... .max))
        done = ""
        model.change("خطتك جاهزة") { j in for m in old { try j.store.delete(m) }; try j.store.save(all: new) }
    }
    private func swap(_ p: PlannedMeal) {
        let kind: RecipeTag = p.meal == 0 ? .breakfast : p.meal == 3 ? .snack : .main, want = p.recipe.perServing.calories * p.servings
        guard let c = model.catalog.filter({ $0.tags.contains(kind) && $0.id != p.recipe.id && (!veg || $0.tags.contains(.vegetarian)) && (!quick || $0.tags.contains(.quick)) }).randomElement() else { model.show("ما فيه بديل بهالخيارات"); return }
        var x = p; x.recipe = c.recipe; x.logged = false; x.servings = min(2.5, max(0.5, (want / c.recipe.perServing.calories * 4).rounded() / 4))
        model.change { try $0.store.save(x) }
    }
}

struct RecipeDetail: View {
    @Environment(AppModel.self) private var model
    var item: CatalogRecipe
    @State private var meal = 0
    @State private var servings = 1.0
    var body: some View {
        let r = item.recipe, id = r.asFood.id, fav = model.read(false) { try $0.store.get(Favorite.self, id) != nil }
        List {
            Section { MacroLine(n: r.perServing) } header: { Text("لكل حصة") }
            Section { MealPicker(meal: $meal); NumberField(title: "عدد الحصص", value: $servings); Button("سجّل في \(dayTitle(model.day))") { model.log([Portion(food: r.asFood, quantity: servings)], meal: meal) }.disabled(servings <= 0) }
            Section("المكونات (\(Fmt.num(r.servings)) حصص)") { ForEach(r.ingredients) { LabeledContent($0.food.name, value: "\(Fmt.num($0.quantity)) غ") } }
            Section("الطريقة") { ForEach(Array(r.steps.enumerated()), id: \.offset) { i, s in Text("\(i + 1). \(s)") } }
        }
        .navigationTitle(r.name).navigationBarTitleDisplayMode(.inline).onAppear { meal = model.mealNow }
        .toolbar { Button { model.change { try fav ? $0.store.delete(Favorite(food: r.asFood)) : $0.store.save(Favorite(food: r.asFood)) } } label: { Image(systemName: fav ? "heart.fill" : "heart") }.accessibilityLabel("مفضلة") }
    }
}

struct CoachView: View {
    @Environment(AppModel.self) private var model
    @State private var turns: [(user: Bool, text: String)] = []
    @State private var text = ""
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        let key = Keychain.get(), s = model.summary(Day.key())
        let left = Nutrients(calories: s.remaining, protein: max(0, s.goal.target.protein - s.food.protein))
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Card("تحليل أسبوعك") { ForEach(model.read([Insight]()) { try Coach.week($0) }) { i in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: i.tone == .good ? "checkmark.circle.fill" : i.tone == .warn ? "exclamationmark.circle.fill" : "info.circle.fill").foregroundStyle(i.tone == .good ? Color.brand : i.tone == .warn ? .carbs : .fat)
                                VStack(alignment: .leading, spacing: 2) { Text(i.title).font(.body.weight(.semibold)); Text(i.body).font(.subheadline).foregroundStyle(.secondary) }
                            }
                        } }
                        Card("وش آكل الحين؟") {
                            let list = Planner.suggestions(model.catalog, remaining: left)
                            Text(list.isEmpty ? "وصلت هدفك اليوم. إذا جعت خذ شي خفيف." : "باقي لك \(model.energy(s.remaining)) \(model.energyUnit) و\(Fmt.int(left.protein))غ بروتين.").foregroundStyle(.secondary)
                            ForEach(list) { c in HStack {
                                NavigationLink { RecipeDetail(item: c) } label: { VStack(alignment: .leading) { Text(c.recipe.name); Text("\(model.energy(c.recipe.perServing.calories)) · بروتين \(Fmt.int(c.recipe.perServing.protein))غ").font(.footnote).foregroundStyle(.secondary) } }.buttonStyle(.plain)
                                Spacer(); Button("سجّل") { model.day = Day.key(); model.log([Portion(food: c.recipe.asFood)], meal: model.mealNow) }.buttonStyle(.bordered) } }
                        }
                        ForEach(turns.indices, id: \.self) { i in
                            Text(LocalizedStringKey(turns[i].text)).textSelection(.enabled).padding(12)
                                .background(turns[i].user ? Color.brand.opacity(0.15) : .card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .frame(maxWidth: .infinity, alignment: turns[i].user ? .trailing : .leading).id(i)
                        }
                        if busy { ProgressView().id("busy") }
                        if let error { Text(error).foregroundStyle(Color.over) }
                        if key == nil { Text("تقدر تسأل المدرب بحرية إذا أضفت مفتاح Claude من المزيد ثم الإعدادات. التحليل والاقتراحات فوق تشتغل بدون إنترنت.").font(.footnote).foregroundStyle(.secondary) }
                    }
                    .padding(16)
                }
                .onChange(of: turns.count) { _, n in withAnimation { proxy.scrollTo(n - 1, anchor: .bottom) } }
            }
            .background(Color.page).navigationTitle("المدرب")
            .safeAreaInset(edge: .bottom) {
                if let key {
                    HStack { TextField("اسأل المدرب", text: $text, axis: .vertical).lineLimit(1...4).padding(10).background(Color.card, in: RoundedRectangle(cornerRadius: 14))
                        Button { Task { await ask(key) } } label: { Image(systemName: "arrow.up.circle.fill").font(.title).frame(width: 44, height: 44) }.disabled(busy || text.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityLabel("إرسال") }
                    .padding(12).background(.bar)
                }
            }
        }
    }
    private func ask(_ key: String) async {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        turns.append((true, q)); text = ""; busy = true; error = nil
        defer { busy = false }
        do {
            let r = try Claude.coach(key: key, context: Coach.context(model.journal), turns: turns)
            let (d, resp) = try await URLSession.shared.data(for: r)
            turns.append((false, try Claude.text(d, status: (resp as? HTTPURLResponse)?.statusCode ?? 0)))
        } catch {
            turns.removeLast(); text = q
            self.error = (error as? Claude.Failure)?.message ?? "تعذر الاتصال. تأكد من الإنترنت وحاول مرة ثانية."
        }
    }
}
