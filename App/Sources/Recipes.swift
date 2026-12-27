import SwiftUI
import AudioToolbox
import UserNotifications
import LuqmaCore

/// The soft two-colour ground behind a dish. A dish always keeps the same one.
struct Tint {
    var top: Color, deep: Color
    private static let all: [Tint] = [
        Tint(top: Color(light: 0xF3D9D2, dark: 0x4A2F29), deep: Color(light: 0xE9B9AC, dark: 0x6B4137)), Tint(top: Color(light: 0xFCE3A9, dark: 0x4A3B18), deep: Color(light: 0xF3C462, dark: 0x6E5720)),
        Tint(top: Color(light: 0xF7CF97, dark: 0x4A3218), deep: Color(light: 0xEDA85A, dark: 0x70491F)), Tint(top: Color(light: 0xCFE8DB, dark: 0x1D4032), deep: Color(light: 0x93CDB2, dark: 0x2C6049)),
        Tint(top: Color(light: 0xCFE5F1, dark: 0x1B3947), deep: Color(light: 0x93C3DC, dark: 0x29566B)), Tint(top: Color(light: 0xE0DAF0, dark: 0x322B4A), deep: Color(light: 0xB9ADDD, dark: 0x4B4070)),
    ]
    static func of(_ id: String) -> Tint { at(id.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 9973 }) }
    static func at(_ i: Int) -> Tint { all[i % all.count] }
}

@MainActor private func facts(_ c: CatalogRecipe, _ model: AppModel) -> String {
    ["\(model.energy(c.recipe.perServing.calories)) \(model.energyUnit)", L("بروتين \(Fmt.int(c.recipe.perServing.protein)) غ"), c.minutes > 0 ? L("\(c.minutes) دقيقة") : nil].compactMap { $0 }.joined(separator: L("، "))
}
extension Pending {
    /// One or more servings of a recipe.
    @MainActor init(_ c: CatalogRecipe, _ n: Double = 1, model: AppModel, today: Bool = true, done: @escaping () -> Void = {}) {
        self.init(name: tr(c.recipe.name), kcal: c.recipe.perServing.calories * n) { i in
            if today { model.day = Day.key() }
            model.log([Portion(food: c.recipe.asFood, quantity: n)], meal: i); done()
        }
    }
}

// MARK: Browsing

struct RecipesTab: View {
    @Environment(AppModel.self) private var model
    @State private var tag: RecipeTag?
    @State private var text = ""
    @State private var eat: CatalogRecipe?
    @Namespace private var ns

    var body: some View {
        let browsing = text.isEmpty && tag == nil, fav = model.favouriteRecipes, list = model.recipes(model.myRecipes + model.catalog + model.sharedRecipes, tag, text)
        VStack(alignment: .leading, spacing: 16) {
            SearchBox(prompt: L("ابحث باسم الوصفة أو مكوّن"), text: $text)
            if browsing {
                FavBar()
                KitchenWall()
                if let hero = Planner.suggestions(model.suited, remaining: model.left, limit: 1).first ?? model.catalog.first { heroCard(hero, fav.contains("recipe:" + hero.id)) }
            }
            Chips(items: [(RecipeTag?.none, L("كل الأنواع"))] + RecipeTag.allCases.map { (RecipeTag?.some($0), tr($0.rawValue)) }, pick: $tag)
            if browsing {
                shelf(L("جاهزة بسرعة"), .quick); shelf(L("بروتين عالي"), .highProtein); shelf(L("فطورك"), .breakfast); shelf(L("شوربات تدفّي"), .soup); shelf(L("حلى بحساب"), .sweet)
            }
            Heading(browsing ? L("كل الوصفات") : L("\(list.count) وصفة"))
            if list.isEmpty { Empty(icon: "fork-knife", title: L("ما لقينا وصفة"), text: L("جرّب اسمًا ثانيًا أو نوعًا ثانيًا")).card(0) } else { RecipeGrid(list: list, fav: fav, reset: (tag?.rawValue ?? "") + text) }
            if !text.isEmpty { AskCard(text: text) }
        }
        .popup(item: $eat) { EatSheet(item: $0).feedback() }
    }
    private func open(_ c: CatalogRecipe, _ from: String, @ViewBuilder _ label: () -> some View) -> some View {
        NavigationLink { RecipeDetail(item: c).zoomTarget(from + c.id, ns).covers() } label: { label().zoomSource(from + c.id, ns) }.buttonStyle(.press)
    }

    private func heroCard(_ c: CatalogRecipe, _ fav: Bool) -> some View {
        open(c, "hero") {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [Color.lagoon, Color.night], startPoint: .top, endPoint: .bottom)
                Plate(c.recipe.asFood, 250).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 34, y: -34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("تناسب الباقي من يومك")).font(.lq(13, .medium)).opacity(0.8)
                    Text(tr(c.recipe.name)).font(.lq(25, .bold)).multilineTextAlignment(.leading).padding(.vertical, 4)
                    Text(facts(c, model)).font(.lq(14)).opacity(0.85)
                    HStack(spacing: 10) {
                        Button { eat = c } label: { Text(L("أضفها ليومك")).lq(15, .semi, Color.night).padding(.horizontal, 22).frame(minHeight: 48).background(.white, in: Capsule()) }.buttonStyle(.press)
                        Button { model.favourite(c.recipe.asFood, fav) } label: { Icon(fav ? "heart-fill" : "heart", 21).frame(width: 48, height: 48).background(.white.opacity(0.16), in: Circle()) }.buttonStyle(.press).accessibilityLabel(fav ? L("إزالة من المفضلة") : L("إضافة للمفضلة"))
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
        let list = model.catalog.filter { $0.tags.contains(t) }.prefix(10)
        return VStack(alignment: .leading, spacing: 12) {
            Heading(title, link: (L("الكل"), { animate { tag = t } }))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {   // a lazy row opens at its far end in Arabic
                    ForEach(list) { c in
                        open(c, "shelf\(t.rawValue)") {
                            VStack(alignment: .leading, spacing: 2) {
                                Plate(c.recipe.asFood, 116).frame(maxWidth: .infinity)
                                Spacer(minLength: 0)
                                Text(tr(c.recipe.name)).lq(15, .semi, .ink).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.8)
                                Text("\(model.energy(c.recipe.perServing.calories)) \(model.energyUnit)").lq(13, .medium, .ink.opacity(0.7))
                            }
                            .padding(14).frame(width: 166, height: 212, alignment: .leading).background(Tint.of(c.id).top, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                        }
                    }
                }
            }
            .frame(height: 212).scrollClipDisabled().dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }
}

/// A round field to search a page with.
struct SearchBox: View {
    var prompt: String
    @Binding var text: String
    var body: some View {
        HStack(spacing: 12) {
            Icon("magnifying-glass", 20).foregroundStyle(Color.mute)
            TextField(prompt, text: $text).autocorrectionDisabled()
            if !text.isEmpty { Button { text = "" } label: { Icon("x", 17).foregroundStyle(Color.mute).frame(width: 36, height: 44) }.accessibilityLabel(L("مسح")) }
        }
        .padding(.horizontal, 18).frame(minHeight: 54).background(Color.card, in: Capsule())
    }
}

