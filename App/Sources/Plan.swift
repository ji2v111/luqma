import SwiftUI
import LuqmaCore

struct PlanView: View {
    @Environment(AppModel.self) private var model
    @State private var o = PlanChoices.load()
    @State private var building = false
    @State private var place: PlanPick.Place?
    @AppStorage("groceriesDone") private var done = ""
    @State private var confirm = false
    @Namespace private var ns

    var body: some View {
        @Bindable var model = model
        let days = (0..<14).map { Day.add(Day.key(), $0) }
        let plan = model.read([PlannedMeal]()) { try $0.store.between(PlannedMeal.self, days[0], days[13]) }
        NavigationStack {
            SkyScroll {
                VStack(alignment: .leading, spacing: 16) {
                    TabTitle(L("الخطة"), L("وصفات وخطة أسبوعك ومقاضيه"))
                    Chips(items: [(0, L("الوصفات")), (1, L("خطتي")), (2, L("المقاضي"))], pick: $model.planTab)
                    Group {
                        switch model.planTab { case 0: RecipesTab(); case 1: week(days, plan); default: groceries(plan) }
                    }
                    .transition(.opacity.combined(with: .offset(y: 14)))
                }
                .padding(.top, 6).padding(.bottom, 116)
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(L("خطة جديدة تستبدل الخطة الحالية"), isPresented: $confirm, titleVisibility: .visible) { Button(L("استبدال"), role: .destructive) { make(o, days, plan) } }
            .navigationDestination(isPresented: $building) { PlanBuilder(hasPlan: !plan.isEmpty) { make($0, days, plan) }.covers() }
            .onChange(of: building) { _, b in if !b { o = PlanChoices.load() } }
            .popup(item: $place) { PlanPick(place: $0) }
        }
    }

    private func open(_ c: CatalogRecipe, _ from: String, @ViewBuilder _ label: () -> some View) -> some View {
        NavigationLink { RecipeDetail(item: c).zoomTarget(from + c.id, ns).covers() } label: { label().zoomSource(from + c.id, ns) }.buttonStyle(.press)
    }

    // MARK: Week

    @ViewBuilder private func week(_ days: [String], _ plan: [PlannedMeal]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(L("خطة على قد هدفك")).lq(17, .semi).accessibilityAddTraits(.isHeader); Spacer(); if !plan.isEmpty { Button(L("عدّل الخيارات")) { building = true }.font(.lq(15, .semi)).foregroundStyle(Color.brand) } }
            Text(L("اختر وجباتك ومطابخك وما لا تأكله، ونوزع سعراتك وبروتينك عليها")).lq(14, .regular, .mute)
            Flow(spacing: 7) { ForEach(facts, id: \.self) { f in Button { building = true } label: { Text(f).lq(13, .medium, .brand).padding(.horizontal, 13).frame(minHeight: 34).background(Color.brandSoft, in: Capsule()) }.buttonStyle(.press) } }
            Button { if plan.isEmpty { building = true } else { confirm = true } } label: { HStack(spacing: 8) { Icon("sparkle", 19); Text(plan.isEmpty ? L("ابنِ خطتك") : L("أنشئ خطة جديدة")) } }
                .buttonStyle(plan.isEmpty ? .primary : .soft)
        }
        .card()
        if !plan.isEmpty, let n = PlanChoices.note(o.slots) { SplitNote(title: n.0) }
        if plan.isEmpty { Empty(icon: "calendar-blank", title: L("ما عندك خطة"), text: L("ابنِ خطتك وتطلع لك وجبات كل يوم هنا")) }
        ForEach(Array(days.enumerated()), id: \.element) { i, d in
            let m = plan.filter { $0.date == d }.sorted { ($0.meal == 3 ? 9 : $0.meal) < ($1.meal == 3 ? 9 : $1.meal) }
            if !m.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    heading(d, m, plan)
                    Rows(m) { planned($0) }
                }
                .rise(min(i, 4))
            }
        }
    }
    private var facts: [String] {
        let noMeat = PlanRules.meats.allSatisfy(o.out.contains)
        var f = [(o.meals.map { model.mealName($0) } + (o.snacks > 0 ? [L("سناك") + (o.snacks > 1 ? " × \(o.snacks)" : "")] : [])).joined(separator: L("، "))]
        f.append(o.kitchens.isEmpty ? L("كل المطابخ") : o.kitchens.count == 1 ? tr(o.kitchens[0]) : L("\(o.kitchens.count) مطبخ"))
        if o.minutes > 0 { f.append(L("لين \(o.minutes) دقيقة")) }
        if noMeat { f.append(L("بدون لحوم")) }
        f += o.out.filter { !(noMeat && PlanRules.meats.contains($0)) }.prefix(4).map { L("بدون \(PlanChoices.food($0))") }
        if o.moreProtein { f.append(L("بروتين أكثر")) }
        if o.cookTwice { f.append(L("طبخ كل يومين")) }
        return f
    }
    private func heading(_ d: String, _ m: [PlannedMeal], _ plan: [PlannedMeal]) -> some View {
        let t = m.map { $0.recipe.perServing * $0.servings }.total()
        return HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 0) {
                Text(dayTitle(d)).lq(18, .semi).accessibilityAddTraits(.isHeader)
                Text("\(model.energy(t.calories)) \(model.energyUnit)" + L("، ") + L("بروتين \(Fmt.int(t.protein)) غ")).lq(13, .regular, .mute)
            }
            Spacer()
            Menu { ForEach(Array(Set(o.meals + [3])).sorted(), id: \.self) { k in Button(model.mealName(k)) { add(d, k) } } } label: { Icon("plus", 20).frame(width: 44, height: 44) }.accessibilityLabel(L("أضف وصفة لهذا اليوم"))
            Button { again(d, plan) } label: { Icon("arrows-clockwise", 20).frame(width: 44, height: 44) }.accessibilityLabel(L("غيّر وجبات هذا اليوم"))
        }
        .foregroundStyle(Color.ink).padding(.top, 8)
    }
    private func planned(_ p: PlannedMeal) -> some View {
        HStack(spacing: 12) {
            open(model.catalog.first { $0.id == p.recipe.id } ?? CatalogRecipe(recipe: p.recipe, tags: [], minutes: 0), "plan" + p.id) {
                HStack(spacing: 12) {
                    Plate(p.recipe.asFood, 54)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr(p.recipe.name)).lq(15, .semi, .ink).multilineTextAlignment(.leading)
                        Text(model.mealName(p.meal) + L("، ") + L("\(Fmt.num(p.servings, 2)) حصة") + L("، ") + model.energy(p.recipe.perServing.calories * p.servings)).lq(13, .regular, .mute)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            if p.logged { Round("check", fill: .brand, tint: .onBrand).accessibilityLabel(L("مسجلة")) }
            else {
                Menu {
                    Button(L("بدّلها بوصفة ثانية")) { swap(p) }
                    if p.servings > 0.5 { Button(L("قلل الكمية")) { resize(p, -0.25) } }
                    if p.servings < 4 { Button(L("زد الكمية")) { resize(p, 0.25) } }
                    Button(L("حذف"), role: .destructive) { model.change { try $0.store.delete(p) } }
                } label: { Icon("dots-three", 22).foregroundStyle(Color.mute).frame(width: 36, height: 44) }.accessibilityLabel(L("خيارات \(tr(p.recipe.name))"))
                Button { log(p) } label: { Round("plus") }.buttonStyle(Press(scale: 0.86)).accessibilityLabel(L("سجّل \(tr(p.recipe.name))"))
            }
        }
        .padding(.vertical, 9)
    }
    private func log(_ p: PlannedMeal) {
        var x = p; x.logged = true
        let y = x
        model.change(L("انضافت لليوميات")) { try $0.add([Portion(food: p.recipe.asFood, quantity: p.servings)], day: p.date, meal: min(p.meal, $0.settings.mealNames.count - 1)); try $0.store.save(y) }
    }

    // MARK: Groceries

    @ViewBuilder private func groceries(_ plan: [PlannedMeal]) -> some View {
        let list = Planner.groceries(plan.filter { !$0.logged }), checked = Set(done.split(separator: "|").map(String.init)), got = list.filter { checked.contains($0.name) }.count
        if list.isEmpty { Empty(icon: "shopping-cart", title: L("القائمة فاضية"), text: L("أنشئ خطة وتطلع لك المقاضي هنا")).card(0) }
        else {
            HStack(spacing: 14) {
                ZStack { Ring(value: Double(got), goal: Double(list.count), color: .brand, warns: false); Icon("shopping-cart", 22).foregroundStyle(Color.brand) }.frame(width: 60, height: 60)
                VStack(alignment: .leading, spacing: 1) { Text(L("\(got) من \(list.count) في السلة")).lq(17, .semi).contentTransition(.numericText()); Text(L("مقاضي الأيام اللي ما سجلتها")).lq(13, .regular, .mute) }
                Spacer()
            }
            .card()
            let text = list.filter { !checked.contains($0.name) }.map { "• \(buy($0.name)): \(amount($0.grams))" }.joined(separator: "\n")
            HStack(spacing: 10) {
                Button { UIPasteboard.general.string = text; model.show(L("انتسخت المقاضي")) } label: { HStack(spacing: 8) { Icon("copy", 19); Text(L("انسخ المقاضي")) } }.buttonStyle(.primary).disabled(got == list.count)
                ShareLink(item: text) { HStack(spacing: 8) { Icon("export", 19); Text(L("مشاركة")) } }.buttonStyle(.soft)
            }
            Rows(list, id: \.name) { g in
                let on = checked.contains(g.name)
                Button { animate { var c = checked; if on { c.remove(g.name) } else { c.insert(g.name) }; done = c.sorted().joined(separator: "|") } } label: {
                    HStack(spacing: 12) {
                        Icon("check", 16).foregroundStyle(Color.onBrand).scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0).frame(width: 28, height: 28).background(on ? Color.brand : .clear, in: Circle()).overlay { Circle().strokeBorder(on ? Color.brand : .mute.opacity(0.4), lineWidth: 2) }
                        Text(buy(g.name)).lq(16, .medium, on ? .mute : .ink).strikethrough(on).multilineTextAlignment(.leading)
                        Spacer(); Text(amount(g.grams)).lq(14, .regular, .mute)
                    }
                    .padding(.vertical, 12).contentShape(Rectangle())
                }
                .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).sensoryFeedback(.impact(weight: .light), trigger: on)
            }
        }
    }
    /// "رز بسمتي مطبوخ" is bought as "رز بسمتي".
    private func buy(_ n: String) -> String { model.foods.named(n).map { Cooking.name($0) } ?? tr(n) }
    private func amount(_ g: Double) -> String { g >= 1000 ? "\(Fmt.num(g / 1000, 2)) \(L("كغ"))" : "\(Fmt.int(g)) \(L("غ"))" }

    @discardableResult private func make(_ options: PlanOptions, _ days: [String], _ old: [PlannedMeal]) -> Bool {
        let new = Planner.plan(days: Array(days.prefix(options.days)), goal: { model.journal.goal(on: $0).base }, catalog: model.catalog, options: options, seed: .random(in: 0 ... .max))
        guard !new.isEmpty else { model.show(L("ما قدرنا نبني خطة بهالاختيارات")); return false }
        done = ""
        animate { model.change(L("خطتك جاهزة")) { j in for m in old { try j.store.delete(m) }; try j.store.save(all: new) } }
        return true
    }
    /// New meals for one day; what was already logged stays.
    private func again(_ d: String, _ plan: [PlannedMeal]) {
        let old = plan.filter { $0.date == d }, eaten = Set(old.filter(\.logged).map(\.meal))
        let new = Planner.plan(days: [d], goal: { model.journal.goal(on: $0).base }, catalog: model.catalog, options: o, seed: .random(in: 0 ... .max)).filter { !eaten.contains($0.meal) }
        guard !new.isEmpty else { model.show(L("ما فيه بديل بهالخيارات")); return }
        animate { model.change(L("تغيرت وجبات اليوم")) { j in for m in old where !m.logged { try j.store.delete(m) }; try j.store.save(all: new) } }
    }
    private func resize(_ p: PlannedMeal, _ by: Double) { var x = p; x.servings += by; let y = x; animate { model.change { try $0.store.save(y) } } }
    private func swap(_ p: PlannedMeal) {
        let n = p.recipe.perServing * p.servings, side = model.catalog.first { $0.id == p.recipe.id }.map { Planner.isSide($0, for: p.meal) } ?? false
        place = PlanPick.Place(title: L("بدّل \(tr(p.recipe.name))"), meal: p.meal, calories: n.calories, protein: n.protein, side: side, not: p.recipe.id) { c, q in
            var x = p; x.recipe = c.recipe; x.servings = q; x.logged = false
            let y = x; animate { model.change { try $0.store.save(y) } }
        }
    }
    private func add(_ d: String, _ meal: Int) {
        let g = model.journal.goal(on: d).base, share = o.slots.first { $0.meal == meal }?.share ?? 0.1
        place = PlanPick.Place(title: L("أضف إلى \(model.mealName(meal))"), meal: meal, calories: g.calories * share, protein: g.protein * share, not: nil) { c, q in
            let m = PlannedMeal(date: d, meal: meal, recipe: c.recipe, servings: q)
            animate { model.change(L("انضافت للخطة")) { try $0.store.save(m) } }
        }
    }
}

/// The large heading at the top of a tab.
struct TabTitle: View {
    var title: String, sub: String
    init(_ t: String, _ s: String) { title = t; sub = s }
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) { Text(title).lq(30, .bold).accessibilityAddTraits(.isHeader); Text(sub).lq(14).opacity(0.75) }
            Spacer(minLength: 8)
            CloudButton()
            LookButtons()
        }
    }
}
