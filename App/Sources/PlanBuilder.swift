import SwiftUI
import LuqmaCore

/// Lines of chips, as many on each line as fit.
struct Flow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(proposal.width ?? 320, subviews).size }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let at = place(bounds.width, subviews).at
        for (i, s) in subviews.enumerated() { s.place(at: CGPoint(x: bounds.minX + at[i].x, y: bounds.minY + at[i].y), proposal: ProposedViewSize(width: min(bounds.width, s.sizeThatFits(.unspecified).width), height: nil)) }
    }
    private func place(_ width: CGFloat, _ subviews: Subviews) -> (at: [CGPoint], size: CGSize) {
        var at: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified), w = min(z.width, width)
            if x > 0, x + w > width { x = 0; y += line + spacing; line = 0 }
            at.append(CGPoint(x: x, y: y)); x += w + spacing; line = max(line, z.height)
        }
        return (at, CGSize(width: width, height: y + line))
    }
}

/// A chip that is on or off. `no` marks something left out.
struct Tag: View {
    var text: String, on: Bool, no = false, count: Int?
    var tap: () -> Void
    init(_ text: String, on: Bool, no: Bool = false, count: Int? = nil, tap: @escaping () -> Void) { self.text = text; self.on = on; self.no = no; self.count = count; self.tap = tap }
    var body: some View {
        Button { animate { tap() } } label: {
            HStack(spacing: 6) {
                if no { Icon(on ? "x" : "minus", 14) }
                Text(text).font(.lq(14, .medium)).strikethrough(no && on)
                if let count { Text("\(count)").font(.lq(12)).opacity(0.65) }
            }
            .foregroundStyle(on ? (no ? Color.white : .onBrand) : no ? .ink : .brand).padding(.horizontal, 16).frame(minHeight: 42)
            .background(on ? (no ? Color.over : .brand) : no ? .page : .brandSoft, in: Capsule())
        }
        .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).sensoryFeedback(.selection, trigger: on)
    }
}

/// The plan's choices, kept on this phone. The first version had two switches; they carry over.
@MainActor enum PlanChoices {
    static func load() -> PlanOptions {
        let d = UserDefaults.standard
        if let s = d.data(forKey: "planOptions"), let o = try? JSONDecoder().decode(PlanOptions.self, from: s) { return o }
        var o = PlanOptions()
        if d.bool(forKey: "planVeg") { o.out = PlanRules.meats }
        if d.bool(forKey: "planQuick") { o.minutes = 30 }
        return o
    }
    static func save(_ o: PlanOptions) { if let s = try? JSONEncoder().encode(o) { UserDefaults.standard.set(s, forKey: "planOptions") } }
    /// What dividing the day this way means for the person.
    static func note(_ slots: [PlanOptions.Slot]) -> (String, String)? {
        guard let big = slots.filter({ $0.meal < 3 }).map(\.times).max(), big >= 1.2 else { return nil }
        let meals = Set(slots.map(\.meal)).count, n = meals == 1 ? L("وجبة وحدة") : meals == 2 ? L("وجبتين") : L("\(meals) وجبات")
        return (L("أكل يومك كامل صار على \(n)، فكل وجبة تقريبًا قد نصيب \(Fmt.num((big * 4).rounded() / 4, 2)) شخص من الوجبة المعتادة"), L("بدل ما نكبّر صحن واحد نضيف جنبه طبق أو طبقين، والبروتين يتوزع بنفس النسبة"))
    }
    static func color(_ meal: Int) -> Color { [Color.carbs, .brand, .water, .protein][min(meal, 3)] }
    static func food(_ id: String) -> String { tr(PlanRules.foodGroups.first { $0.id == id }?.name ?? id) }
}

struct SplitNote: View {
    var title: String, text: String? = nil
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Icon("info", 19).foregroundStyle(Color.carbs).padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) { Text(title).lq(14, .semi, .ink); if let text { Text(text).lq(13, .regular, .mute) } }
            Spacer(minLength: 0)
        }
        .padding(15).background(Color.carbs.opacity(0.14), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).accessibilityElement(children: .combine)
    }
}