/// Cards of recipes, a page of them at a time.
struct RecipeGrid: View {
    @Environment(AppModel.self) private var model
    var list: [CatalogRecipe], fav: Set<String>, reset: String
    @State private var shown = Self.page
    @Namespace private var ns
    private static let page = 20
    var body: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(list.prefix(shown).enumerated()), id: \.element.id) { i, c in
                    NavigationLink { RecipeDetail(item: c).zoomTarget("card" + c.id, ns).covers() } label: { card(c, fav.contains("recipe:" + c.id)).zoomSource("card" + c.id, ns) }.buttonStyle(.press).rise(min(i % Self.page, 6))
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            if list.count > shown { Button(L("عرض المزيد (\(list.count - shown))")) { animate { shown += Self.page } }.buttonStyle(.soft) }
        }
        .onChange(of: reset) { shown = Self.page }
    }
    private func card(_ c: CatalogRecipe, _ fav: Bool) -> some View {
        let t = Tint.of(c.id)
        return VStack(alignment: .leading, spacing: 0) {
            Plate(c.recipe.asFood, 118).shadow(color: .black.opacity(0.2), radius: 9, y: 9).offset(y: 14).frame(maxWidth: .infinity).frame(height: 122)
                .background { RadialGradient(colors: [t.deep, t.top], center: UnitPoint(x: 0.5, y: 1.1), startRadius: 0, endRadius: 130).clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, bottomLeadingRadius: 54, bottomTrailingRadius: 54, topTrailingRadius: 30, style: .continuous)) }
                .overlay(alignment: .topLeading) { if c.fromChat { Icon(c.fromPeople ? "users" : "sparkle", 15).foregroundStyle(Color.brand).frame(width: 30, height: 30).background(Color.card, in: Circle()).padding(10) } }
                .overlay(alignment: .topTrailing) { if fav { Icon("heart-fill", 16).foregroundStyle(Color.protein).frame(width: 30, height: 30).background(Color.card, in: Circle()).padding(10) } }
            VStack(alignment: .leading, spacing: 4) {
                Text(tr(c.recipe.name)).lq(15, .semi, .ink).lineLimit(2)
                Text(tr(c.about)).lq(12, .regular, .mute).lineLimit(2)
                Spacer(minLength: 6)
                HStack(spacing: 12) {
                    HStack(spacing: 4) { Icon("flame", 13); Text(model.energy(c.recipe.perServing.calories)) }
                    HStack(spacing: 4) { Icon("clock", 13); Text(L("\(c.minutes) د")) }
                }
                .lq(12, .semi, .brand).lineLimit(1)
            }
            .multilineTextAlignment(.leading).padding(.horizontal, 14).padding(.top, 28).padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color.card, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}

/// What to do when a recipe is not here: the coach writes it.
struct AskCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var text = ""
    var body: some View {
        Button { dismiss(); animate { if text.isEmpty { model.askCoach(L("اكتب لي وصفة "), type: true) } else { model.askCoach(L("اكتب لي وصفة \(text)")) } } } label: {
            HStack(spacing: 14) {
                Round("sparkle", 46, fill: .white.opacity(0.18), tint: .white)
                VStack(alignment: .leading, spacing: 0) { Text(text.isEmpty ? L("ما لقيت وصفتك؟") : L("خل المدرب يكتب لك \(text)")).font(.lq(16, .semi)); Text(L("بالمقادير والأوقات، وتراجعها قبل ما تنضاف")).font(.lq(13)).opacity(0.88) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Icon(Icon.forward, 18)
            }
            .foregroundStyle(.white).padding(16)
            .background(LinearGradient(colors: [Color.leaf, Color.forest], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 30, style: .continuous)).shadow(color: Color.forest.opacity(0.22), radius: 12, y: 9)
        }
        .buttonStyle(Press(scale: 0.98))
    }
}

// MARK: Kitchens on the recipes page

/// Which recipes a page holds: those of a kitchen, those the coach wrote, or those the user wrote or brought in.
enum Shelf: Hashable {
    case kitchen(String), chat, own, people
    @MainActor var title: String { switch self { case .kitchen(let k): tr(k); case .chat: L("من المدرب"); case .own: L("وصفاتي"); case .people: L("من الناس") } }
    @MainActor func all(_ model: AppModel) -> [CatalogRecipe] {
        switch self {
        case .kitchen(let k): (model.myRecipes + model.catalog + model.sharedRecipes).filter { $0.kitchens.contains(k) }
        case .chat: model.myRecipes.filter(\.fromChat)
        case .own: model.myRecipes.filter { !$0.fromChat }
        case .people: model.sharedRecipes
        }
    }
}

struct KitchenTile: View {
    var name: String, food: Food?, count: Int, i: Int
    var body: some View {
        let t = Tint.at(i)
        VStack(alignment: .leading, spacing: 0) {
            Text(tr(name)).lq(17, .bold, .ink).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading).shadow(color: t.top, radius: 5)
            Text(L("\(count) وصفة")).lq(13, .regular, .ink.opacity(0.8))
        }
        .frame(maxWidth: 118, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 124, maxHeight: 124, alignment: .topLeading)
        .background(alignment: .bottomTrailing) { Plate(food, 104).shadow(color: .black.opacity(0.24), radius: 7, y: 6).offset(x: 24, y: 26) }
        .background(LinearGradient(colors: [t.top, t.deep.opacity(0.75)], startPoint: .top, endPoint: .bottom)).background(Color.card)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}
