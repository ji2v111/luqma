import SwiftUI
import LuqmaCore

/// The coach's orb: slow turning colours that quicken while it is thinking.
struct CoachOrb: View {
    var size: CGFloat, busy: Bool
    @State private var turn = false
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors: [Color(hex: 0x0C5B45), Color(hex: 0x5FD3A8), Color.saffron, Color(hex: 0xF4708A), Color(hex: 0x0C5B45)], center: .center)).rotationEffect(.degrees(turn ? 360 : 0)).blur(radius: size * 0.1)
            Circle().fill(RadialGradient(colors: [.white.opacity(0.75), .white.opacity(0)], center: UnitPoint(x: 0.34, y: 0.26), startRadius: 0, endRadius: size * 0.42))
            Icon("sparkle", size * 0.34).foregroundStyle(.white)
        }
        .frame(width: size, height: size).clipShape(Circle()).shadow(color: Color(hex: 0x0C5B45).opacity(0.3), radius: 20, y: 10).scaleEffect(busy ? 1.07 : 1).accessibilityHidden(true)
        .onAppear { if Motion.on { withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { turn = true } } }
        .animation(Motion.on ? (busy ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default) : nil, value: busy)
    }
}

/// On Today: what the coach can do, one tap away.
struct CoachCard: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { animate { model.tab = .coach } } label: {
                HStack(spacing: 14) {
                    CoachOrb(size: 58, busy: false)
                    VStack(alignment: .leading, spacing: 0) { Text(L("اسأل المدرب")).font(.lq(19, .bold)); Text(L("يعرف يومك، ويجاوبك أو يكتب لك وصفة")).font(.lq(14)).opacity(0.88) }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Icon(Icon.forward, 18)
                }
                .padding(.horizontal, 16).contentShape(Rectangle())
            }
            .buttonStyle(Press(scale: 0.98))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(questions, id: \.self) { q in Button { model.askCoach(q) } label: { Text(q).font(.lq(14, .medium)).padding(.horizontal, 15).frame(minHeight: 40).background(.white.opacity(0.16), in: Capsule()) }.buttonStyle(.press) } }.padding(.horizontal, 16)
            }
        }
        .foregroundStyle(.white).padding(.vertical, 16)
        .background(LinearGradient(colors: [Color.leaf, Color.forest], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous)).shadow(color: Color.forest.opacity(0.22), radius: 14, y: 10)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private var questions: [String] {
        let s = model.summary(Day.key())
        let first = s.entries.isEmpty ? [L("وش أفطر اليوم؟"), L("اكتب لي وصفة فطور صحي")] : s.remaining > 0 ? [L("وش آكل الحين؟"), L("كيف أزيد البروتين؟")] : [L("وش يشبعني بسعرات قليلة؟"), L("ليش وزني ثابت؟")]
        return first + [L("كم سعرة في الكبسة؟")]
    }
}

struct CoachView: View {
    enum Page: Hashable { case review(turn: String, recipe: String), recipe(String), services, advanced }
    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var eat: CatalogRecipe?
    @State private var food: Portion?
    @State private var log: ChatTurn?
    @State private var path: [Page] = []
    @FocusState private var typing: Bool

