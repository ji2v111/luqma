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
                        switch tab { case 0: recipes; case 1: week(days, plan); default: groceries(plan) }
                    }
                    .transition(.opacity.combined(with: .offset(y: 14)))
                }
                .padding(.top, 6).padding(.bottom, 116)
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(L("خطة جديدة تستبدل الخطة الحالية"), isPresented: $confirm, titleVisibility: .visible) { Button(L("استبدال"), role: .destructive) { make(days, plan) } }
        }
    }

    // MARK: Recipes

    private func open(_ c: CatalogRecipe, _ from: String, @ViewBuilder _ label: () -> some View) -> some View {
        NavigationLink { RecipeDetail(item: c).zoomTarget(from + c.id, ns).covers() } label: { label().zoomSource(from + c.id, ns) }.buttonStyle(.press)
    }
    @ViewBuilder private var recipes: some View {
        let fav = Set(model.read([Favorite]()) { try $0.store.all(Favorite.self) }.map(\.id))
        let s = model.summary(Day.key()), browsing = text.isEmpty && tag == nil
        let hero = Planner.suggestions(model.catalog, remaining: Nutrients(calories: s.remaining, protein: max(0, s.goal.target.protein - s.food.protein))).first ?? model.catalog.first
        if browsing, let hero { heroCard(hero, fav.contains("recipe:" + hero.id)) }
        HStack(spacing: 12) { Icon("magnifying-glass", 20).foregroundStyle(Color.mute); TextField(L("ابحث في الوصفات"), text: $text).autocorrectionDisabled() }
            .padding(.horizontal, 18).frame(minHeight: 54).background(Color.card, in: Capsule())
        Chips(items: [(RecipeTag?.none, L("كل الأنواع"))] + RecipeTag.allCases.map { (RecipeTag?.some($0), tr($0.rawValue)) }, pick: $tag)
        if browsing {
            shelf(L("بروتين عالي"), .highProtein); shelf(L("جاهزة بسرعة"), .quick); shelf(L("فطورك"), .breakfast)
            Heading(L("كل الوصفات"))
        }
        let q = TextNorm.fold(text)
        let list = model.catalog.filter { (tag == nil || $0.tags.contains(tag!)) && (q.isEmpty || TextNorm.fold($0.recipe.name).contains(q) || TextNorm.fold(tr($0.recipe.name)).contains(q)) }
            .sorted { fav.contains("recipe:" + $0.id) && !fav.contains("recipe:" + $1.id) }
        if list.isEmpty { Empty(icon: "fork-knife", title: L("ما لقينا وصفة"), text: L("جرّب اسمًا ثانيًا أو نوعًا ثانيًا.")).card(0) }
        else {
            Rows(list) { c in
                open(c, "row") {
                    HStack(spacing: 14) {
                        Plate(c.recipe.asFood, 58)
                        VStack(alignment: .leading, spacing: 2) { Text(tr(c.recipe.name)).lq(16, .semi, .ink).multilineTextAlignment(.leading); Text(facts(c)).lq(13, .regular, .mute) }
                        Spacer(minLength: 0)
                        if fav.contains("recipe:" + c.id) { Icon("heart-fill", 18).foregroundStyle(Color.protein) }
                    }
                    .padding(.vertical, 9).contentShape(Rectangle())
                }
            }
        }
    }
    private func facts(_ c: CatalogRecipe) -> String { "\(model.energy(c.recipe.perServing.calories)) \(model.energyUnit)" + L("، ") + L("بروتين \(Fmt.int(c.recipe.perServing.protein)) غ") + L("، ") + L("\(c.minutes) دقيقة") }

    private func heroCard(_ c: CatalogRecipe, _ fav: Bool) -> some View {
        let meal = model.mealNow
        return open(c, "hero") {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [Color(hex: 0x17505C), Color(hex: 0x0B2F38)], startPoint: .top, endPoint: .bottom)
                Plate(c.recipe.asFood, 250).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: Lang.isEnglish ? 34 : -34, y: -34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("تناسب الباقي من يومك")).font(.lq(13, .medium)).opacity(0.8)
                    Text(tr(c.recipe.name)).font(.lq(25, .bold)).multilineTextAlignment(.leading)
                    Text(facts(c)).font(.lq(14)).opacity(0.85)
                    HStack(spacing: 10) {
                        Button { model.day = Day.key(); model.log([Portion(food: c.recipe.asFood)], meal: meal) } label: { Text(L("أضفها إلى \(model.mealName(meal))")).lq(15, .semi, Color(hex: 0x0B2F38)).padding(.horizontal, 22).frame(minHeight: 48).background(.white, in: Capsule()) }.buttonStyle(.press)
                        Button { favourite(c, fav) } label: { Icon(fav ? "heart-fill" : "heart", 21).frame(width: 48, height: 48).background(.white.opacity(0.16), in: Circle()) }.buttonStyle(.press).accessibilityLabel(fav ? L("إزالة من المفضلة") : L("إضافة للمفضلة"))
                    }
                    .padding(.top, 14)
                }
                .foregroundStyle(.white).padding(22)
            }
            .frame(height: 328).clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge).rise()
    }
    private func shelf(_ title: String, _ t: RecipeTag) -> some View {
        let tints: [UInt32] = [0xF3D9D2, 0xFCE3A9, 0xF7CF97, 0xCFE8DB], list = Array(model.catalog.filter { $0.tags.contains(t) }.prefix(8))
        return VStack(alignment: .leading, spacing: 12) {
            Heading(title, link: (L("الكل"), { animate { tag = t } }))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, c in
                        open(c, "shelf\(t.rawValue)") {
                            VStack(alignment: .leading, spacing: 2) {
                                Plate(c.recipe.asFood, 116).frame(maxWidth: .infinity)
                                Spacer(minLength: 0)
                                Text(tr(c.recipe.name)).lq(15, .semi, Color(hex: 0x2B1A10)).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.8)
                                Text("\(model.energy(c.recipe.perServing.calories)) \(model.energyUnit)").lq(13, .medium, Color(hex: 0x2B1A10).opacity(0.7))
                            }
                            .padding(14).frame(width: 166, height: 212, alignment: .leading).background(Color(hex: tints[i % 4]), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                        }
                    }
                }
            }
            .scrollClipDisabled().dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }
    private func favourite(_ c: CatalogRecipe, _ fav: Bool) { let f = Favorite(food: c.recipe.asFood); model.change { try fav ? $0.store.delete(f) : $0.store.save(f) } }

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