private struct Tiles: View {
    @Environment(AppModel.self) private var model
    var names: [String]
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            ForEach(Array(names.enumerated()), id: \.element) { i, k in
                NavigationLink { KitchenRecipes(shelf: .kitchen(k)).covers() } label: { KitchenTile(name: k, food: model.face(k), count: model.kitchenCounts[k] ?? 0, i: i) }.buttonStyle(.press).accessibilityLabel(tr(k)).rise(min(i, 8))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}
/// Takes a favourite off the list, and offers to bring it back.
struct HeartOff: View {
    @Environment(AppModel.self) private var model
    var f: Favorite
    var body: some View { Button { animate { model.remove([f], L("انشال من المفضلة")) } } label: { Icon("heart-fill", 20).foregroundStyle(Color.berry).frame(width: 44, height: 48).contentShape(Rectangle()) }.buttonStyle(.press).padding(.leading, -10).accessibilityLabel(L("شيل \(f.food.title) من المفضلة")) }
}
/// Leads to the favourites from the top of the recipes, so they are never looked for.
struct FavBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let l = model.read([Favorite]()) { try $0.store.all(Favorite.self) }
        NavigationLink { FavouritesView().covers() } label: {
            HStack(spacing: 12) {
                Round("heart-fill", 46, fill: .berry.opacity(0.14), tint: .berry)
                VStack(alignment: .leading, spacing: 1) { Text(L("المفضلة")).lq(16, .semi, .ink); Text(l.isEmpty ? L("كل أكل أو وصفة تحط عليها قلب تلقاها هنا") : L("عددها \(l.count)، وتسجلها بضغطة")).lq(13, .regular, .mute) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if !l.isEmpty { HStack(spacing: -14) { ForEach(l.suffix(3).reversed()) { Plate($0.food, 38).padding(2).background(Color.card, in: Circle()) } } }
                Icon(Icon.forward, 16).foregroundStyle(Color.mute)
            }
            .padding(.horizontal, 14).padding(.vertical, 12).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press).accessibilityIdentifier("favourites")
    }
}
/// Everything with a heart on it, in one place.
struct FavouritesView: View {
    @Environment(AppModel.self) private var model
    @State private var kind = 0
    @State private var detail: Portion?
    @State private var eat: CatalogRecipe?
    @State private var ask: Pending?
    var body: some View {
        let all = Array(model.read([Favorite]()) { try $0.store.all(Favorite.self) }.reversed())
        let recipes = all.filter { $0.food.id.hasPrefix("recipe:") }, foods = all.filter { !$0.food.id.hasPrefix("recipe:") }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                hero(all).rise()
                if all.isEmpty { how } else {
                    if !recipes.isEmpty, !foods.isEmpty { Chips(items: [(0, L("الكل")), (1, L("وصفات")), (2, L("أكل ومنتجات"))], pick: $kind) }
                    if !recipes.isEmpty, kind != 2 || foods.isEmpty { dishes(recipes) }
                    if !foods.isEmpty, kind != 1 || recipes.isEmpty {
                        Heading(L("أكل ومنتجات"))
                        Rows(foods) { f in HStack(spacing: 2) { HeartOff(f: f); food(Portion(food: f.food)) } }
                    }
                }
            }
            .padding(18)
        }
        .background(Color.page).navigationTitle(L("المفضلة")).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .topBarTrailing) { LookButtons(bare: true) } }
        .popup(item: $detail) { FoodDetailView(portion: $0).feedback() }
        .popup(item: $eat) { EatSheet(item: $0).feedback() }
        .asksMeal($ask)
    }
    private func food(_ p: Portion) -> some View {
        Button { detail = p } label: { FoodRow(p) { mark in ask = Pending(name: p.food.title, kcal: p.nutrients.calories) { model.log([p], meal: $0); mark() } } }.buttonStyle(Press(scale: 0.98))
    }
    @ViewBuilder private func dishes(_ l: [Favorite]) -> some View {
        let ids = Set(l.map(\.food.id)), known = Dictionary((model.myRecipes + model.catalog + model.sharedRecipes).filter { ids.contains("recipe:" + $0.id) }.map { ("recipe:" + $0.id, $0) }, uniquingKeysWith: { a, _ in a })
        Heading(L("وصفات"))
        Rows(l) { f in
            HStack(spacing: 2) {
                HeartOff(f: f)
                if let c = known[f.food.id] {
                    NavigationLink { RecipeDetail(item: c).covers() } label: { FoodRow(name: f.food.title, detail: c.minutes > 0 ? L("\(c.minutes) دقيقة") : L("وصفة"), nutrients: c.recipe.perServing, plate: .some(Dishes.kind(f.food))) { _ in eat = c } }.buttonStyle(Press(scale: 0.98))
                } else { food(Portion(food: f.food)) }
            }
        }
    }
    private func hero(_ all: [Favorite]) -> some View {
        VStack(alignment: .leading, spacing: 4) { Text(L("المفضلة")).font(.lq(26, .bold)).accessibilityAddTraits(.isHeader); Text(all.isEmpty ? L("كل أكل أو وصفة تحط عليها قلب تلقاها هنا") : L("عددها \(all.count)، وتسجلها بضغطة")).font(.lq(14)).opacity(0.9) }
            .foregroundStyle(.white).frame(maxWidth: 190, alignment: .leading).padding(22).frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
            .background(alignment: .bottomTrailing) {
                if let f = all.first?.food { Plate(f, 150).shadow(color: .black.opacity(0.26), radius: 10, y: 9).offset(x: 18, y: 22) } else { Round("heart-fill", 84, fill: .white.opacity(0.2), tint: .white).padding(24) }
            }
            .background(LinearGradient(colors: [Color(hex: 0xD93A58), Color(hex: 0x9A3450)], startPoint: .topLeading, endPoint: .bottomTrailing)).clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }
    private var how: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                step("magnifying-glass", L("افتح أي أكل أو وصفة"), 1); step("heart", L("اضغط القلب فوق في الصفحة"), 2); step("plus", L("ترجع هنا وتسجله بضغطة"), 3)
            }
            .card()
            NavigationLink { FoodSearchView().covers() } label: { HStack(spacing: 8) { Icon("magnifying-glass", 19); Text(L("ابحث عن أكل")) } }.buttonStyle(.primary)
            NavigationLink { AllKitchens().covers() } label: { HStack(spacing: 8) { Icon("globe-hemisphere", 19); Text(L("تصفّح الوصفات")) } }.buttonStyle(.soft)
        }
    }
    private func step(_ icon: String, _ t: String, _ i: Int) -> some View {
        HStack(spacing: 13) { Round(icon, 42, fill: .berry.opacity(0.13), tint: .berry); Text(t).lq(16, .semi, .ink); Spacer(minLength: 0) }.rise(i)
    }
}

/// The world's kitchens, by region, with the user's own shelves under them.
struct KitchenWall: View {
    @Environment(AppModel.self) private var model
    @AppStorage("wall") private var at = 0
    var body: some View {
        let groups = PlanRules.kitchenGroups, g = groups[min(max(at, 0), groups.count - 1)]
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("اختر مطبخك")).lq(18, .semi, .ink).accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink { AllKitchens().covers() } label: { Text(L("الكل")).lq(14, .semi, .brand).frame(minHeight: 32) }.buttonStyle(.press)
            }
            .padding(.top, 4)
            Chips(items: groups.enumerated().map { ($0.offset, tr($0.element.name)) }, pick: $at)
            Tiles(names: g.kitchens.filter { model.kitchenCounts[$0] != nil }).id(at).transition(.opacity)
            HStack(spacing: 10) { mine(.chat); mine(.own) }.fixedSize(horizontal: false, vertical: true).dynamicTypeSize(...DynamicTypeSize.large)
            if !model.sharedRecipes.isEmpty { mine(.people).dynamicTypeSize(...DynamicTypeSize.large) }
        }
    }
    private func mine(_ s: Shelf) -> some View {
        let n = s.all(model).count, ai = s == .chat
        return NavigationLink { KitchenRecipes(shelf: s).covers() } label: {
            HStack(spacing: 11) {
                Round(ai ? "sparkle" : s == .people ? "users" : "chef-hat", 46, fill: ai ? .white.opacity(0.18) : .brandSoft, tint: ai ? .white : .brand)
                VStack(alignment: .leading, spacing: 0) { Text(s.title).font(.lq(15, .semi)); Text(s == .people ? L("\(n) وصفة كتبها المدرب لغيرك، وتتجدد كل يوم") : n > 0 ? L("\(n) وصفة") : ai ? L("اطلب وصفة ما لقيتها") : L("أضف وصفتك")).font(.lq(12)).opacity(0.82) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(ai ? Color.white : .ink).padding(13).frame(maxWidth: .infinity, minHeight: 76, maxHeight: .infinity)
            .background { ShelfGround(ai: ai) }.clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press).accessibilityLabel(s.title)
    }
}
private struct ShelfGround: View {
    var ai: Bool, tint: Tint? = nil
    var body: some View {
        if ai { LinearGradient(colors: [Color.leaf, Color.forest], startPoint: .topLeading, endPoint: .bottomTrailing) }
        else if let tint { ZStack { Color.card; LinearGradient(colors: [tint.top, tint.deep.opacity(0.8)], startPoint: .top, endPoint: .bottom) } }
        else { Color.card }
    }
}
struct AllKitchens: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(PlanRules.kitchenGroups) { g in
                    Heading(tr(g.name))
                    ForEach(g.parts, id: \.name) { p in
                        let l = p.kitchens.filter { model.kitchenCounts[$0] != nil }
                        if !l.isEmpty { if p.name != g.name { Text(tr(p.name)).lq(14, .semi, .mute) }; Tiles(names: l) }
                    }
                }
            }
            .padding(18)
        }
        .background(Color.page).titled(L("مطابخ العالم")).navigationBarTitleDisplayMode(.inline)
    }
}
/// One kitchen's recipes, or a shelf of the user's own.
struct KitchenRecipes: View {
    @Environment(AppModel.self) private var model
    var shelf: Shelf
    @State private var tag: RecipeTag?
    @State private var text = ""
    var body: some View {
        let all = shelf.all(model), tags = RecipeTag.allCases.filter { t in all.contains { $0.tags.contains(t) } }, list = model.recipes(all, tag, text)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero(all).rise()
                if all.count > 8 { SearchBox(prompt: L("ابحث باسم الوصفة أو مكوّن"), text: $text) }
                if tags.count > 1 { Chips(items: [(RecipeTag?.none, L("كل الأنواع"))] + tags.map { (RecipeTag?.some($0), tr($0.rawValue)) }, pick: $tag) }
                if !list.isEmpty { RecipeGrid(list: list, fav: model.favouriteRecipes, reset: (tag?.rawValue ?? "") + text) }
                else if !all.isEmpty { Empty(icon: "fork-knife", title: L("ما لقينا وصفة"), text: L("جرّب اسمًا ثانيًا أو نوعًا ثانيًا")).card(0) }
                if shelf == .own { add } else { AskCard(text: text) }
            }
            .padding(18)
        }
        .scrollDismissesKeyboard(.immediately).background(Color.page)
        .navigationTitle(shelf.title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .topBarTrailing) { LookButtons(bare: true) } }
    }
    private var add: some View {
        HStack(spacing: 10) {
            NavigationLink { RecipeEditor(recipe: Recipe(name: "", servings: 1, ingredients: [])) } label: { HStack(spacing: 8) { Icon("plus", 19); Text(L("وصفة جديدة")) } }.buttonStyle(Primary(height: 52))
            NavigationLink { RecipeImportView() } label: { HStack(spacing: 8) { Icon("link", 19); Text(L("من رابط")) } }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 52))
        }
    }
    private func hero(_ all: [CatalogRecipe]) -> some View {
        var food = all.first?.recipe.asFood, about = L("اللي كتبتها أو استوردتها")
        switch shelf {
        case .kitchen(let k): food = model.face(k) ?? food; about = L("\(all.count) وصفة بمقاديرها وأوقاتها")
        case .chat: about = L("كتبها المدرب وراجعتها أنت، ومحفوظة في جوالك")
        case .own: break
        case .people: about = L("كتبها المدرب لناس غيرك وراجعوها، وأضافوها")
        }
        let ai = shelf == .chat
        return VStack(alignment: .leading, spacing: 4) { Text(shelf.title).font(.lq(26, .bold)).accessibilityAddTraits(.isHeader); Text(about).font(.lq(14)).opacity(0.85) }
            .foregroundStyle(ai ? Color.white : .ink).frame(maxWidth: 200, alignment: .leading).padding(22).frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
            .background(alignment: .bottomTrailing) {
                if let food { Plate(food, 150).shadow(color: .black.opacity(0.26), radius: 10, y: 9).offset(x: 18, y: 22) }
                else { Round(ai ? "sparkle" : shelf == .people ? "users" : "chef-hat", 84, fill: ai ? .white.opacity(0.18) : .brandSoft, tint: ai ? .white : .brand).padding(24) }
            }
            .background { ShelfGround(ai: ai, tint: Tint.of(shelf.title)) }.clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }
}