/// Which meals, how the day is divided, what is left out, and which kitchens.
struct PlanBuilder: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var hasPlan: Bool
    var make: (PlanOptions) -> Bool
    @State private var o = PlanChoices.load()
    @State private var ok: [CatalogRecipe] = []
    @State private var names: [String] = []
    @State private var counts: [String: Int] = [:]
    @State private var text = ""
    @State private var open: String?
    @State private var confirm = false
    private static let faces = ["شكشوكة", "كبسة لحم", "سلمون مطبوخ"]
    private static let kinds: [RecipeTag] = [.soup, .salad, .sweet, .drink]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                meals.rise(0); without.rise(1); kitchens.rise(2); kinds.rise(3); time.rise(4); days.rise(5)
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively).background(Color.page.ignoresSafeArea())
        .navigationTitle(L("ابنِ خطتك")).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { foot }
        .onAppear {
            names = Array(Set(model.catalog.flatMap { $0.recipe.ingredients.map(\.food.name) }))
            for c in model.catalog { for k in c.kitchens { counts[k, default: 0] += 1 } }
            ok = Planner.allowed(model.catalog, o)
        }
        .onChange(of: o) { _, n in PlanChoices.save(n); ok = Planner.allowed(model.catalog, n) }
        .confirmationDialog(L("خطة جديدة تستبدل الخطة الحالية"), isPresented: $confirm, titleVisibility: .visible) { Button(L("استبدال"), role: .destructive) { go() } }
    }
    private func part(_ t: String, _ sub: String?, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) { Text(t).lq(22, .bold).accessibilityAddTraits(.isHeader); if let sub { Text(sub).lq(14, .regular, .mute) } }
            content()
        }
    }
    private func go() { if make(o) { dismiss() } }

    // MARK: Foot

    private var foot: some View {
        let need = Set(o.slots.map(\.meal)).sorted(), pool = need.map { m in (m, ok.filter { $0.tags.contains(Planner.kind(of: m)) }.count) }
        let none = pool.filter { $0.1 == 0 }.map { model.mealName($0.0) }, few = pool.filter { (1..<4).contains($0.1) }.map { model.mealName($0.0) }
        return VStack(spacing: 10) {
            Group {
                if !none.isEmpty { Text(L("ما فيه وصفات لـ\(none.joined(separator: L(" و"))) بهالاختيارات. زد المطابخ أو قلل المحظورات")).foregroundStyle(Color.over) }
                else if !few.isEmpty { Text(L("خيارات \(few.joined(separator: L(" و"))) قليلة، فبتتكرر الوصفات")).foregroundStyle(Color.mute) }
                else { Text(L("\(ok.count) وصفة تناسب اختياراتك")).foregroundStyle(Color.mute).contentTransition(.numericText(value: Double(ok.count))) }
            }
            .font(.lq(14)).multilineTextAlignment(.center)
            Button { if hasPlan { confirm = true } else { go() } } label: { HStack(spacing: 8) { Icon("sparkle", 19); Text(L("أنشئ خطة \(o.days) أيام")) } }.buttonStyle(.primary).disabled(!none.isEmpty)
        }
        .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 8)
        .background(LinearGradient(stops: [.init(color: .page.opacity(0), location: 0), .init(color: .page, location: 0.2)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    // MARK: Meals

    private var meals: some View {
        part(L("وش وجبات يومك؟"), L("اختر اللي تاكلها فعلًا، ونوزع سعراتك وبروتينك عليها")) {
            HStack(spacing: 10) { ForEach(0..<3, id: \.self) { mealTile($0) } }
            VStack(alignment: .leading, spacing: 14) {
                Stepper(value: Binding(get: { o.snacks }, set: { v in animate { o.snacks = v } }), in: 0...3) {
                    VStack(alignment: .leading, spacing: 0) { Text(L("سناك")).lq(16, .medium); Text(o.snacks == 0 ? L("بدون سناك") : "\(o.snacks)").lq(13, .regular, .mute).contentTransition(.numericText()) }
                }
                split
                if let n = PlanChoices.note(o.slots) { SplitNote(title: n.0, text: n.1).transition(.scale(scale: 0.96).combined(with: .opacity)) }
            }
            .card()
        }
    }
    private func mealTile(_ m: Int) -> some View {
        let on = o.meals.contains(m)
        return Button {
            animate { let n = on ? o.meals.filter { $0 != m } : (o.meals + [m]).sorted(); if !n.isEmpty { o.meals = n } }
        } label: {
            VStack(spacing: 6) {
                Plate(model.foods.named(Self.faces[m]), 68).saturation(on ? 1 : 0.1).opacity(on ? 1 : 0.55).scaleEffect(on ? 1 : 0.86)
                Text(model.mealName(m)).lq(15, .semi, on ? .onBrand : .ink).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.vertical, 14).padding(.horizontal, 6).frame(maxWidth: .infinity).background(on ? Color.brand : .card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).sensoryFeedback(.selection, trigger: on)
    }
    private var split: some View {
        let slots = o.slots, goal = model.journal.goal(on: Day.key()).base, shown = Set(slots.map(\.meal)).sorted()
        return VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                HStack(spacing: 4) {
                    ForEach(Array(slots.enumerated()), id: \.offset) { _, s in
                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(PlanChoices.color(s.meal)).frame(width: max(8, (g.size.width - CGFloat(slots.count - 1) * 4) * s.share))
                    }
                }
            }
            .frame(height: 20).accessibilityHidden(true)
            ForEach(shown, id: \.self) { m in splitRow(m, slots.filter { $0.meal == m }, goal) }
        }
    }
    private func splitRow(_ m: Int, _ s: [PlanOptions.Slot], _ goal: Nutrients) -> some View {
        let share = s.map(\.share).reduce(0, +)
        return HStack(spacing: 12) {
            Circle().fill(PlanChoices.color(m)).frame(width: 12, height: 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(model.mealName(m) + (s.count > 1 ? " × \(s.count)" : "")).lq(15, .semi, .ink)
                Text("\(model.energy(goal.calories * share)) \(model.energyUnit)" + L("، ") + L("بروتين \(Fmt.int(goal.protein * share)) غ")).lq(13, .regular, .mute).contentTransition(.numericText())
            }
            Spacer(minLength: 4)
            if m < 3 {
                Menu {
                    Picker(L("حجم \(model.mealName(m))"), selection: Binding(get: { o.sizes[m] ?? 1 }, set: { v in animate { o.sizes[m] = v } })) { ForEach(Self.sizes, id: \.0) { Text($0.1).tag($0.0) } }
                } label: {
                    HStack(spacing: 6) { Text(Self.sizes.first { $0.0 == o.sizes[m] ?? 1 }?.1 ?? "").lq(14, .semi, .brand); Icon("caret-down", 12).foregroundStyle(Color.brand) }.padding(.horizontal, 14).frame(minHeight: 40).background(Color.page, in: Capsule())
                }
                .accessibilityLabel(L("حجم \(model.mealName(m))"))
            } else { Text("\(Int((share * 100).rounded()))%").lq(15, .semi, .mute) }
        }
        .frame(minHeight: 48)
    }
    private static var sizes: [(Double, String)] { [(0.7, L("خفيفة")), (1, L("عادية")), (1.35, L("كبيرة"))] }

    // MARK: Left out

    private func flip(_ ids: [String]) { o.out = ids.allSatisfy(o.out.contains) ? o.out.filter { !ids.contains($0) } : o.out + ids.filter { !o.out.contains($0) } }
    private var found: [String] {
        let q = TextNorm.fold(text)
        return q.isEmpty ? [] : Array(names.filter { !o.out.contains($0) && (TextNorm.fold($0).contains(q) || TextNorm.fold(tr($0)).contains(q)) }.sorted { ($0.count, $0) < ($1.count, $1) }.prefix(8))
    }
    private var without: some View {
        let own = o.out.filter { x in !PlanRules.foodGroups.contains { $0.id == x } }
        return part(L("وش ما تاكل؟"), L("أي وصفة فيها شي تشيله ما تدخل خطتك")) {
            VStack(alignment: .leading, spacing: 14) {
                Text(L("أكثر الأشياء اللي يشيلونها الناس")).lq(15, .semi)
                Flow {
                    Tag(L("كل اللحوم"), on: PlanRules.meats.allSatisfy(o.out.contains), no: true) { flip(PlanRules.meats) }
                    ForEach(PlanRules.foodGroups) { g in Tag(tr(g.name), on: o.out.contains(g.id), no: true) { flip([g.id]) } }
                }
                HStack(spacing: 10) {
                    Icon("magnifying-glass", 19).foregroundStyle(Color.mute)
                    TextField(L("شيل صنف ثاني، مثل: زبيب"), text: $text).font(.lq(16)).autocorrectionDisabled()
                    if !text.isEmpty { Button { text = "" } label: { Icon("x", 16).foregroundStyle(Color.mute).frame(width: 32, height: 44) }.accessibilityLabel(L("مسح")) }
                }
                .padding(.horizontal, 16).frame(minHeight: 50).background(Color.page, in: Capsule())
                if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                    if found.isEmpty { Text(L("ما فيه وصفة عندنا تستخدم «\(text)»")).lq(14, .regular, .mute) }
                    else { Flow { ForEach(found, id: \.self) { n in Tag(tr(n), on: false, no: true) { flip([n]); text = "" } } } }
                }
                if !own.isEmpty { Flow { ForEach(own, id: \.self) { n in Tag(tr(n), on: true, no: true) { flip([n]) } } } }
                if !o.out.isEmpty { Text(L("نستبعد حسب مكونات الوصفة المكتوبة. إذا عندك حساسية راجع المكونات بنفسك")).lq(12, .regular, .mute) }
            }
            .card()
        }
    }

    // MARK: Kitchens

    private func put(_ list: [String], _ add: Bool) { o.kitchens = add ? o.kitchens + list.filter { !o.kitchens.contains($0) } : o.kitchens.filter { !list.contains($0) } }
    private func box(_ list: [String], _ name: String, _ size: CGFloat = 30) -> some View {
        let n = list.filter(o.kitchens.contains).count, all = n == list.count
        return Button { animate { put(list, !all) } } label: {
            RoundedRectangle(cornerRadius: size / 3, style: .continuous).fill(n > 0 ? Color.brand : .clear)
                .overlay { RoundedRectangle(cornerRadius: size / 3, style: .continuous).strokeBorder(n > 0 ? Color.clear : .mute.opacity(0.4), lineWidth: 2) }
                .overlay { if n > 0 { Icon(all ? "check" : "minus", 15).foregroundStyle(Color.onBrand) } }
                .frame(width: size, height: size).frame(minWidth: 40, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.press).accessibilityLabel(name).accessibilityValue(n == 0 ? "" : "\(n)/\(list.count)").accessibilityAddTraits(all ? .isSelected : [])
    }
    private var kitchens: some View {
        part(L("من أي مطابخ؟"), L("اختر مجموعة كاملة أو افتحها واختر منها")) {
            VStack(alignment: .leading, spacing: 4) {
                let every = o.kitchens.isEmpty
                Button { animate { o.kitchens = [] } } label: {
                    HStack(spacing: 12) {
                        Round("globe-hemisphere", 42, fill: every ? .onBrand.opacity(0.18) : .brandSoft, tint: every ? .onBrand : .brand)
                        Text(L("كل المطابخ")).lq(16, .semi, every ? .onBrand : .ink); Spacer(); if every { Icon("check", 19).foregroundStyle(Color.onBrand) }
                    }
                    .padding(.vertical, 8).padding(.horizontal, 14).background(every ? Color.brand : .page, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                }
                .buttonStyle(.press).accessibilityAddTraits(every ? .isSelected : [])
                ForEach(PlanRules.kitchenGroups) { group($0) }
            }
            .card()
        }
    }
    @ViewBuilder private func group(_ g: PlanRules.KitchenGroup) -> some View {
        let all = g.kitchens, n = all.filter(o.kitchens.contains).count, up = open == g.name
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                box(all, tr(g.name))
                Button { animate(.spring(response: 0.4, dampingFraction: 0.88)) { open = up ? nil : g.name } } label: {
                    HStack { Text(tr(g.name)).lq(17, .semi, .ink); Spacer(); Text(n > 0 ? L("\(n) من \(all.count)") : L("\(all.count) مطبخ")).lq(13, .regular, .mute); Icon("caret-down", 15).foregroundStyle(Color.mute).rotationEffect(.degrees(up ? 180 : 0)) }
                        .frame(minHeight: 52).contentShape(Rectangle())
                }
                .buttonStyle(.press).accessibilityHint(up ? L("إغلاق") : "")
            }
            if up {
                ForEach(g.parts, id: \.name) { p in
                    if g.parts.count > 1 { HStack(spacing: 4) { box(p.kitchens, tr(p.name), 25); Text(tr(p.name)).lq(15, .semi) } }
                    Flow { ForEach(p.kitchens, id: \.self) { k in let on = o.kitchens.contains(k); Tag(tr(k), on: on, count: counts[k] ?? 0) { put([k], !on) } } }.padding(.bottom, 8)
                }
                .transition(.opacity.combined(with: .offset(y: -8)))
            }
            Color.line.frame(height: 1)
        }
    }

    // MARK: The rest

    private var kinds: some View {
        part(L("أنواع الأكل"), L("اضغط على النوع اللي ما تبيه")) {
            Flow { ForEach(Self.kinds) { k in let on = !o.skip.contains(k.rawValue); Tag(tr(k.rawValue), on: on) { if on { o.skip.append(k.rawValue) } else { o.skip.removeAll { $0 == k.rawValue } } } } }
        }
    }
    private var time: some View {
        part(L("وقت الطبخ"), nil) { Chips(items: [(0, L("أي وقت")), (15, L("لين 15 دقيقة")), (30, L("لين 30 دقيقة")), (60, L("لين ساعة"))], pick: $o.minutes) }
    }
    private var days: some View {
        part(L("كم يوم؟"), nil) {
            Chips(items: [1, 3, 5, 7, 14].map { n in (n, n == 1 ? L("يوم واحد") : n > 10 ? L("\(n) يوم") : L("\(n) أيام")) }, pick: $o.days)
            VStack(spacing: 14) {
                Toggle(isOn: $o.cookTwice) { VStack(alignment: .leading, spacing: 0) { Text(L("اطبخ مرة وكل يومين")).lq(16); Text(L("غداك وعشاك يتكررون في اليوم اللي بعده")).lq(13, .regular, .mute) } }
                Color.line.frame(height: 1)
                Toggle(isOn: $o.moreProtein) { VStack(alignment: .leading, spacing: 0) { Text(L("ركّز على البروتين")).lq(16); Text(L("نقدّم الوصفات اللي توصلك لهدف البروتين")).lq(13, .regular, .mute) } }
            }
            .card()
        }
    }
}

