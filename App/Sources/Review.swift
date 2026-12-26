import SwiftUI
import LuqmaCore

/// A recipe from the coach, as it lies in the chat.
struct MadeCard: View {
    @Environment(AppModel.self) private var model
    var item: CatalogRecipe, kept: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Plate(item.recipe.asFood, 104).shadow(color: .black.opacity(0.35), radius: 10, y: 9)
                VStack(alignment: .leading, spacing: 2) {
                    Text(kept ? L("في وصفاتك") : L("وصفة جديدة")).font(.lq(13)).opacity(0.8)
                    Text(item.recipe.name).font(.lq(20, .bold)).lineLimit(2)
                    Text(item.about).font(.lq(14)).opacity(0.86).lineLimit(2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
            Flow(spacing: 7) {
                fact("flame", "\(model.energy(item.per.calories)) \(model.energyUnit)")
                fact("clock", L("\(item.minutes) دقيقة"))
                fact("shopping-cart", L("\(item.recipe.ingredients.count) مكونات"))
                fact("list-numbers", L("\(item.recipe.steps.count) خطوات"))
            }
            .padding(.horizontal, 18).padding(.bottom, 16)
            HStack(spacing: 9) { Icon(kept ? "seal-check" : "book-open", 19); Text(kept ? L("افتح الوصفة") : L("راجع الوصفة")).font(.lq(16, .semi)); Icon(Icon.forward, 16) }
                .frame(maxWidth: .infinity, minHeight: 54).background(.white.opacity(0.14))
        }
        .foregroundStyle(.white)
        .background(LinearGradient(colors: [Color.lagoon, Color.night], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous)).shadow(color: Color.night.opacity(0.26), radius: 15, y: 10)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private func fact(_ icon: String, _ t: String) -> some View { HStack(spacing: 5) { Icon(icon, 15); Text(t).font(.lq(13)) }.padding(.horizontal, 10).frame(minHeight: 32).background(.white.opacity(0.13), in: Capsule()) }
}

/// Nothing the AI writes is saved before the user has read it: the button that adds the recipe comes only when its last line has been on screen.
struct RecipeReview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var turn: String
    @State var recipe: Recipe
    /// How many of the page's stops were passed, and whether its end was seen.
    @State private var passed = 0
    @State private var read = false
    @State private var editing: Portion?
    private var stops: [String] { ["parts", "steps"] + stride(from: 2, to: recipe.steps.count, by: 2).map { "step\($0)" } + ["end"] }

