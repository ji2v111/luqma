import SwiftUI
import LuqmaCore

struct FoodSearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Set when the user started from a meal; otherwise they are asked once a food is confirmed.
    @State var meal: Int? = nil
    /// When set, picking a food returns it (for meals and recipes) instead of logging it.
    var onPick: ((Portion) -> Void)?

    enum Scope: CaseIterable { case all, favs, meals, recipes, foods
        var name: String { switch self { case .all: L("الكل"); case .favs: L("المفضلة"); case .meals: L("وجباتي"); case .recipes: L("وصفاتي"); case .foods: L("أغذيتي") } } }
    enum Tool: Hashable { case barcode, voice, scan, quick }
    @State private var scope = Scope.all
    @State private var text = ""
    @State private var results: [Food] = []
    @State private var online: [Food] = []
    @State private var searching = false
    @State private var netError: String?
    @State private var frequent = false
    @State private var detail: Portion?
    @State private var added = 0
    @State private var editFood: Food?
    @State private var ask: Pending?
    @State private var kitchen: KitchenView.Route?
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 14) {
            bar
            if scope == .all, onPick == nil, text.isEmpty {
                Text(meal.map { L("وش أكلت في \(model.mealName($0))؟") } ?? L("وش أكلت؟")).lq(25, .bold).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader).transition(.opacity)
            }
            field
            if scope != .all {
                Chips(items: Scope.allCases.filter { $0 != .all && (onPick == nil || $0 != .meals) }.map { ($0, $0.name) }, pick: $scope)
                Text(why).lq(14, .regular, .mute).frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch scope { case .all: all; case .favs: liked; case .meals: meals; case .recipes: recipes; case .foods: foods }
                }
                .padding(.bottom, 30)
            }
            .id(scope).scrollDismissesKeyboard(.immediately).scrollIndicators(.hidden)
        }
        .padding(.horizontal, 18).padding(.top, 12).background(Color.page).toolbar(.hidden, for: .navigationBar)
        .task(id: text) {
            online = []; netError = nil
            try? await Task.sleep(for: .milliseconds(120))
            if !Task.isCancelled { let r = model.foods.search(text); animate(.easeOut(duration: 0.18)) { results = r } }
        }
        .navigationDestination(item: $editFood) { CreateFoodView(editing: $0) }
        .navigationDestination(item: $kitchen) { k in KitchenView(start: k.name, meal: meal, onPick: onPick.map { f in { p in f(p); dismiss() } }, onLogged: { added += 1 }) }
        .asksMeal($ask)
        .navigationDestination(for: Tool.self) { t in
            switch t {
            case .barcode: BarcodeView(meal: meal)
            case .voice: VoiceView(meal: meal)
            case .scan: PhotoView(kind: "meal", meal: meal)
            case .quick: QuickAddView(meal: meal)
            }
        }
        .popup(item: $detail) { p in
            FoodDetailView(portion: p, meal: meal, onPick: onPick.map { f in { f($0); dismiss() } }, onLogged: { added += 1 }).feedback()
        }
    }

    private var bar: some View {
        HStack {
            if scope == .all { Button { dismiss() } label: { Round("x", fill: .card, tint: .ink) }.buttonStyle(.press).accessibilityLabel(L("إغلاق")) }
            else { Button { text = ""; animate { scope = .all } } label: { Round(Icon.back, fill: .card, tint: .ink) }.buttonStyle(.press).accessibilityLabel(L("رجوع")) }
            Spacer()
            if scope != .all { Text(L("محفوظاتي")).lq(18, .semi, .ink) }
            else if onPick != nil { Text(L("اختر مكونًا")).lq(18, .semi, .ink) }
            else if let m = meal {
                Menu { MealPicker(meal: Binding(get: { m }, set: { meal = $0 })) } label: { HStack(spacing: 6) { Text(model.mealName(m)).lq(18, .semi, .ink); Icon("caret-down", 16).foregroundStyle(Color.ink) }.frame(minHeight: 44) }
            } else { Text(L("إضافة أكل")).lq(18, .semi, .ink) }
            Spacer()
            if added > 0 {
                Button(L("تم، \(added)")) { dismiss() }.buttonStyle(Pill()).contentTransition(.numericText()).transition(.scale.combined(with: .opacity))
            }
            LookButtons()
        }
        .animation(Motion.on ? Motion.bouncy : nil, value: added)
    }
    private var field: some View {
        HStack(spacing: 12) {
            Icon("magnifying-glass", 20).foregroundStyle(typing ? Color.brand : .mute)
            TextField(scope == .all ? L("اكتب اسم الأكل، مثل: بيض") : L("ابحث في محفوظاتي"), text: $text).accessibilityLabel(L("ابحث عن أكل")).font(.lq(17)).focused($typing).autocorrectionDisabled().submitLabel(.search).onSubmit { Task { await searchOnline() } }
            if !text.isEmpty { Button { text = "" } label: { Icon("x", 17).foregroundStyle(Color.mute).frame(width: 36, height: 44) }.accessibilityLabel(L("مسح")) }
            else if onPick == nil { NavigationLink(value: Tool.voice) { Icon("microphone", 22).foregroundStyle(Color.mute).frame(width: 36, height: 44) }.accessibilityLabel(L("تسجيل صوتي")) }
        }
        .padding(.horizontal, 18).frame(minHeight: 56).background(Color.card, in: Capsule())
        .overlay { Capsule().stroke(Color.brand, lineWidth: 2).opacity(typing ? 1 : 0) }
        .animation(Motion.on ? .easeOut(duration: 0.2) : nil, value: typing).contentShape(Capsule()).onTapGesture { typing = true }
    }

    private func matches(_ s: String...) -> Bool { text.isEmpty || s.contains { TextNorm.fold($0).contains(TextNorm.fold(text)) } }
    private func quick(_ p: Portion, _ mark: @escaping () -> Void) {
        if let onPick { onPick(p); dismiss() } else { log([p], p.food.title, mark) }
    }
    private func log(_ items: [Portion], _ name: String, _ mark: @escaping () -> Void) {
        let add = { (i: Int) in model.log(items, meal: i); added += 1; mark() }
        if let meal { add(meal) } else { typing = false; ask = Pending(name: name, kcal: items.map(\.nutrients).total().calories, add: add) }
    }
    private func row(_ p: Portion) -> some View {
        Button { typing = false; detail = p } label: { FoodRow(p) { quick(p, $0) } }.buttonStyle(Press(scale: 0.98))
    }
    private func link(_ t: String, _ icon: String) -> some View {
        HStack(spacing: 12) { Round(icon, 40); Text(t).lq(15, .semi, .ink).multilineTextAlignment(.leading); Spacer(); Icon(Icon.forward, 15).foregroundStyle(Color.mute) }.padding(.vertical, 8).contentShape(Rectangle())
    }
    private func block(@ViewBuilder _ c: () -> some View) -> some View { VStack(spacing: 0) { c() }.padding(.horizontal, 16).padding(.vertical, 5).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous)) }
    private func delete(_ f: @escaping () -> Void) -> some View { Button(L("حذف"), role: .destructive, action: f) }

    @ViewBuilder private var all: some View {
        if text.isEmpty {
            if onPick != nil { browse; recent([]) } else {
                let at = meal ?? model.mealNow, ideas = model.read([Portion]()) { try $0.ideas(meal: at) { model.foods.named($0) } }
                Heading(L("يناسب \(model.mealName(at))"))
                Rows(ideas, id: \.food.id) { row($0) }.rise()
                HStack(spacing: 10) {
                    tool(.barcode, "barcode", L("باركود منتج"), 0xFFB3A0, 0x5D1A10); tool(.scan, "camera", L("صوّر أكلك"), 0xFFC45C, 0x4A2C00); tool(.quick, "lightning", L("سعرات فقط"), 0xBDEBD3, 0x0A4131)
                }
                .padding(.top, 6)
                recent(ideas)
                saved
                browse
            }
        } else {
            let mine = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.filter { matches($0.food.name) }.map(\.food)
            let used = Dictionary(model.read([Portion]()) { try $0.history() }.map { ($0.food.id, $0) }, uniquingKeysWith: { a, _ in a })
            let list = mine + results
            if !list.isEmpty { Rows(list) { f in row(used[f.id] ?? Portion(food: f)) } }
            if !online.isEmpty { Heading("Open Food Facts"); Rows(online) { row(Portion(food: $0)) } }
            block {
                if searching { HStack(spacing: 12) { Loader(size: 30, look: .brand); Text(L("نبحث في Open Food Facts")).lq(15, .regular, .mute); Spacer() }.padding(.vertical, 16) }
                else {
                    if let netError { Text(netError).lq(14, .regular, .mute).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12) }
                    Button { Task { await searchOnline() } } label: { link(L("ابحث في الإنترنت عن \"\(text)\""), "globe") }.buttonStyle(.press)
                }
                Color.line.frame(height: 1)
                NavigationLink { CreateFoodView(name: text) { p in detail = p } } label: { link(L("أضف صنفًا جديدًا"), "plus") }.buttonStyle(.press)
            }
        }
    }
    private var why: String {
        switch scope {
        case .all: ""
        case .favs: L("أكلك ووصفاتك اللي حطيت عليها قلب")
        case .meals: L("وجبة كاملة تسجلها بضغطة، مثل فطورك المعتاد")
        case .recipes: L("أكلة تطبخها أنت، ونحسب لك سعرات الحصة منها")
        case .foods: L("منتج أو أكل ما لقيته في البحث وكتبت قيمه بنفسك")
        }
    }
    private var favs: [Favorite] { model.read([Favorite]()) { try $0.store.all(Favorite.self) }.reversed() }
    private var saved: some View {
        let n = favs.count
        return block {
            shelf("heart-fill", L("المفضلة"), n > 0 ? L("عددها \(n)، وتسجلها بضغطة") : L("كل أكل تحط عليه قلب تلقاه هنا"), .berry, .favs)
            Color.line.frame(height: 1)
            shelf("book-open", L("محفوظاتي"), L("وجبات ووصفات وأصناف سويتها أنت"), .brand, onPick == nil ? .meals : .recipes)
        }
    }
    private func shelf(_ icon: String, _ t: String, _ sub: String, _ tint: Color, _ to: Scope) -> some View {
        Button { animate { scope = to } } label: {
            HStack(spacing: 12) {
                Round(icon, 40, fill: tint == .brand ? .brandSoft : tint.opacity(0.14), tint: tint)
                VStack(alignment: .leading, spacing: 1) { Text(t).lq(16, .semi, .ink); Text(sub).lq(13, .regular, .mute) }
                Spacer(); Icon(Icon.forward, 15).foregroundStyle(Color.mute)
            }
            .padding(.vertical, 9).contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
    @ViewBuilder private var liked: some View {
        let list = favs.filter { matches($0.food.name, $0.food.title) }
        if list.isEmpty { Empty(icon: "heart", title: text.isEmpty ? L("المفضلة فاضية") : L("ما لقيناه في المفضلة"), text: L("افتح أي أكل أو وصفة واضغط القلب فوق، وتلقاه هنا بضغطة")).card(0) }
        else { Rows(list) { f in HStack(spacing: 2) { HeartOff(f: f); row(Portion(food: f.food)) } } }
    }
    @ViewBuilder private var browse: some View {
        Heading(L("مطابخ العالم"), link: (L("الكل"), { kitchen = .init() }))
        Kitchens(items: Array(model.places.prefix(14)), all: { kitchen = .init() }) { kitchen = .init(name: $0) }
    }
    /// Favourites and the last foods logged, without those already offered above.
    @ViewBuilder private func recent(_ shown: [Portion]) -> some View {
        let have = Set(shown.map(\.food.id))
        let fav = favs.filter { !have.contains($0.food.id) }
        let h = Array(model.read([Portion]()) { try $0.history(byFrequency: frequent) }.filter { !have.contains($0.food.id) }.prefix(10))
        if onPick != nil { saved }
        if !fav.isEmpty { Heading(L("المفضلة"), link: (L("الكل"), { animate { scope = .favs } })); Rows(Array(fav.prefix(5))) { row(Portion(food: $0.food)) } }
        if !h.isEmpty {
            Heading(frequent ? L("الأكثر تسجيلًا") : L("آخر ما سجلت"), link: (frequent ? L("الأحدث") : L("الأكثر"), { animate { frequent.toggle() } }))
            Rows(h, id: \.food.id) { row($0) }
        }
    }
    private func tool(_ t: Tool, _ icon: String, _ name: String, _ bg: UInt32, _ fg: UInt32) -> some View {
        NavigationLink(value: t) {
            VStack(spacing: 6) { Icon(icon, 25); Text(name).font(.lq(12, .semi)).lineLimit(1).minimumScaleFactor(0.7) }
                .foregroundStyle(Color(hex: fg)).padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 80).background(Color(hex: bg), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.press)
    }

    @ViewBuilder private var meals: some View {
        let list = model.read([SavedMeal]()) { try $0.store.all(SavedMeal.self) }.filter { matches($0.name) }
        block { NavigationLink { SavedMealEditor(meal: SavedMeal(name: "", items: [])) } label: { link(L("إنشاء وجبة"), "plus") }.buttonStyle(.press) }
        if !list.isEmpty {
            Rows(list) { m in
                NavigationLink { SavedMealEditor(meal: m) } label: {
                    FoodRow(name: m.name, detail: m.items.map(\.food.title).joined(separator: L("، ")), nutrients: m.nutrients, plate: .some(m.items.first.flatMap { Dishes.kind($0.food) })) { log(m.items, m.name, $0) }
                }
                .buttonStyle(Press(scale: 0.98)).contextMenu { delete { model.change { try $0.store.delete(m) } } }
            }
        }
    }
    @ViewBuilder private var recipes: some View {
        let list = model.read([Recipe]()) { try $0.store.all(Recipe.self) }.filter { matches($0.name) }
        block {
            NavigationLink { RecipeEditor(recipe: Recipe(name: "", servings: 1, ingredients: [])) } label: { link(L("إنشاء وصفة"), "plus") }.buttonStyle(.press)
            Color.line.frame(height: 1)
            NavigationLink { RecipeImportView() } label: { link(L("استيراد وصفة من رابط"), "link") }.buttonStyle(.press)
        }
        if !list.isEmpty {
            Rows(list) { r in
                NavigationLink { if r.by == Ask.chat { RecipeDetail(item: CatalogRecipe(own: r)).covers() } else { RecipeEditor(recipe: r) } } label: { FoodRow(Portion(food: r.asFood)) { quick(Portion(food: r.asFood), $0) } }
                    .buttonStyle(Press(scale: 0.98)).contextMenu { delete { model.change { try $0.store.delete(r) } } }
            }
        }
    }
    @ViewBuilder private var foods: some View {
        let list = model.read([CustomFood]()) { try $0.store.all(CustomFood.self) }.filter { matches($0.food.name) }
        block { NavigationLink { CreateFoodView(name: "") { p in detail = p } } label: { link(L("إنشاء صنف"), "plus") }.buttonStyle(.press) }
        if !list.isEmpty {
            Rows(list) { f in
                row(Portion(food: f.food)).contextMenu { Button(L("تعديل")) { editFood = f.food }; delete { model.change { try $0.store.delete(f) } } }
            }
        }
    }

    private func searchOnline() async {
        guard !text.isEmpty, let r = OpenFoodFacts.searchRequest(text) else { return }
        guard model.cloud.online else { netError = L("البحث في الإنترنت يحتاج نت. باقي الأصناف محفوظة في جوالك"); return }
        let asked = text
        searching = true; netError = nil
        defer { searching = false }
        do {
            let (d, resp) = try await URLSession.shared.data(for: r)
            guard asked == text else { return }
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let have = Set(results.map(\.id))
            online = OpenFoodFacts.parseSearch(d).filter { !have.contains($0.id) }
            if online.isEmpty { netError = L("ما لقينا نتائج إضافية") }
        } catch is CancellationError {} catch { if asked == text { netError = L("تعذر البحث. تأكد من الإنترنت وحاول مرة ثانية") } }
    }
}

struct FoodDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var portion: Portion
    /// Without one, the user is asked after confirming the amount.
    @State var meal: Int? = nil
    var entry: DiaryEntry?
    /// `onPick` gets a food that was already chosen, with its new amount.
    var change = false
    var onPick: ((Portion) -> Void)?
    var onLogged: (() -> Void)?
    /// Takes the ingredient out of its recipe.
    var onDrop: (() -> Void)?
    @State private var time = Date()
    @State private var scroll: CGFloat = 0
    @State private var landed = Motion.still
    @State private var typing = false
    @State private var typed = ""
    @State private var ask: Pending?

    var body: some View {
        let n = portion.nutrients, f = portion.food, kind = Dishes.kind(f), tall: CGFloat = kind == nil ? 190 : 330
        ZStack(alignment: .top) {
            Color.page.ignoresSafeArea()
            RadialGradient(colors: [Color.saffron, Color(hex: 0xF08A3C), Color(hex: 0xD9632E)], center: UnitPoint(x: 0.5, y: 0.52), startRadius: 0, endRadius: 330)
                .frame(height: tall + 90 + max(0, scroll)).ignoresSafeArea()
            Group {
                if kind != nil { Plate(kind, 272) } else { Icon("fork-knife", 74).foregroundStyle(.white.opacity(0.9)).frame(height: 130) }
            }
            .padding(.top, kind == nil ? 44 : 40).scaleEffect(landed ? 1 + max(0, scroll) / 700 : 0.6).rotationEffect(.degrees(landed ? Double(min(0, scroll)) / 9 : -50))
            .offset(y: min(0, scroll) * 0.35).opacity(landed ? 1 : 0)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.title).lq(25, .bold).fixedSize(horizontal: false, vertical: true)
                            Text([f.brand.map(tr), f.source.label].compactMap { $0 }.joined(separator: L("، "))).lq(13, .regular, .mute)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(model.energy(n.calories)).lq(38, .bold).tracking(-1).contentTransition(.numericText(value: n.calories)).lineLimit(1)
                            Text(model.energyUnit).lq(13, .regular, .mute)
                        }
                    }
                    macros(n)
                    amount(f)
                    if onPick == nil {
                        if entry != nil, let m = meal { MealChips(meal: Binding(get: { m }, set: { meal = $0 })) }
                        DatePicker(L("الوقت"), selection: $time, displayedComponents: .hourAndMinute).font(.lq(16, .semi)).card(14)
                    }
                    facts(n)
                    if let onDrop { Button(L("احذف المكوّن")) { dismiss(); onDrop() }.font(.lq(16, .semi)).foregroundStyle(Color.over).frame(maxWidth: .infinity, minHeight: 48).buttonStyle(.press) }
                }
                .padding(20).padding(.top, 4).padding(.bottom, 90)
                .background(Color.page, in: UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36, style: .continuous))
                .padding(.top, tall)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minY } action: { scroll = $0 }
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .top) { topBar(f) }
        .overlay(alignment: .bottom) {
            Button(action: save) { Text(change ? L("حفظ التعديل") : onPick != nil ? L("أضف المكون") : entry != nil ? L("حفظ التعديل") : meal.map { L("أضف إلى \(model.mealName($0))") } ?? L("إضافة")) }.buttonStyle(.primary).disabled(portion.quantity <= 0)
                .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 8)
                .background { LinearGradient(colors: [.page.opacity(0), .page], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45)).ignoresSafeArea() }
        }
        .animation(Motion.on ? .snappy(duration: 0.2) : nil, value: portion)
        .presentationCornerRadius(38).presentationBackground(Color.page).font(.lq(16)).foregroundStyle(Color.ink)
        .onAppear { if let entry { time = entry.loggedAt }; if !landed { animate(.spring(response: 0.7, dampingFraction: 0.72)) { landed = true } } }
        .asksMeal($ask)
        .alert(L("عدد الحصص"), isPresented: $typing) {
            TextField("1", text: $typed).keyboardType(.decimalPad)
            Button(L("تم")) { if let v = Fmt.parse(typed), v > 0, v <= 5000 { portion.quantity = v } }
            Button(L("إلغاء"), role: .cancel) {}
        }
    }

    private func topBar(_ f: Food) -> some View {
        let fav = model.read(false) { try $0.store.get(Favorite.self, f.id) != nil }
        return HStack {
            Button { dismiss() } label: { Icon("x", 20).frame(width: 44, height: 44).glass(Circle()) }.buttonStyle(.press).accessibilityLabel(L("إغلاق"))
            Spacer()
            LookButtons(draft: true)
            Button { model.change { try fav ? $0.store.delete(Favorite(food: f)) : $0.store.save(Favorite(food: f)) } } label: {
                Icon(fav ? "heart-fill" : "heart", 21).foregroundStyle(fav ? Color.berry : .ink).scaleEffect(fav ? 1.12 : 1).frame(width: 44, height: 44).glass(Circle())
            }
            .buttonStyle(.press).animation(Motion.on ? Motion.bouncy : nil, value: fav).sensoryFeedback(.impact(weight: .light), trigger: fav).accessibilityLabel(fav ? L("إزالة من المفضلة") : L("إضافة للمفضلة"))
        }
        .padding(.horizontal, 18).padding(.top, 16)
    }
    private func macros(_ n: Nutrients) -> some View {
        let t = max(n.carbs * 4 + n.protein * 4 + n.fat * 9, 0.001)
        return HStack(spacing: 10) {
            ForEach([(Nutrient.carbs, 4.0), (.protein, 4), (.fat, 9)], id: \.0) { k, c in
                VStack(spacing: 6) {
                    ZStack { Ring(value: n[k] * c, goal: t, color: k.color, warns: false); Text(Fmt.int(n[k])).lq(15, .bold).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6).padding(8) }.frame(width: 58, height: 58)
                    Text("\(k.short)\(L("، "))\(k.unit)").lq(13)
                }
                .padding(.vertical, 14).frame(maxWidth: .infinity).background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous)).accessibilityElement(children: .combine)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private func amount(_ f: Food) -> some View {
        let gram = portion.servingIndex == f.gramServingIndex
        return VStack(spacing: 10) {
            HStack {
                Text(L("الكمية")).lq(16, .semi)
                Spacer()
                Menu {
                    Picker(L("حجم الحصة"), selection: Binding(get: { portion.servingIndex }, set: { i in
                        // Keep the same weight when the unit changes.
                        let old = f.servings[portion.servingIndex].multiplier * portion.quantity, m = f.servings[i].multiplier
                        portion.servingIndex = i
                        portion.quantity = i == f.gramServingIndex ? max(1, (old / m).rounded()) : max(0.25, (old / m * 4).rounded() / 4)
                    })) { ForEach(f.servings.indices, id: \.self) { Text(f.servings[$0].title).tag($0) } }
                } label: { HStack(spacing: 6) { Text(f.servings[portion.servingIndex].title).lq(15, .medium, .brand); Icon("caret-down", 14).foregroundStyle(Color.brand) }.frame(minHeight: 32) }
                .accessibilityLabel(L("حجم الحصة"))
            }
            Button { typed = Fmt.num(portion.quantity, 2); typing = true } label: { Text(Fmt.num(portion.quantity, 2)).lq(30, .bold, .brand).contentTransition(.numericText(value: portion.quantity)).padding(.horizontal, 20) }
                .buttonStyle(.press).accessibilityLabel(L("عدد الحصص")).accessibilityValue(Fmt.num(portion.quantity, 2))
            if gram { Ruler(value: $portion.quantity, range: 1...3000, step: 1, label: L("الكمية"), height: 70, unit: L("غ")) }
            else { Ruler(value: $portion.quantity, range: 0.25...50, step: 0.25, label: L("الكمية"), major: 4, spacing: 15, height: 70) }
        }
        .card()
    }
    private func facts(_ n: Nutrients) -> some View {
        let goal = model.journal.goal(on: model.day).base
        return VStack(spacing: 0) {
            Text(L("القيم الغذائية")).lq(17, .semi).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
            ForEach(Nutrient.allCases.filter { n.reported($0) != nil }) { k in
                HStack {
                    Text(k.name); Spacer()
                    Text("\(Fmt.num(n[k])) \(k.unit)").font(.lq(15, .semi))
                    Text(goal[k] > 0 ? "\(Fmt.int(n[k] / goal[k] * 100))%" : "").lq(13, .regular, .mute).frame(width: 48, alignment: .trailing)
                }
                .font(.lq(15)).padding(.vertical, 9).overlay(alignment: .top) { Color.line.frame(height: 1) }.accessibilityElement(children: .combine)
            }
            Text(L("النسبة من هدفك اليومي. العناصر اللي ما تطلع ما ذكرها المصدر")).lq(12, .regular, .mute).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
        }
        .card()
    }

    private func save() {
        if let onPick { dismiss(); onPick(portion); return }
        let base = Day.date(entry?.date ?? model.day), hm = Calendar.current.dateComponents([.hour, .minute], from: time)
        let at = Day.calendar.date(bySettingHour: hm.hour ?? 12, minute: hm.minute ?? 0, second: 0, of: base) ?? time
        if var e = entry {
            e.portion = portion; e.meal = meal ?? e.meal; e.loggedAt = at
            let new = e
            if model.change(L("انحفظ التعديل"), { try $0.store.save(new) }) { dismiss() }
        } else {
            let p = portion, add = { (i: Int) in model.log([p], meal: i, at: at); onLogged?(); dismiss() }
            if let meal { add(meal) } else { ask = Pending(name: p.food.title, kcal: p.nutrients.calories, add: add) }
        }
    }
}