    var body: some View {
        let chat = model.chat
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                SkyScroll {
                    VStack(alignment: .leading, spacing: 14) {
                        TabTitle(L("المدرب"), model.ai.active == nil ? L("يجاوبك من جوالك، ومع AI إذا أضفته") : L("يجاوبك من يومياتك ووصفات لقمة"))
                        if chat.turns.isEmpty { start } else { talk }
                        if chat.busy { HStack(spacing: 12) { CoachOrb(size: 46, busy: true); Text(model.ai.active == nil ? L("لحظة") : L("أبحث في وصفاتك ويومياتك")).lq(14, .regular, .mute) }.transition(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity)) }
                        if let e = chat.error, let key = model.ai.active { AINotice(e: e, account: key) { chat.retry(model) } }
                        if !chat.turns.isEmpty, !chat.busy { Button(L("محادثة جديدة")) { animate { chat.clear() } }.buttonStyle(Pill()) }
                        Color.clear.frame(height: 172).id("end")
                    }
                    .padding(.top, 6)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: chat.turns.count) { _, n in if n > 0 { animate { proxy.scrollTo("end", anchor: .bottom) } } }
                .onChange(of: chat.busy) { _, b in if b { animate { proxy.scrollTo("end", anchor: .bottom) } } }
                .task { if !chat.turns.isEmpty { try? await Task.sleep(for: .milliseconds(60)); proxy.scrollTo("end", anchor: .bottom) } }
            }
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .bottom) { askBar.padding(.horizontal, 18).padding(.bottom, typing ? 10 : 92) }
            .animation(Motion.on ? Motion.spring : nil, value: typing)
            .navigationDestination(for: Page.self) { page($0).covers() }
            .popup(item: $eat) { EatSheet(item: $0).feedback() }
            .popup(item: $food) { FoodDetailView(portion: $0).feedback() }
            .popup(item: $log) { LogReview(turn: $0) }
            .onChange(of: chat.draft, initial: true) { _, d in
                guard let d else { return }
                text = d; chat.draft = nil
                if !d.isEmpty { typing = true }
            }
        }
    }
    @ViewBuilder private func page(_ p: Page) -> some View {
        switch p {
        case .review(let t, let r): if let r = model.chat.turns.first(where: { $0.id == t })?.made.first(where: { $0.id == r }) { RecipeReview(turn: t, recipe: r) }
        case .recipe(let id): if let c = model.recipe(id) { RecipeDetail(item: c) }
        case .services: AIView()
        case .advanced: AdvancedView()
        }
    }

    // MARK: Before the first question

    @ViewBuilder private var start: some View {
        VStack(spacing: 14) { CoachOrb(size: 104, busy: false); Text(headline).lq(26, .bold).multilineTextAlignment(.center) }.frame(maxWidth: .infinity).padding(.vertical, 10).rise()
        starters.rise(1)
        if model.ai.active == nil { offer.rise(2) }
        eatNow.rise(2)
        Heading(L("تحليل أسبوعك"))
        ForEach(Array(model.read([Insight]()) { try Coach.week($0) }.enumerated()), id: \.element.id) { i, x in insight(x).rise(2 + i) }
    }
    private var headline: String {
        let s = model.summary(Day.key()), name = model.profile.name
        if s.entries.isEmpty { return L("يا \(name)، يومك لسه ما بدأ") }
        return s.remaining < 0 ? L("يا \(name)، وصلت هدفك اليوم") : L("يا \(name)، باقي لك \(model.energy(s.remaining)) \(model.energyUnit)")
    }
    /// The questions people start with, each with the kind of answer it brings.
    private var starters: some View {
        let all = [("fork-knife", L("وش آكل الحين؟"), L("من الباقي في يومك")), ("chef-hat", L("اكتب لي وصفة عشاء بـ500 سعرة"), L("بالمقادير والأوقات")),
                   ("flame", L("كم سعرة في الكبسة؟"), L("جواب فوري بدون نت")), ("microphone", L("اكلت بيضتين وخبز"), L("تراجعها وتنضاف"))]
        return Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach([0, 2], id: \.self) { row in GridRow { ForEach(row..<row + 2, id: \.self) { i in starter(all[i].0, all[i].1, all[i].2) } } }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private func starter(_ icon: String, _ q: String, _ sub: String) -> some View {
        Button { model.chat.send(q, model) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Round(icon, 40)
                Spacer(minLength: 12)
                Text(q).lq(15, .semi, .ink).multilineTextAlignment(.leading)
                Text(sub).lq(13, .regular, .mute)
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 148, maxHeight: .infinity, alignment: .leading).background(Color.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.press).accessibilityLabel(q)
    }
    private var offer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("خله يكتب لك وصفات ويجاوب على أي سؤال")).lq(17, .semi)
            Text(L("الأسئلة السريعة تشتغل من جوالك بدون نت. ومع مفتاحك من Gemini أو ChatGPT أو Claude أو غيرهم يكتب وصفات كاملة، وما نرسل له إلا اللي يخص سؤالك")).lq(14, .regular, .mute)
            HStack(spacing: 10) {
                Button(L("أضف مزودًا")) { path.append(.services) }.buttonStyle(Primary(height: 52))
                Button(L("ربط Claude")) { path.append(.advanced) }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 52))
            }
        }
        .card()
    }
    private var eatNow: some View {
        let l = model.left, list = Planner.suggestions(model.suited, remaining: l)
        return Card(L("وش آكل الحين؟")) {
            Text(list.isEmpty ? L("وصلت هدفك اليوم. إذا جعت خذ شي خفيف") : L("باقي لك \(model.energy(l.calories)) \(model.energyUnit) و\(Fmt.int(l.protein)) غ بروتين")).lq(14, .regular, .mute)
            ForEach(list) { recipeLine($0) }
        }
    }
    private func insight(_ i: Insight) -> some View {
        let c: Color = i.tone == .good ? .brand : i.tone == .warn ? .carbs : .water
        return HStack(alignment: .top, spacing: 14) {
            Round(i.tone == .good ? "check" : i.tone == .warn ? "target" : "info", 42, fill: c.opacity(0.15), tint: c)
            VStack(alignment: .leading, spacing: 3) { Text(i.title).lq(16, .semi, .ink); Text(i.body).lq(14, .regular, .mute) }
        }
        .card(16)
    }

    // MARK: The talk

    private var talk: some View {
        ForEach(model.chat.turns) { t in
            Group { if t.user { bubble(t) } else { answer(t) } }
                .transition(.scale(scale: 0.92, anchor: t.user ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
        }
    }
    private static func rich(_ t: String) -> AttributedString {
        let s = t.undotted.replacingOccurrences(of: #"(?m)^\s*[-*] "#, with: "• ", options: .regularExpression).replacingOccurrences(of: #"(?m)^#+ "#, with: "", options: .regularExpression)
        return (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
    private func bubble(_ t: ChatTurn) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if t.off { Icon("info", 18).padding(.top, 4) }
            Text(Self.rich(t.text)).font(.lq(16)).lineSpacing(5).textSelection(.enabled)
        }
        .foregroundStyle(t.user ? Color.onBrand : t.off ? .mute : .ink).padding(.horizontal, 18).padding(.vertical, 13)
        .background(t.user ? Color.brand : .card.opacity(t.off ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .frame(maxWidth: .infinity, alignment: t.user ? .trailing : .leading).padding(t.user ? .leading : .trailing, 40)
    }
    private func answer(_ t: ChatTurn) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            bubble(t)
            ForEach(t.made) { made($0, t) }
            if t.act != nil { action(t) }
            finds(t)
            source(t)
            if t.id == model.chat.turns.last?.id, !model.chat.busy { next(t) }
        }
    }
    @ViewBuilder private func finds(_ t: ChatTurn) -> some View {
        let recipes = t.recipes.compactMap { model.recipe($0) }
        if !recipes.isEmpty { VStack(spacing: 12) { ForEach(recipes) { recipeLine($0) } }.card(16) }
        if !t.foods.isEmpty { VStack(spacing: 12) { ForEach(t.foods) { foodLine($0) } }.card(16) }
    }
    /// Where an answer came from, and what it cost.
    @ViewBuilder private func source(_ t: ChatTurn) -> some View {
        if !t.off {
            let cost = t.tokens.map { L("\(Fmt.big(Double($0))) توكن") }, from = [t.ai, cost].compactMap { $0 }.joined(separator: L("، "))
            let src = Ask.allNotes.filter { t.notes.contains($0.id) }.map { tr($0.source) }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Icon(t.ai == nil ? "lightning" : "sparkle", 13)
                    Text(t.ai == nil ? L("من جوالك، بدون توكن") : from)
                }
                if !src.isEmpty { Text(L("المرجع: \(src.joined(separator: L("، ")))")) }
            }
            .font(.lq(12)).foregroundStyle(Color.mute).padding(.horizontal, 14)
        }
    }
    private func next(_ t: ChatTurn) -> some View {
        let key = model.ai.active, chat = model.chat
        return Flow(spacing: 8) {
            if t.off, !t.sure, key != nil { chip(L("سؤالي عن الأكل، أرسله")) { chat.send(t.q, model, how: .ask, again: true) } }
            if t.write { chip(L("اكتب لي وحدة جديدة"), "sparkle") { chat.send(t.q, model, how: .write(from: nil), again: true) } }
            if t.more, let key { chip(L("اسأل \(key.title) بتفصيل أكثر")) { chat.send(t.q, model, how: .ask, again: true) } }
            if !t.made.isEmpty, !t.made.contains(where: { model.keeps($0) }) { ForEach([L("خلها أخف"), L("خلها أسرع"), L("غير البروتين")], id: \.self) { q in chip(q) { chat.send(q, model) } } }
            if t.need, key == nil { chip(L("أضف مزودًا"), "sparkle") { path.append(.services) } }
        }
    }
    private func chip(_ t: String, _ icon: String? = nil, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { HStack(spacing: 7) { if let icon { Icon(icon, 15) }; Text(t).font(.lq(14, .medium)) }.foregroundStyle(Color.brand).padding(.horizontal, 16).frame(minHeight: 42).background(Color.brandSoft, in: Capsule()) }.buttonStyle(.press)
    }

    // MARK: What hangs under an answer

    private func line(_ art: Food, _ name: String, _ detail: String, open: @escaping () -> Void, add: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
                    Plate(art, 58)
                    VStack(alignment: .leading, spacing: 1) { Text(name).lq(15, .semi, .ink); Text(detail).lq(13, .regular, .mute) }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            Button(action: add) { Round("plus") }.buttonStyle(Press(scale: 0.86)).accessibilityLabel(L("سجّل \(name)"))
        }
    }
    private func recipeLine(_ c: CatalogRecipe) -> some View {
        let bits = ["\(model.energy(c.per.calories)) \(model.energyUnit)", L("بروتين \(Fmt.int(c.per.protein)) غ"), c.minutes > 0 ? L("\(c.minutes) د") : nil].compactMap { $0 }
        return line(c.recipe.asFood, tr(c.recipe.name), bits.joined(separator: L("، ")), open: { path.append(.recipe(c.id)) }, add: { eat = c })
    }
    private func foodLine(_ f: Food) -> some View {
        let p = Portion(food: f), n = p.nutrients
        return line(f, f.title, [p.amountText, "\(model.energy(n.calories)) \(model.energyUnit)", L("بروتين \(Fmt.num(n.protein, 1)) غ")].joined(separator: L("، ")), open: { food = p }, add: { food = p })
    }
    /// A recipe the AI wrote. It is only a proposal until the user has read it to the end.
    private func made(_ r: Recipe, _ t: ChatTurn) -> some View {
        let kept = model.keeps(r)
        return Button { path.append(kept ? .recipe(r.id) : .review(turn: t.id, recipe: r.id)) } label: { MadeCard(item: CatalogRecipe(own: r), kept: kept) }.buttonStyle(Press(scale: 0.975))
    }
    @ViewBuilder private func action(_ t: ChatTurn) -> some View {
        if let done = t.done {
            HStack(spacing: 8) { Icon("check", 17); Text(done).font(.lq(15, .semi)) }.foregroundStyle(Color.brand).padding(.horizontal, 16).padding(.vertical, 10).background(Color.brandSoft, in: Capsule()).transition(.scale.combined(with: .opacity))
        } else {
            switch t.act {
            case .log(let items): logCard(items, t)
            case .water(let ml): act("drop", L("سجّل")) { if (model.change { try $0.updateLog(Day.key()) { $0.waterMl += ml } }) { finish(t, L("انضاف \(Fmt.int(ml)) مل ماء")) } }
            case .weight(let kg): act("scales", L("سجّل")) { if (model.change { try $0.logMeasure(.weight, kg, day: Day.key()) }) { finish(t, L("انحفظ وزنك \(model.weight(kg))")) } }
            case .plan: act("calendar-blank", L("افتح الخطة")) { model.planTab = 1; animate { model.tab = .plan } }
            case nil: EmptyView()
            }
        }
    }
    private func finish(_ t: ChatTurn, _ said: String) { animate { model.chat.update(t.id) { $0.done = said } } }
    private func act(_ icon: String, _ title: String, _ run: @escaping () -> Void) -> some View { Button(action: run) { HStack(spacing: 8) { Icon(icon, 19); Text(title) } }.buttonStyle(.soft) }
    private func logCard(_ items: [Portion], _ t: ChatTurn) -> some View {
        VStack(spacing: 12) {
            ForEach(items) { p in
                HStack(spacing: 12) {
                    Plate(p.food, 44)
                    VStack(alignment: .leading, spacing: 0) { Text(p.food.title).lq(15, .semi, .ink); Text(p.amountText).lq(13, .regular, .mute) }
                    Spacer(minLength: 0)
                    Text(model.energy(p.nutrients.calories)).lq(15, .bold, .ink)
                }
            }
            Button { log = t } label: { HStack(spacing: 8) { Icon("note-pencil", 19); Text(L("راجع وسجّل")) } }.buttonStyle(.primary)
        }
        .card(16)
    }

    // MARK: The box

    private var askBar: some View {
        let off = model.chat.busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(alignment: .bottom, spacing: 8) {
            TextField(L("اسأل، أو اطلب وصفة"), text: $text, axis: .vertical).lineLimit(1...4).focused($typing).padding(.vertical, 17).padding(.leading, 20).accessibilityLabel(L("اسأل المدرب"))
            Button { typing = false; let q = text; text = ""; model.chat.send(q, model) } label: { Round("arrow-up", 44, fill: off ? .line : .brand, tint: off ? .mute : .onBrand) }.buttonStyle(.press).disabled(off).accessibilityLabel(L("إرسال")).padding(6)
        }
        .background { RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.card).shadow(color: .black.opacity(0.12), radius: 14, y: 6) }
    }
}