// MARK: Kitchens

/// A kitchen, shown by the dish that says it best.
struct Place: Identifiable { var name: String, count: Int, food: Food?; var id: String { name } }

/// Round pictures of the world's kitchens; the same strip leads to dishes and to recipes.
struct Kitchens: View {
    var items: [Place], pick: String?
    var all: (() -> Void)?
    var on: (String) -> Void
    init(items: [Place], pick: String? = nil, all: (() -> Void)? = nil, on: @escaping (String) -> Void) { self.items = items; self.pick = pick; self.all = all; self.on = on }
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {   // a lazy row opens at its far end in Arabic
                ForEach(items) { k in
                    let sel = k.name == pick
                    Button { on(k.name) } label: { cell(tr(k.name), "\(k.count)", sel) { Plate(k.food, 64) } }
                        .buttonStyle(.press).accessibilityLabel(tr(k.name)).accessibilityAddTraits(sel ? .isSelected : [])
                }
                if let all { Button(action: all) { cell(L("الكل"), " ", false) { Icon("globe-hemisphere", 32).foregroundStyle(Color.brand) } }.buttonStyle(.press).accessibilityLabel(L("مطابخ العالم")) }
            }
        }
        .frame(height: 138).scrollClipDisabled().dynamicTypeSize(...DynamicTypeSize.large).sensoryFeedback(.selection, trigger: pick)
    }
    private func cell(_ t: String, _ sub: String, _ on: Bool, @ViewBuilder _ art: () -> some View) -> some View {
        VStack(spacing: 1) {
            art().frame(width: 74, height: 74).background(on ? Color.brandSoft : .card, in: Circle()).overlay { Circle().strokeBorder(Color.brand, lineWidth: 3).opacity(on ? 1 : 0) }.padding(.bottom, 5)
            Text(t).lq(12, .semi, on ? .brand : .ink).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.85)
            Text(sub).lq(11, .regular, .mute)
        }
        .frame(width: 80)
    }
}

/// All dishes of one kitchen, or the list of kitchens.
struct KitchenView: View {
    struct Route: Hashable, Identifiable { var name: String?; var id: String { name ?? "" } }
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var start: String?
    var meal: Int?
    var onPick: ((Portion) -> Void)?
    var onLogged: () -> Void = {}
    @State private var at: String?
    @State private var dishes: [Food] = []
    @State private var text = ""
    @State private var detail: Portion?
    @State private var ask: Pending?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let place = model.places.first(where: { $0.name == at }) {
                    let q = TextNorm.fold(text), list = dishes.filter { q.isEmpty || TextNorm.fold($0.name).contains(q) || TextNorm.fold($0.title).contains(q) }
                    HStack(spacing: 12) { Icon("magnifying-glass", 20).foregroundStyle(Color.mute); TextField(L("ابحث في \(place.count) طبق"), text: $text).autocorrectionDisabled() }
                        .padding(.horizontal, 18).frame(minHeight: 54).background(Color.card, in: Capsule())
                    if list.isEmpty { Empty(icon: "fork-knife", title: L("ما لقينا الطبق"), text: L("جرّب اسمًا ثانيًا")).card(0) }
                    else {
                        Rows(list) { f in
                            let p = Portion(food: f)
                            Button { detail = p } label: { FoodRow(name: f.title, detail: p.amountText, nutrients: p.nutrients, plate: .some(Dishes.kind(f))) { quick(p, $0) } }.buttonStyle(Press(scale: 0.98))
                        }
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(Array(model.places.enumerated()), id: \.element.id) { i, k in
                            Button { show(k.name) } label: {
                                VStack(spacing: 2) {
                                    Plate(k.food, 72).padding(.bottom, 6)
                                    Text(tr(k.name)).lq(13, .semi, .ink).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                                    Text(L("\(k.count) طبق")).lq(12, .regular, .mute)
                                }
                                .padding(.horizontal, 6).padding(.vertical, 14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(Color.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                            }
                            .buttonStyle(.press).accessibilityLabel(tr(k.name)).rise(min(i, 10))
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.large)
                }
            }
            .padding(18)
        }
        .scrollDismissesKeyboard(.immediately).background(Color.page)
        .titled(at.map(tr) ?? L("مطابخ العالم")).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button { if at != nil, start == nil { animate { at = nil; text = "" } } else { dismiss() } } label: { Icon(Icon.back, 19) }.accessibilityLabel(L("رجوع")) } }
        .onAppear { if at == nil, let start { show(start) } }
        .popup(item: $detail) { p in FoodDetailView(portion: p, meal: meal, onPick: onPick.map { f in { dismiss(); f($0) } }, onLogged: onLogged).feedback() }
        .asksMeal($ask)
    }
    private func show(_ name: String) { dishes = model.foods.dishes(of: name); animate { at = name } }
    private func quick(_ p: Portion, _ mark: @escaping () -> Void) {
        if let onPick { dismiss(); onPick(p); return }
        let add = { (i: Int) in model.log([p], meal: i); onLogged(); mark() }
        if let meal { add(meal) } else { ask = Pending(name: p.food.title, kcal: p.nutrients.calories, add: add) }
    }
}