struct MacroDonut: View {
    @Environment(AppModel.self) private var model
    var n: Nutrients
    var body: some View {
        let parts = [(n.carbs * 4, Color.carbs), (n.protein * 4, Color.protein), (n.fat * 9, Color.fat)], t = max(parts.map(\.0).reduce(0, +), 0.001)
        ZStack {
            Circle().stroke(Color.line, lineWidth: 10)
            ForEach(0..<3, id: \.self) { i in
                let a = parts[..<i].map(\.0).reduce(0, +) / t
                Circle().trim(from: a, to: a + parts[i].0 / t).stroke(parts[i].1, lineWidth: 10).rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) { Text(model.energy(n.calories)).font(.lq(18, .bold)); Text(model.energyUnit).lq(11, .regular, .mute) }.lineLimit(1).minimumScaleFactor(0.6).padding(12)
        }
        .padding(5).dynamicTypeSize(...DynamicTypeSize.large).accessibilityElement(children: .combine)
    }
}
struct MacroLine: View {
    var n: Nutrients
    var body: some View {
        HStack {
            MacroDonut(n: n).frame(width: 98, height: 98)
            ForEach([Nutrient.carbs, .protein, .fat]) { k in
                VStack(spacing: 2) { Text("\(Fmt.int(n[k])) \(k.unit)").lq(17, .bold, k.color); Text(k.short).lq(13, .regular, .mute) }.frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }
}
