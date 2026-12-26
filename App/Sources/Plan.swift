import SwiftUI
import LuqmaCore

struct PlanView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = 0
    @AppStorage("planVeg") private var veg = false
    @AppStorage("planQuick") private var quick = false
    @AppStorage("groceriesDone") private var done = ""
    @State private var confirm = false
    @Namespace private var ns

    var body: some View {
        let days = (0..<7).map { Day.add(Day.key(), $0) }
        let plan = model.read([PlannedMeal]()) { try $0.store.between(PlannedMeal.self, days[0], days[6]) }
        NavigationStack {
            SkyScroll {
                VStack(alignment: .leading, spacing: 16) {
                    TabTitle(L("الخطة"), L("وصفات وخطة أسبوعك ومقاضيه"))
                    Chips(items: [(0, L("الوصفات")), (1, L("خطتي")), (2, L("المقاضي"))], pick: $tab)
                    Group {
                        switch tab { case 0: RecipesTab(); case 1: week(days, plan); default: groceries(plan) }
                    }
                    .transition(.opacity.combined(with: .offset(y: 14)))
                }
                .padding(.top, 6).padding(.bottom, 116)
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(L("خطة جديدة تستبدل الخطة الحالية"), isPresented: $confirm, titleVisibility: .visible) { Button(L("استبدال"), role: .destructive) { make(days, plan) } }
        }
    }

    private func open(_ c: CatalogRecipe, _ from: String, @ViewBuilder _ label: () -> some View) -> some View {
        NavigationLink { RecipeDetail(item: c).zoomTarget(from + c.id, ns).covers() } label: { label().zoomSource(from + c.id, ns) }.buttonStyle(.press)
    }

    // MARK: Week

    @ViewBuilder private func week(_ days: [String], _ plan: [PlannedMeal]) -> some View {
        Card(L("خطة على قد هدفك")) {
            Text(L("نختار الوجبات والكميات حسب هدف سعراتك وبروتينك.")).lq(14, .regular, .mute)
            Toggle(L("نباتي"), isOn: $veg).font(.lq(16)); Toggle(L("وصفات سريعة فقط"), isOn: $quick).font(.lq(16))
            Button { if plan.isEmpty { make(days, plan) } else { confirm = true } } label: { HStack(spacing: 8) { Icon("sparkle", 19); Text(plan.isEmpty ? L("أنشئ خطة 7 أيام") : L("أنشئ خطة جديدة")) } }
                .buttonStyle(plan.isEmpty ? .primary : .soft)
        }
        if plan.isEmpty { Empty(icon: "calendar-blank", title: L("ما عندك خطة"), text: L("أنشئ خطة وتطلع لك وجبات الأسبوع هنا.")) }
        ForEach(Array(days.enumerated()), id: \.element) { i, d in
            let m = plan.filter { $0.date == d }.sorted { ($0.meal == 3 ? 9 : $0.meal) < ($1.meal == 3 ? 9 : $1.meal) }
            if !m.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) { Text(dayTitle(d)).lq(18, .semi).accessibilityAddTraits(.isHeader); Spacer(); Text("\(model.energy(m.map { $0.recipe.perServing.calories * $0.servings }.reduce(0, +))) \(model.energyUnit)").lq(14, .medium, .mute) }.padding(.top, 8)
                    Rows(m) { planned($0) }
                }
                .rise(min(i, 4))
            }
        }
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
        if list.isEmpty { Empty(icon: "shopping-cart", title: L("القائمة فاضية"), text: L("أنشئ خطة وتطلع لك المقاضي هنا.")).card(0) }
        else {
            HStack(spacing: 14) {
                ZStack { Ring(value: Double(got), goal: Double(list.count), color: .brand, warns: false); Icon("shopping-cart", 22).foregroundStyle(Color.brand) }.frame(width: 60, height: 60)
                VStack(alignment: .leading, spacing: 1) { Text(L("\(got) من \(list.count) في السلة")).lq(17, .semi).contentTransition(.numericText()); Text(L("مقاضي الأيام اللي ما سجلتها")).lq(13, .regular, .mute) }
                Spacer()
                ShareLink(item: list.map { "• \(tr($0.name)): \(amount($0.grams))" }.joined(separator: "\n")) { Round("export") }.buttonStyle(.press).accessibilityLabel(L("مشاركة القائمة"))
            }
            .card()
            Rows(list, id: \.name) { g in
                let on = checked.contains(g.name)
                Button { animate { var c = checked; if on { c.remove(g.name) } else { c.insert(g.name) }; done = c.sorted().joined(separator: "|") } } label: {
                    HStack(spacing: 12) {
                        Icon("check", 16).foregroundStyle(Color.onBrand).scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0).frame(width: 28, height: 28).background(on ? Color.brand : .clear, in: Circle()).overlay { Circle().strokeBorder(on ? Color.brand : .mute.opacity(0.4), lineWidth: 2) }
                        Text(tr(g.name)).lq(16, .medium, on ? .mute : .ink).strikethrough(on).multilineTextAlignment(.leading)
                        Spacer(); Text(amount(g.grams)).lq(14, .regular, .mute)
                    }
                    .padding(.vertical, 12).contentShape(Rectangle())
                }
                .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).sensoryFeedback(.impact(weight: .light), trigger: on)
            }
        }
    }
    private func amount(_ g: Double) -> String { g >= 1000 ? "\(Fmt.num(g / 1000, 2)) \(L("كغ"))" : "\(Fmt.int(g)) \(L("غ"))" }

    private func make(_ days: [String], _ old: [PlannedMeal]) {
        var o = PlanOptions(); o.vegetarian = veg; o.quickOnly = quick
        let new = Planner.plan(days: days, goal: { model.journal.goal(on: $0).base }, catalog: model.catalog, options: o, seed: .random(in: 0 ... .max))
        done = ""
        animate { model.change(L("خطتك جاهزة")) { j in for m in old { try j.store.delete(m) }; try j.store.save(all: new) } }
    }
    private func swap(_ p: PlannedMeal) {
        let kind: RecipeTag = p.meal == 0 ? .breakfast : p.meal == 3 ? .snack : .main, want = p.recipe.perServing.calories * p.servings
        guard let c = model.catalog.filter({ $0.tags.contains(kind) && $0.id != p.recipe.id && (!veg || $0.tags.contains(.vegetarian)) && (!quick || $0.tags.contains(.quick)) }).randomElement() else { model.show(L("ما فيه بديل بهالخيارات")); return }
        var x = p; x.recipe = c.recipe; x.logged = false; x.servings = min(2.5, max(0.5, (want / c.recipe.perServing.calories * 4).rounded() / 4))
        let y = x
        animate { model.change { try $0.store.save(y) } }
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