extension AppModel {
    func loadPlaces() -> [Place] { foods.kitchens().map { k in Place(name: k.name, count: k.count, food: FoodDatabase.faces[k.name].flatMap(foods.named) ?? foods.dishes(of: k.name).first) } }
    /// A kitchen's own dish, for its picture.
    func face(_ kitchen: String) -> Food? { places.first { $0.name == kitchen }?.food }
    var favouriteRecipes: Set<String> { Set(read([Favorite]()) { try $0.store.all(Favorite.self) }.map(\.id)) }
    /// Those of a kind that hold the text: favourites first, then recipes named so, then those that only use it.
    func recipes(_ all: [CatalogRecipe], _ tag: RecipeTag?, _ text: String) -> [CatalogRecipe] {
        let q = TextNorm.fold(text), fav = favouriteRecipes
        let hits = all.filter { c in (tag == nil || c.tags.contains(tag!)) && (q.isEmpty || (recipeWords[c.id] ?? Self.words(c)).contains(q)) }
        guard !fav.isEmpty || !q.isEmpty else { return hits }
        func rank(_ c: CatalogRecipe) -> Int { fav.contains("recipe:" + c.id) ? 0 : !q.isEmpty && !TextNorm.fold(tr(c.recipe.name)).contains(q) ? 2 : 1 }
        return hits.enumerated().map { ($0.offset, rank($0.element), $0.element) }.sorted { ($0.1, $0.0) < ($1.1, $1.0) }.map(\.2)
    }
    /// Everything a recipe can be found by, in both languages.
    func loadRecipeWords() -> [String: String] { Dictionary(catalog.map { ($0.id, Self.words($0)) }, uniquingKeysWith: { a, _ in a }) }
    private static func words(_ c: CatalogRecipe) -> String {
        let w = [c.recipe.name] + c.kitchens + c.recipe.ingredients.map(\.food.name)
        return (w + w.compactMap { Lang.table[$0] }).map(TextNorm.fold).joined(separator: "\n")
    }
    func favourite(_ f: Food, _ on: Bool) { let x = Favorite(food: f); change(on ? nil : L("في المفضلة، وتلقاها في صفحة الوصفات")) { try on ? $0.store.delete(x) : $0.store.save(x) } }
}

// MARK: The pages of one recipe

/// A picture on top, a page over it, and a button at the bottom. The buttons over the picture get a plain ground once text scrolls under them.
struct DishPage<Top: View, Content: View, Foot: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var food: Food, height: CGFloat
    /// Not saved yet, so it cannot be a favourite.
    var draft = false
    /// The user's own recipe can be changed or deleted from its page.
    var own: Recipe?
    /// Someone else's recipe, which can be kept or reported.
    var people: Recipe?
    @ViewBuilder var top: Top
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @State private var solid = false
    @State private var editing: Recipe?
    @State private var asking = false
    @State private var telling = false
    var body: some View {
        let fav = model.read(false) { try $0.store.get(Favorite.self, food.id) != nil }
        ScrollView {
            VStack(spacing: 0) {
                top.frame(maxWidth: .infinity).frame(height: height).clipped().padding(.top, -60)
                VStack(alignment: .leading, spacing: 16) { content }
                    .padding(20).padding(.bottom, 96).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.page, in: UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36, style: .continuous)).padding(.top, -34)
            }
            .onGeometryChange(for: Bool.self) { [height] in $0.frame(in: .scrollView).minY < 150 - height } action: { v in animate(.easeOut(duration: 0.2)) { solid = v } }
        }
        .ignoresSafeArea(edges: .top).background(Color.page).scrollIndicators(.hidden)
        .overlay(alignment: .top) {
            HStack {
                Button { dismiss() } label: { Icon(Icon.back, 20).frame(width: 44, height: 44).glass(Circle()) }.buttonStyle(.press).accessibilityLabel(L("رجوع"))
                Spacer()
                LookButtons()
                if let own { options(own) }
                if let people { others(people) }
                if !draft {
                    Button { model.favourite(food, fav) } label: { Icon(fav ? "heart-fill" : "heart", 21).foregroundStyle(fav ? Color.berry : .ink).frame(width: 44, height: 44).glass(Circle()) }
                        .buttonStyle(.press).sensoryFeedback(.impact(weight: .light), trigger: fav).accessibilityLabel(fav ? L("إزالة من المفضلة") : L("إضافة للمفضلة"))
                }
            }
            .padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 14)
            .background { LinearGradient(stops: [.init(color: .page, location: 0.7), .init(color: .page.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom).ignoresSafeArea().opacity(solid ? 1 : 0) }
        }
        .overlay(alignment: .bottom) {
            foot.padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 8)
                .background { LinearGradient(colors: [.page.opacity(0), .page], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45)).ignoresSafeArea() }
        }
        .toolbar(.hidden, for: .navigationBar)
        .popup(item: $editing) { r in NavigationStack { RecipeEditor(recipe: r).toolbar { CloseButton() } }.presentationCornerRadius(38).feedback() }
        .confirmationDialog(L("تحذف \(own?.name ?? "")؟"), isPresented: $asking, titleVisibility: .visible) {
            Button(L("حذف"), role: .destructive) { if let own, model.change(L("انحذفت الوصفة"), { try $0.store.delete(own) }) { dismiss() } }
        }
    }
    private func others(_ r: Recipe) -> some View {
        Menu {
            Button(L("أضفها لوصفاتي")) { if model.keep(r) { dismiss() } }
            Button(L("اطلب تعديل")) { if model.keep(r) { dismiss(); model.tweak(r) } }
            Button(L("بلّغ عنها"), role: .destructive) { telling = true }
        } label: { Icon("dots-three", 22).foregroundStyle(Color.ink).frame(width: 44, height: 44).glass(Circle()) }
        .accessibilityLabel(L("خيارات \(r.name)"))
        .confirmationDialog(L("فيها شي غلط؟"), isPresented: $telling, titleVisibility: .visible) {
            Button(L("بلّغ"), role: .destructive) { model.shared.report(r.id); model.show(L("شكرًا، أخفيناها عنك")); dismiss() }
        } message: { Text(L("نخفيها عنك الحين، وإذا بلّغ عنها أكثر من شخص تنحذف من عند الكل")) }
    }
    private func options(_ r: Recipe) -> some View {
        Menu { if r.by == Ask.chat { Button(L("اطلب تعديل")) { dismiss(); model.tweak(r) } } else { Button(L("تعديل")) { editing = r } }; Button(L("حذف"), role: .destructive) { asking = true } } label: { Icon("dots-three", 22).foregroundStyle(Color.ink).frame(width: 44, height: 44).glass(Circle()) }
            .accessibilityLabel(L("خيارات \(r.name)"))
    }
}