/// Another recipe for a place in the plan: the closest first, or any other by search.
struct PlanPick: View {
    struct Place: Identifiable { let id = UUID(); var title: String, meal: Int, calories: Double, protein: Double, side = false, not: String? = nil; var done: @MainActor (CatalogRecipe, Double) -> Void }
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var place: Place
    @State private var side = false
    @State private var text = ""
    @State private var shown = 20
    @State private var near: [CatalogRecipe] = []
    private var kcal: Double { side ? min(place.calories, 250) : place.calories }
    private var list: [CatalogRecipe] {
        let q = TextNorm.fold(text)
        if q.isEmpty { return near }
        return model.catalog.filter { c in [c.recipe.name, tr(c.recipe.name)].contains { TextNorm.fold($0).contains(q) } || c.recipe.ingredients.contains { TextNorm.fold(tr($0.food.name)).contains(q) } }
    }
    private func load() { near = Planner.options(for: place.meal, calories: kcal, protein: place.protein, catalog: model.catalog, options: PlanChoices.load(), side: side).filter { $0.id != place.not } }
    var body: some View {
        let list = list
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if text.isEmpty { Chips(items: [(false, L("طبق أساسي")), (true, L("شي جنبه"))], pick: $side) }
                    if list.isEmpty { Empty(icon: "fork-knife", title: L("ما لقينا وصفة"), text: L("جرّب اسمًا ثانيًا أو نوعًا ثانيًا")).card(0) }
                    else {
                        Rows(Array(list.prefix(shown))) { row($0) }
                        if list.count > shown { Button(L("عرض المزيد (\(list.count - shown))")) { shown += 20 }.buttonStyle(.soft) }
                    }
                }
                .padding(18)
            }
            .background(Color.page.ignoresSafeArea()).searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: L("ابحث في كل الوصفات"))
            .navigationTitle(place.title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("إغلاق")) { dismiss() } } }
        }
        .onAppear { side = place.side; load() }.onChange(of: side) { load(); shown = 20 }
    }
    private func row(_ c: CatalogRecipe) -> some View {
        let n = Planner.servings(c, kcal)
        return Button { place.done(c, side ? 1 : n); dismiss() } label: {
            HStack(spacing: 12) {
                Plate(c.recipe.asFood, 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr(c.recipe.name)).lq(15, .semi, .ink).multilineTextAlignment(.leading)
                    Text([tr(c.kitchen), L("\(c.minutes) دقيقة"), L("بروتين \(Fmt.int(c.per.protein * n)) غ")].joined(separator: L("، "))).lq(13, .regular, .mute).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0); Text(model.energy(c.per.calories * n)).lq(16, .semi, .ink)
            }
            .padding(.vertical, 9).contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
}