struct RecipeDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var item: CatalogRecipe
    @State private var meal = 0
    @State private var servings = 1.0
    @State private var cooked = Set<Int>()
    var body: some View {
        let r = item.recipe, food = r.asFood, fav = model.read(false) { try $0.store.get(Favorite.self, food.id) != nil }, n = r.perServing * servings
        ScrollView {
            VStack(spacing: 0) {
                ZStack {
                    LinearGradient(colors: [Color(hex: 0x17505C), Color(hex: 0x0B2F38)], startPoint: .top, endPoint: .bottom)
                    Plate(food, 262).padding(.top, 50).rise()
                }
                .frame(height: 380).padding(.top, -60)
                VStack(alignment: .leading, spacing: 16) {
                    Text(tr(r.name)).lq(26, .bold).accessibilityAddTraits(.isHeader)
                    if item.minutes > 0 {
                        HStack(spacing: 8) { badge("clock", L("\(item.minutes) دقيقة")); ForEach(item.tags.prefix(3)) { badge($0 == .vegetarian ? "leaf" : "check", tr($0.rawValue)) } }
                    }
                    VStack(alignment: .leading, spacing: 10) { MacroLine(n: n); Text(L("لـ \(Fmt.num(servings, 2)) حصة")).lq(13, .regular, .mute) }.card()
                    VStack(alignment: .leading, spacing: 10) {
                        HStack { Text(L("عدد الحصص")).lq(16, .semi); Spacer(); Text(Fmt.num(servings, 2)).lq(26, .bold, .brand).contentTransition(.numericText(value: servings)) }
                        Ruler(value: $servings, range: 0.25...10, step: 0.25, label: L("عدد الحصص"), major: 4, spacing: 15, height: 66)
                    }
                    .card()
                    MealChips(meal: $meal)
                    Heading(L("المكونات (\(Fmt.num(r.servings)) حصص)"))
                    Rows(r.ingredients) { p in
                        HStack(spacing: 12) { Plate(p.food, 40); Text(p.food.title).lq(15, .medium); Spacer(); Text("\(Fmt.num(p.quantity)) \(L("غ"))").lq(14, .regular, .mute) }.padding(.vertical, 8)
                    }
                    Heading(L("الطريقة"))
                    VStack(spacing: 0) {
                        ForEach(Array(r.steps.enumerated()), id: \.offset) { i, s in
                            let on = cooked.contains(i)
                            Button { animate { if on { cooked.remove(i) } else { cooked.insert(i) } } } label: {
                                HStack(alignment: .top, spacing: 14) {
                                    ZStack { Text("\(i + 1)").lq(15, .bold, .brand).opacity(on ? 0 : 1); Icon("check", 16).foregroundStyle(Color.onBrand).opacity(on ? 1 : 0) }.frame(width: 34, height: 34).background(on ? Color.brand : .brandSoft, in: Circle())
                                    Text(tr(s)).lq(16, .regular, on ? .mute : .ink).multilineTextAlignment(.leading).padding(.top, 4).frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 10).contentShape(Rectangle())
                            }
                            .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .card(14)
                }
                .padding(20).padding(.bottom, 90)
                .background(Color.page, in: UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36, style: .continuous)).padding(.top, -34)
            }
        }
        .ignoresSafeArea(edges: .top).background(Color.page).scrollIndicators(.hidden)
        .overlay(alignment: .top) {
            HStack {
                Button { dismiss() } label: { Icon(Icon.back, 20).frame(width: 44, height: 44).glass(Circle()) }.buttonStyle(.press).accessibilityLabel(L("رجوع"))
                Spacer()
                LookButtons()
                Button { model.change { try fav ? $0.store.delete(Favorite(food: food)) : $0.store.save(Favorite(food: food)) } } label: { Icon(fav ? "heart-fill" : "heart", 21).foregroundStyle(fav ? Color(hex: 0xC01F3F) : .ink).frame(width: 44, height: 44).glass(Circle()) }
                    .buttonStyle(.press).sensoryFeedback(.impact(weight: .light), trigger: fav).accessibilityLabel(fav ? L("إزالة من المفضلة") : L("إضافة للمفضلة"))
            }
            .padding(.horizontal, 18).padding(.top, 6)
        }
        .overlay(alignment: .bottom) {
            Button(L("أضف إلى \(model.mealName(meal))")) { model.log([Portion(food: food, quantity: servings)], meal: meal); dismiss() }.buttonStyle(.primary).padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 8)
                .background { LinearGradient(colors: [.page.opacity(0), .page], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45)).ignoresSafeArea() }
        }
        .toolbar(.hidden, for: .navigationBar).onAppear { meal = model.mealNow }
    }
    private func badge(_ icon: String, _ t: String) -> some View { HStack(spacing: 5) { Icon(icon, 14); Text(t).font(.lq(13, .medium)).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(Color.brand).padding(.horizontal, 12).frame(minHeight: 32).background(Color.brandSoft, in: Capsule()) }
}