struct PeopleStepper: View {
    @Binding var n: Int
    var body: some View {
        HStack(spacing: 4) {
            Button { animate { n -= 1 } } label: { Round("minus", 40) }.disabled(n <= 1).opacity(n <= 1 ? 0.4 : 1).accessibilityLabel(L("أقل"))
            Text("\(n)").lq(20, .bold, .brand).contentTransition(.numericText(value: Double(n))).frame(minWidth: 32).accessibilityIdentifier("people")
            Button { animate { n += 1 } } label: { Round("plus", 40) }.disabled(n >= 30).accessibilityLabel(L("أكثر"))
        }
        .buttonStyle(Press(scale: 0.86)).sensoryFeedback(.selection, trigger: n).dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
/// The whole pot as a ring around the dish, one slice for each person it was cooked for.
private struct Pot: View {
    var food: Food, pot: Int, ate: Double, size: CGFloat = 124
    var body: some View {
        let one = 1 / Double(pot), gap = pot > 1 ? min(0.024, one / 3) : 0
        ZStack {
            ForEach(0..<pot, id: \.self) { i in
                let from = Double(i) * one + gap / 2, len = one - gap, f = min(1, max(0, ate - Double(i)))
                Circle().trim(from: from, to: from + len).stroke(Color.line, lineWidth: 9)
                Circle().trim(from: from, to: from + len * f).stroke(Color.brand, lineWidth: 9).opacity(f > 0 ? 1 : 0)
            }
            .rotationEffect(.degrees(-90))
            Plate(food, size - 24)
        }
        .padding(5).frame(width: size, height: size).animation(Motion.on ? Motion.spring : nil, value: ate).accessibilityHidden(true)
    }
}
/// How much was cooked and how much of it was eaten. Someone may cook for two and eat it all: that is one meal of two shares.
struct Eaten: View {
    @Environment(AppModel.self) private var model
    var item: CatalogRecipe
    @Binding var pot: Int
    @Binding var ate: Double
    var plain = false
    private var quick: [(Double, String)] {
        var out: [(Double, String)] = []
        for q in [(Double(pot), L("كلها")), (Double(pot) / 2, L("نصفها")), (1, L("نصيب شخص"))] where !out.contains(where: { $0.0 == q.0 }) { out.insert(q, at: 0) }
        return out
    }
    var body: some View {
        let all = Double(pot)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) { Text(L("كم طبخت؟")).lq(16, .semi); Text(pot == 1 ? L("تكفي شخص واحد") : pot == 2 ? L("تكفي شخصين") : L("تكفي \(pot) أشخاص")).lq(13, .regular, .mute) }
                Spacer(minLength: 0)
                // Whoever ate a whole pot of several shares still ate it all when its size is corrected.
                PeopleStepper(n: Binding(get: { pot }, set: { v in ate = ate == Double(pot) && pot > 1 ? Double(v) : min(ate, Double(v)); pot = v }))
            }
            HStack(spacing: 16) {
                Pot(food: item.recipe.asFood, pot: pot, ate: ate)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("كم أكلت منها؟")).lq(16, .semi)
                    Text(ate == all ? L("كلها") : ate == all / 2 ? L("نصفها") : L("\(Fmt.num(ate, 2)) من \(pot)")).lq(26, .bold, .brand).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.7)
                    Text(L("تنحسب وجبة وحدة: \(model.energy(item.recipe.perServing.calories * ate)) \(model.energyUnit)")).lq(13, .regular, .mute)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                ForEach(quick, id: \.0) { v, t in
                    let on = v == ate
                    Button { animate { ate = v } } label: { Text(t).lq(14, .semi, on ? .onBrand : .brand).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 42).background(on ? Color.brand : .brandSoft, in: Capsule()) }
                        .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Ruler(value: $ate, range: 0.25...all, step: 0.25, label: L("عدد الحصص"), major: 4, spacing: 15, height: 62).id(pot)
            MacroLine(n: item.recipe.perServing * ate)
        }
        .foregroundStyle(Color.ink).padding(plain ? 0 : 18).background(plain ? .clear : Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}
/// For places that log without opening the recipe: asks how much was eaten, then for the meal.
struct EatSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var item: CatalogRecipe
    @State private var pot = 1
    @State private var ate = 1.0
    @State private var ask: Pending?
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(tr(item.recipe.name)).lq(23, .bold).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Eaten(item: item, pot: $pot, ate: $ate, plain: true)
            }
            .padding(.horizontal, 20).padding(.top, 34).padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { Button(L("إضافة")) { ask = Pending(item, ate, model: model) { dismiss() } }.buttonStyle(.primary).padding(.horizontal, 20).padding(.vertical, 8) }
        .font(.lq(16)).foregroundStyle(Color.ink).presentationDetents([.height(610), .large]).presentationDragIndicator(.visible).presentationCornerRadius(38).presentationBackground(Color.page)
        .asksMeal($ask)
    }
}

/// The first page of a recipe: what it is, in brief, and what it gives you.
struct RecipeDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var item: CatalogRecipe
    @State private var pot = 1
    @State private var n = 1.0
    @State private var ask: Pending?
    var body: some View { page(item.mine ? model.recipe(item.id) ?? item : item) }
    private func page(_ item: CatalogRecipe) -> some View {
        let r = item.recipe, from = [item.kitchen.isEmpty ? nil : tr(item.kitchen), item.fromPeople ? L("من الناس") : item.fromChat ? L("من المدرب") : nil].compactMap { $0 }.joined(separator: L("، "))
        return DishPage(food: r.asFood, height: 380, own: item.mine ? r : nil, people: item.fromPeople ? r : nil) {
            ZStack {
                LinearGradient(colors: [Color.lagoon, Color.night], startPoint: .top, endPoint: .bottom)
                Plate(r.asFood, 262).padding(.top, 50).rise()
            }
        } content: {
            VStack(alignment: .leading, spacing: 4) {
                if !from.isEmpty { Text(from).lq(14, .semi, .brand) }
                Text(tr(r.name)).lq(26, .bold).accessibilityAddTraits(.isHeader)
                if !item.about.isEmpty { Text(tr(item.about)).lq(15, .regular, .mute).lineSpacing(5) }
            }
            if !item.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(item.tags) { badge($0 == .vegetarian ? "leaf" : "check", tr($0.rawValue)) } } }.scrollClipDisabled()
            }
            if !r.steps.isEmpty { NavigationLink { RecipeFull(item: item, people: pot).covers() } label: { full(r) }.buttonStyle(.press).accessibilityLabel(L("الوصفة بالتفصيل")) }
            if item.minutes > 0 {
                HStack(spacing: 0) {
                    fact("clock", "\(item.minutes)", L("دقيقة")); hair; fact("list-numbers", "\(r.steps.count)", L("خطوات")); hair
                    fact("shopping-cart", "\(r.ingredients.count)", L("مكونات")); hair; fact("flame", model.energy(r.perServing.calories), model.energyUnit)
                }
                .card(14).dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            Eaten(item: item, pot: $pot, ate: $n)
        } foot: {
            Button(L("إضافة")) { ask = Pending(item, n, model: model, today: false) { dismiss() } }.buttonStyle(.primary)
        }
        .asksMeal($ask)
    }
    /// The way to the whole recipe, with a few of its ingredients on it.
    private func full(_ r: Recipe) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: -22) { ForEach(r.ingredients.prefix(3)) { Plate($0.food, 44).shadow(color: .black.opacity(0.35), radius: 3, y: 3) } }
            VStack(alignment: .leading, spacing: 0) { Text(L("الوصفة بالتفصيل")).font(.lq(17, .semi)); Text(L("المقادير و\(r.steps.count) خطوات")).font(.lq(13)).opacity(0.85) }
            Spacer(minLength: 0)
            Icon(Icon.forward, 18)
        }
        .foregroundStyle(.white).padding(.horizontal, 18).padding(.vertical, 14)
        .background(LinearGradient(colors: [Color.leaf, Color.forest], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.forest.opacity(0.24), radius: 13, y: 12)
    }
    private var hair: some View { Color.line.frame(width: 1, height: 44) }
    private func fact(_ icon: String, _ a: String, _ b: String) -> some View {
        VStack(spacing: 1) { Icon(icon, 20).foregroundStyle(Color.brand).padding(.bottom, 4); Text(a).lq(17, .bold); Text(b).lq(12, .regular, .mute) }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
    private func badge(_ icon: String, _ t: String) -> some View { HStack(spacing: 5) { Icon(icon, 14); Text(t).font(.lq(13, .medium)) }.foregroundStyle(Color.brand).padding(.horizontal, 12).frame(minHeight: 32).background(Color.brandSoft, in: Capsule()) }
}