    var body: some View {
        let c = CatalogRecipe(own: recipe), checks = Ask.check(recipe, model.askEnv()), stop = checks.contains { $0.state == .bad }
        ScrollViewReader { proxy in
            DishPage(food: recipe.asFood, height: 440, draft: true) { Orbit(item: c) } content: {
                VStack(spacing: 4) {
                    Text(L("مسودة، راجعها قبل ما تنضاف")).lq(14, .semi, .brand)
                    Text(recipe.name).lq(26, .bold).accessibilityAddTraits(.isHeader)
                    if !c.about.isEmpty { Text(c.about).lq(15, .regular, .mute).lineSpacing(5) }
                }
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                ReviewChecks(checks: checks)
                ReviewFacts(item: c)
                Heading(L("المقادير")).id("parts").modifier(Stop(i: 1, passed: $passed))
                Text(L("اضغط أي مكوّن تعدل وزنه أو تحذفه")).lq(13, .regular, .mute)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(recipe.ingredients) { p in Button { editing = p } label: { ReviewPart(p: p) }.buttonStyle(.press).accessibilityLabel(L("عدّل كمية \(p.food.title)")) }
                }
                .dynamicTypeSize(...DynamicTypeSize.large)
                Heading(L("الخطوات")).id("steps").modifier(Stop(i: 2, passed: $passed))
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { i, s in
                    ReviewStep(n: i + 1, text: s, uses: Cooking.used(s, recipe.ingredients)).id("step\(i)").modifier(Stop(i: i > 0 && i % 2 == 0 ? i / 2 + 2 : 0, passed: $passed))
                }
                Text(L("كتبها AI والقيم تقريبية. تنحفظ في جوالك فقط، وتقدر تعدلها أو تحذفها بعدين")).lq(13, .regular, .mute).id("end")
                    .onGeometryChange(for: Bool.self) { [bottom = UIScreen.main.bounds.height - 90] in $0.frame(in: .global).maxY < bottom } action: { if $0, !read { animate { read = true } } }
            } foot: { foot(stop, proxy) }
        }
        .sensoryFeedback(.success, trigger: read)
        .popup(item: $editing) { p in
            FoodDetailView(portion: p, change: true, onPick: { new in put(recipe.ingredients.map { $0.id == p.id ? Portion(id: p.id, food: new.food, servingIndex: new.servingIndex, quantity: new.quantity) : $0 }) },
                           onDrop: recipe.ingredients.count > 2 ? { put(recipe.ingredients.filter { $0.id != p.id }) } : nil).feedback()
        }
    }
    private func put(_ l: [Portion]) {
        animate { recipe.ingredients = l }
        let r = recipe
        model.chat.update(turn) { t in if let i = t.made.firstIndex(where: { $0.id == r.id }) { t.made[i] = r } }
    }
    private func foot(_ stop: Bool, _ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 8) {
            if stop { Text(L("ما نقدر نضيفها كذا، اطلب تعديلها")).lq(13, .regular, .mute) }
            HStack(spacing: 10) {
                Button(L("اطلب تعديل")) { model.chat.draft = L("خلها "); dismiss() }.buttonStyle(.soft).frame(maxWidth: 138)
                if read, !stop {
                    Button { if model.change(L("انضافت لوصفاتك"), { [recipe] in try $0.store.save(recipe) }) { dismiss() } } label: { HStack(spacing: 8) { Icon("plus", 19); Text(L("أضفها لوصفاتي")) } }.buttonStyle(.primary).transition(.scale(scale: 0.9).combined(with: .opacity))
                } else {
                    Button { let next = stops[min(passed, stops.count - 1)]; animate { proxy.scrollTo(next, anchor: next == "end" ? .bottom : UnitPoint(x: 0.5, y: 0.14)) } } label: {
                        HStack(spacing: 10) { Ring(value: read ? 1 : Double(passed), goal: read ? 1 : Double(stops.count), color: .onBrand, width: 3, warns: false).frame(width: 24, height: 24); Text(L("كمّل المراجعة")) }
                    }
                    .buttonStyle(.primary).disabled(read)
                }
            }
        }
    }
}
/// Counts a heading or a step as passed once it has come up to the middle of the screen.
private struct Stop: ViewModifier {
    var i: Int
    @Binding var passed: Int
    func body(content: Content) -> some View {
        content.onGeometryChange(for: Bool.self) { [half = UIScreen.main.bounds.height * 0.45] in $0.frame(in: .global).minY < half } action: { if $0, i > passed { passed = i } }
    }
}
private struct ReviewChecks: View {
    var checks: [Ask.Check]
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(checks) { c in
                let color: Color = c.state == .ok ? .brand : c.state == .warn ? .carbs : .over
                HStack(alignment: .top, spacing: 10) {
                    Round(c.state == .ok ? "check" : c.state == .warn ? "warning" : "x", 24, fill: color, tint: c.state == .ok ? .onBrand : .white)
                    Text(c.text).lq(14).lineSpacing(3)
                }
            }
        }
        .card(16)
    }
}
private struct ReviewFacts: View {
    @Environment(AppModel.self) private var model
    var item: CatalogRecipe
    var body: some View {
        HStack(spacing: 0) {
            fact("clock", "\(item.minutes)", L("دقيقة")); fact("list-numbers", "\(item.recipe.steps.count)", L("خطوات"))
            fact("users", Fmt.num(item.recipe.servings), L("أشخاص")); fact("flame", model.energy(item.per.calories), model.energyUnit)
        }
        .card(14).dynamicTypeSize(...DynamicTypeSize.xLarge)
        VStack(alignment: .leading, spacing: 10) { Text(L("للشخص الواحد")).lq(16, .semi); MacroLine(n: item.per) }.card()
    }
    private func fact(_ icon: String, _ a: String, _ b: String) -> some View {
        VStack(spacing: 1) { Icon(icon, 20).foregroundStyle(Color.brand).padding(.bottom, 4); Text(a).lq(17, .bold); Text(b).lq(12, .regular, .mute) }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}
private struct ReviewPart: View {
    var p: Portion
    var body: some View {
        let g = p.grams
        VStack(spacing: 1) {
            Plate(p.food, 58).padding(.bottom, 6)
            Text(p.food.title).lq(13, .semi, .ink).lineLimit(2)
            Text(g >= 1000 ? "\(Fmt.num(g / 1000, 2)) \(L("كغ"))" : "\(Fmt.num(g < 10 ? (g * 2).rounded() / 2 : g.rounded())) \(L("غ"))").lq(15, .bold, .brand)
            Text(p.food.source == .ai ? L("تقدير") : L("من لقمة")).lq(11, .regular, .mute)
        }
        .multilineTextAlignment(.center).minimumScaleFactor(0.8).padding(.horizontal, 6).padding(.vertical, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .topTrailing) { Round("note-pencil", 26).padding(7) }
    }
}
private struct ReviewStep: View {
    var n: Int, text: String, uses: [Portion]
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").lq(18, .bold, .onBrand).frame(width: 44, height: 44).background(Color.brand, in: Circle())
            VStack(alignment: .leading, spacing: 12) {
                Text(text).lq(16).lineSpacing(7).frame(maxWidth: .infinity, alignment: .leading)
                let min = Cooking.minutes(text)
                if !uses.isEmpty || min != nil {
                    HStack(spacing: 4) {
                        ForEach(uses.prefix(5)) { Plate($0.food, 38) }
                        Spacer(minLength: 0)
                        if let min { HStack(spacing: 6) { Icon("timer", 16); Text(L("\(min) دقيقة")).font(.lq(14, .semi)) }.foregroundStyle(Color.onSaffron).padding(.horizontal, 14).frame(minHeight: 38).background(Color.saffron, in: Capsule()) }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(Color.card, in: UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 26, bottomTrailingRadius: 26, topTrailingRadius: 26, style: .continuous))
        }
    }
}

/// Foods the user told the coach they ate.
struct LogReview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var turn: ChatTurn
    @State private var items: [Portion]
    init(turn: ChatTurn) { self.turn = turn; if case .log(let l) = turn.act { _items = State(initialValue: l) } else { _items = State(initialValue: []) } }
    var body: some View {
        NavigationStack {
            ReviewList(items: $items, logged: { i in model.chat.update(turn.id) { $0.done = L("انضاف إلى \(model.mealName(i))") } }) { dismiss() }
                .titled(L("راجع قبل التسجيل"), draft: true).navigationBarTitleDisplayMode(.inline).toolbar { CloseButton() }
        }
        .font(.lq(16)).foregroundStyle(Color.ink).presentationCornerRadius(38).presentationBackground(Color.page).feedback()
    }
}