/// The whole recipe: ingredients for as many people as you cook for, then the steps, each with what goes into it.
struct RecipeFull: View {
    struct Start: Identifiable { let id = newID(); var step = 0, run = false }
    @Environment(AppModel.self) private var model
    var item: CatalogRecipe
    @State private var people: Int
    @State private var got = Set<Int>()
    @State private var cooked = Set<Int>()
    @State private var cook: Start?
    init(item: CatalogRecipe, people: Int = 1) { self.item = item; _people = State(initialValue: people) }
    var body: some View {
        let r = item.recipe, k = Double(people) / max(r.servings, 0.01), base = Int(r.servings.rounded())
        DishPage(food: r.asFood, height: 440) { Orbit(item: item) } content: {
            VStack(spacing: 2) {
                Text(tr(r.name)).lq(26, .bold).accessibilityAddTraits(.isHeader)
                Text([item.minutes > 0 ? L("\(item.minutes) دقيقة") : nil, L("\(r.steps.count) خطوات"), item.kitchen.isEmpty ? nil : tr(item.kitchen)].compactMap { $0 }.joined(separator: L("، "))).lq(14, .regular, .mute)
            }
            .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            HStack(spacing: 12) {
                Round("users")
                VStack(alignment: .leading, spacing: 0) { Text(L("تطبخ لكم شخص؟")).lq(16, .semi); Text(L("المقادير تتغير معك")).lq(13, .regular, .mute) }
                Spacer(minLength: 0)
                PeopleStepper(n: $people)
            }
            .card(16)
            Heading(L("المقادير"), link: got.isEmpty ? nil : (L("\(got.count) من \(r.ingredients.count) جاهزة"), { animate { got = [] } }))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Array(r.ingredients.enumerated()), id: \.offset) { i, p in ingredient(i, p, grams(p) * k) }
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
            Text(sentences(L("الملح والبهارات حسب ذوقك"), people < base ? L("الأوقات محسوبة لطبخة تكفي \(base)، والكمية الأقل ممكن تستوي أسرع") : "")).lq(13, .regular, .mute).padding(.horizontal, 4)
            if people != base, base > 1 { Button(L("الكمية الأصلية: \(base) أشخاص")) { animate { people = base } }.buttonStyle(Pill()) }
            Heading(L("الخطوات"))
            VStack(spacing: 0) { ForEach(Array(r.steps.enumerated()), id: \.offset) { i, s in step(i, s, k, last: i == r.steps.count - 1) } }
        } foot: {
            Button { cook = Start() } label: { HStack(spacing: 10) { Icon("cooking-pot", 22); Text(L("ابدأ الطبخ")) } }.buttonStyle(.primary)
        }
        .fullScreenCover(item: $cook) { c in CookMode(item: item, people: people, start: c.step, run: c.run).directed().feedback() }
    }
    private func flip(_ set: Binding<Set<Int>>, _ i: Int) { animate { if set.wrappedValue.remove(i) == nil { set.wrappedValue.insert(i) } } }
    private func grams(_ p: Portion) -> Double { p.quantity * (p.food.servings.indices.contains(p.servingIndex) ? p.food.servings[p.servingIndex].multiplier : 1) * 100 }
    private func weight(_ g: Double) -> String { g >= 1000 ? "\(Fmt.num(g / 1000, 2)) \(L("كغ"))" : "\(Fmt.num(g < 10 ? (g * 2).rounded() / 2 : g.rounded())) \(L("غ"))" }

    private func ingredient(_ i: Int, _ p: Portion, _ g: Double) -> some View {
        let on = got.contains(i), raw = Cooking.raw(p.food.name, g), home = Cooking.home(p, g)
        return Button { flip($got, i) } label: {
            VStack(spacing: 1) {
                Plate(p.food, 58).opacity(on ? 0.55 : 1).padding(.bottom, 6)
                Text(Cooking.name(p.food)).lq(13, .semi, .ink).lineLimit(2)
                Text(weight(g)).lq(15, .bold, .brand).contentTransition(.numericText())
                if let raw { Text(L("مطبوخ، \(weight(raw)) قبل الطبخ")).lq(11, .regular, .mute) }
                else if let home { Text("≈ \(Fmt.num(home.count, 1)) \(tr(home.label))").lq(11, .regular, .mute) }
            }
            .multilineTextAlignment(.center).minimumScaleFactor(0.8).padding(.horizontal, 6).padding(.vertical, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(on ? Color.brandSoft : .card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(alignment: .topTrailing) { Round("check", 24, fill: .brand, tint: .onBrand).scaleEffect(on ? 1 : 0.01).opacity(on ? 1 : 0).padding(8) }
        }
        .buttonStyle(.press).accessibilityAddTraits(on ? .isSelected : []).sensoryFeedback(.impact(weight: .light), trigger: on).rise(min(i, 8))
    }
    private func step(_ i: Int, _ s: String, _ k: Double, last: Bool) -> some View {
        let on = cooked.contains(i), min = Cooking.minutes(s), use = Cooking.used(s, item.recipe.ingredients)
        return HStack(alignment: .top, spacing: 12) {
            Button { flip($cooked, i) } label: {
                ZStack { Text("\(i + 1)").lq(18, .bold, .onBrand).opacity(on ? 0 : 1); Icon("check", 18).foregroundStyle(Color.brand).opacity(on ? 1 : 0) }.frame(width: 44, height: 44).background(on ? Color.brandSoft : .brand, in: Circle())
            }
            .buttonStyle(Press(scale: 0.86)).sensoryFeedback(.impact(weight: .light), trigger: on).accessibilityLabel(L("الخطوة \(i + 1)")).accessibilityAddTraits(on ? .isSelected : [])
            VStack(alignment: .leading, spacing: 12) {
                Text(Cooking.step(s, k)).lq(16).lineSpacing(7).frame(maxWidth: .infinity, alignment: .leading)
                if !use.isEmpty || min != nil {
                    HStack(spacing: 4) {
                        ForEach(use.prefix(5)) { Plate($0.food, 38) }
                        Spacer(minLength: 0)
                        if let min { Button { cook = Start(step: i, run: true) } label: { HStack(spacing: 6) { Icon("timer", 16); Text(L("\(min) دقيقة")).font(.lq(14, .semi)) }.foregroundStyle(Color.onSaffron).padding(.horizontal, 14).frame(minHeight: 38).background(Color.saffron, in: Capsule()) }.buttonStyle(.press) }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(Color.card, in: UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 26, bottomTrailingRadius: 26, topTrailingRadius: 26, style: .continuous))
            .opacity(on ? 0.55 : 1).padding(.bottom, last ? 0 : 14)
        }
        .background(alignment: .topLeading) { if !last { (on ? Color.brand : .line).frame(width: 2).padding(.leading, 21).padding(.top, 44) } }
    }
}

/// The dish with its ingredients slowly circling it.
struct Orbit: View {
    var item: CatalogRecipe
    @State private var turn = 0.0
    var body: some View {
        let list = Array(item.recipe.ingredients.prefix(7)), t = Tint.of(item.id)
        ZStack {
            RadialGradient(colors: [t.top, t.deep], center: UnitPoint(x: 0.5, y: 0.54), startRadius: 0, endRadius: 300)
            ZStack {
                ForEach(list.indices, id: \.self) { i in
                    let a = 360 / Double(list.count) * Double(i) + turn
                    Plate(list[i].food, 64).shadow(color: .black.opacity(0.2), radius: 4, y: 5).rotationEffect(.degrees(-a)).offset(y: -130).rotationEffect(.degrees(a))
                }
                Plate(item.recipe.asFood, 184).shadow(color: .black.opacity(0.28), radius: 12, y: 16)
            }
            .padding(.top, 34).rise()
        }
        .accessibilityHidden(true)
        .onAppear { if Motion.on, turn == 0 { withAnimation(.linear(duration: 80).repeatForever(autoreverses: false)) { turn = 360 } } }
    }
}

// MARK: Cooking

/// One step at a time in large type, with its timer. Timers keep running while you look at other steps.
struct CookMode: View {
    /// Running when it has an end, paused when it only has seconds left.
    struct Clock { var end: Date?; var left = 0.0 }
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var item: CatalogRecipe
    @State private var i: Int
    @State private var clocks: [Int: Clock] = [:]
    @State private var now = Date()
    @State private var ahead = true
    @State private var ask: Pending?
    @State private var pot: Int
    @State private var ate = 1.0
    private let run: Bool, k: Double
    init(item: CatalogRecipe, people: Int = 1, start: Int = 0, run: Bool = false) {
        self.item = item; self.run = run; k = Double(people) / max(item.recipe.servings, 0.01)
        _i = State(initialValue: start); _pot = State(initialValue: people)
    }
    private var steps: [String] { item.recipe.steps }

    var body: some View {
        let end = i >= steps.count, others = clocks.keys.filter { $0 != i && running($0) }.sorted()
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Button { dismiss() } label: { Icon("x", 20).foregroundStyle(.white).frame(width: 44, height: 44).background(.white.opacity(0.14), in: Circle()) }.buttonStyle(.press).accessibilityLabel(L("إغلاق"))
                HStack(spacing: 5) { ForEach(steps.indices, id: \.self) { n in Capsule().fill(n < i ? Color(hex: 0x5FD3A8) : n == i ? Color.saffron : .white.opacity(0.2)).frame(height: 5) } }
                    .accessibilityElement().accessibilityLabel(L("الخطوة \(min(i + 1, steps.count)) من \(steps.count)"))
                LookButtons(draft: true).foregroundStyle(.white)
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            if !others.isEmpty {
                HStack(spacing: 8) {
                    ForEach(others, id: \.self) { n in
                        Button { go(to: n) } label: { HStack(spacing: 6) { Icon("timer", 15); Text(L("الخطوة \(n + 1)")).font(.lq(13)); Text(clock(left(n))).font(.lq(13, .bold)).monospacedDigit() }.foregroundStyle(Color(hex: 0xFFD98A)).padding(.horizontal, 12).frame(minHeight: 36).background(Color.saffron.opacity(0.2), in: Capsule()) }.buttonStyle(.press)
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            GeometryReader { g in
                ScrollView { Group { if end { bravo } else { page } }.padding(.horizontal, 26).padding(.vertical, 10).frame(maxWidth: .infinity, minHeight: g.size.height) }
                    .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
            }
            .id(i).transition(.asymmetric(insertion: .move(edge: ahead ? .trailing : .leading).combined(with: .opacity), removal: .move(edge: ahead ? .leading : .trailing).combined(with: .opacity)))
            HStack(spacing: 12) {
                Button(end ? L("رجوع للوصفة") : L("السابق")) { if end { dismiss() } else { go(to: i - 1) } }.buttonStyle(Primary(fill: .white.opacity(0.14), text: .white, height: 58)).disabled(i == 0).frame(maxWidth: 140)
                Button(end ? L("سجّل اللي أكلته") : i == steps.count - 1 ? L("خلصت") : L("التالي")) { if end { ask = Pending(item, ate, model: model) { dismiss() } } else { go(to: i + 1) } }.buttonStyle(Primary(fill: .white, text: Color.night, height: 58))
            }
            .padding(.horizontal, 20).padding(.vertical, 10)
        }
        .foregroundStyle(.white)
        .background { RadialGradient(colors: [Color(hex: 0x1C6A62), Color.night], center: UnitPoint(x: 0.5, y: 0.34), startRadius: 0, endRadius: 520).ignoresSafeArea() }
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 30, coordinateSpace: .global).onEnded { g in
            let x = g.translation.width
            // The last page has a ruler of its own to drag.
            if i < steps.count, abs(x) > 60, abs(x) > abs(g.translation.height) * 1.5 { go(to: i + ((x < 0) == Lang.isEnglish ? 1 : -1)) }
        })
        .sensoryFeedback(.selection, trigger: i)
        .asksMeal($ask)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; if run, clocks.isEmpty { toggle() } }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; for n in clocks.keys { Self.notify(n, at: nil) } }
        .task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(250)); tick() } }
    }

    private var page: some View {
        let min = Cooking.minutes(steps[i]), use = Cooking.used(steps[i], item.recipe.ingredients).prefix(4)
        return VStack(spacing: 20) {
            Text(L("الخطوة \(i + 1) من \(steps.count)")).font(.lq(14, .semi)).padding(.horizontal, 14).padding(.vertical, 5).background(.white.opacity(0.12), in: Capsule())
            if use.isEmpty { Plate(item.recipe.asFood, 150).shadow(color: .black.opacity(0.35), radius: 9, y: 12) }
            else {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Array(use.enumerated()), id: \.offset) { n, p in
                        VStack(spacing: 6) { Plate(p.food, use.count > 2 ? 74 : 104).shadow(color: .black.opacity(0.35), radius: 9, y: 12); Text(Cooking.name(p.food)).font(.lq(13)).opacity(0.85).multilineTextAlignment(.center).lineLimit(2) }.frame(maxWidth: 110).rise(n)
                    }
                }
            }
            Text(Cooking.step(steps[i], k)).font(.lq(25, .semi)).lineSpacing(9).multilineTextAlignment(.center).minimumScaleFactor(0.7)
            if let min { dial(min) }
        }
    }
    private func dial(_ min: Int) -> some View {
        let l = left(i), on = running(i), over = clocks[i] != nil && l <= 0, gold = Color.saffron
        return Button(action: toggle) {
            ZStack {
                Circle().stroke(.white.opacity(0.16), lineWidth: 8)
                Circle().trim(from: 0, to: 1 - l / Double(min * 60)).stroke(gold, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                VStack(spacing: 4) { Text(clock(l)).font(.lq(30, .bold)).monospacedDigit().foregroundStyle(over ? gold : .white); Icon(on ? "pause" : over ? "arrows-clockwise" : "play", 20) }
            }
            .frame(width: 136, height: 136).contentShape(Circle())
        }
        .buttonStyle(.press).sensoryFeedback(.impact(weight: .medium), trigger: on).accessibilityLabel(on ? L("إيقاف المؤقت") : L("تشغيل المؤقت")).accessibilityValue(clock(l))
    }
    private var bravo: some View {
        VStack(spacing: 8) {
            Text(L("بالعافية!")).font(.lq(32, .bold)).rise()
            Text(L("\(tr(item.recipe.name)) جاهز للأكل")).font(.lq(17)).opacity(0.85).multilineTextAlignment(.center).rise(1)
            Eaten(item: item, pot: $pot, ate: $ate).padding(.top, 10).padding(.horizontal, -8).rise(2)
        }
        .sensoryFeedback(.success, trigger: i)
    }

    private func go(to n: Int) { let n = min(steps.count, max(0, n)); guard n != i else { return }; ahead = n > i; animate { i = n } }
    private func left(_ n: Int) -> Double {
        guard let c = clocks[n] else { return Double((Cooking.minutes(steps[n]) ?? 0) * 60) }
        return max(0, c.end.map { $0.timeIntervalSince(now) } ?? c.left)
    }
    private func running(_ n: Int) -> Bool { clocks[n]?.end != nil }
    private func clock(_ s: Double) -> String { let s = Int(s.rounded(.up)); return String(format: "%d:%02d", s / 60, s % 60) }
    private func toggle() {
        guard i < steps.count, let min = Cooking.minutes(steps[i]) else { return }
        now = Date()
        let l = left(i)
        if running(i) { clocks[i] = Clock(left: l); Self.notify(i, at: nil) }
        else { let e = now.addingTimeInterval(l > 0 ? l : Double(min * 60)); clocks[i] = Clock(end: e); Self.notify(i, at: e) }
    }
    private func tick() {
        guard clocks.values.contains(where: { $0.end != nil }) else { return }
        now = Date()
        for (n, c) in clocks { if let e = c.end, e <= now {
            clocks[n] = Clock(left: 0)
            AudioServicesPlayAlertSound(1304); model.show(L("انتهى وقت الخطوة \(n + 1)"))
        } }
    }
    /// Also rings when the phone is locked or another app is open.
    private static func notify(_ n: Int, at d: Date?) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["cook:\(n)"])
        guard let d, d.timeIntervalSinceNow > 1 else { return }
        let x = UNMutableNotificationContent()
        x.title = L("لقمة"); x.body = L("انتهى وقت الخطوة \(n + 1)"); x.sound = .default
        c.add(UNNotificationRequest(identifier: "cook:\(n)", content: x, trigger: UNTimeIntervalNotificationTrigger(timeInterval: d.timeIntervalSinceNow, repeats: false)))
    }
}
