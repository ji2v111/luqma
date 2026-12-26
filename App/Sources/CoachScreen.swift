import SwiftUI
import LuqmaCore

/// The coach's orb: slow turning colours that quicken while it is thinking.
struct CoachOrb: View {
    var size: CGFloat, busy: Bool
    @State private var turn = false
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors: [Color(hex: 0x0C5B45), Color(hex: 0x6FD3A6), Color(hex: 0xFFD36E), Color(hex: 0xF58F6C), Color(hex: 0x0C5B45)], center: .center)).rotationEffect(.degrees(turn ? 360 : 0)).blur(radius: size * 0.1)
            Circle().fill(RadialGradient(colors: [.white.opacity(0.75), .white.opacity(0)], center: UnitPoint(x: 0.34, y: 0.26), startRadius: 0, endRadius: size * 0.42))
            Icon("sparkle", size * 0.34).foregroundStyle(.white)
        }
        .frame(width: size, height: size).clipShape(Circle()).shadow(color: Color(hex: 0x0C5B45).opacity(0.3), radius: 20, y: 10).scaleEffect(busy ? 1.07 : 1).accessibilityHidden(true)
        .onAppear { if Motion.on { withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { turn = true } } }
        .animation(Motion.on ? (busy ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default) : nil, value: busy)
    }
}

struct CoachView: View {
    @Environment(AppModel.self) private var model
    @State private var turns: [(user: Bool, text: String)] = []
    @State private var text = ""
    @State private var busy = false
    @State private var error: AIFailure?
    @State private var eat: CatalogRecipe?
    @FocusState private var typing: Bool
    var body: some View {
        let key = model.ai.active
        NavigationStack {
            ScrollViewReader { proxy in
                SkyScroll(kind: .coach) {
                    VStack(alignment: .leading, spacing: 14) {
                        TabTitle(L("المدرب"), L("يحلل يومياتك في جوالك"))
                        if turns.isEmpty {
                            VStack(spacing: 14) { CoachOrb(size: 104, busy: busy); Text(headline).lq(26, .bold).multilineTextAlignment(.center) }.frame(maxWidth: .infinity).padding(.vertical, 10).rise()
                            eatNow.rise(1)
                            Heading(L("تحليل أسبوعك"))
                            ForEach(Array(model.read([Insight]()) { try Coach.week($0) }.enumerated()), id: \.element.id) { i, x in insight(x).rise(2 + i) }
                        }
                        ForEach(turns.indices, id: \.self) { i in
                            let t = turns[i]
                            Text((try? AttributedString(markdown: t.text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(t.text)).font(.lq(16)).lineSpacing(5).textSelection(.enabled)
                                .foregroundStyle(t.user ? Color.onBrand : .ink).padding(.horizontal, 18).padding(.vertical, 13)
                                .background(t.user ? Color.brand : .card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .frame(maxWidth: .infinity, alignment: t.user ? .trailing : .leading).padding(t.user ? .leading : .trailing, 40).id(i)
                                .transition(.scale(scale: 0.9, anchor: t.user ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
                        }
                        if busy { CoachOrb(size: 46, busy: true).id("busy").transition(.scale.combined(with: .opacity)) }
                        if let error, let key { AINotice(e: error, account: key) { Task { await ask(key) } } }
                        if key != nil, turns.isEmpty { ideas(key!) }
                        if !turns.isEmpty { Button(L("محادثة جديدة")) { animate { turns = []; error = nil } }.buttonStyle(Pill()) }
                        if key == nil { offer }
                    }
                    .padding(.top, 6).padding(.bottom, key == nil ? 116 : 190)
                }
                .onChange(of: turns.count) { _, n in animate { proxy.scrollTo(n - 1, anchor: .center) } }
            }
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .bottom) { if let key { askBar(key).padding(.horizontal, 18).padding(.bottom, typing ? 10 : 92) } }
            .animation(Motion.on ? Motion.spring : nil, value: typing)
            .popup(item: $eat) { EatSheet(item: $0).feedback() }
        }
    }
    private var headline: String {
        let s = model.summary(Day.key()), name = model.profile.name
        if s.entries.isEmpty { return L("يا \(name)، يومك لسه ما بدأ") }
        return s.remaining < 0 ? L("يا \(name)، وصلت هدفك اليوم") : L("يا \(name)، باقي لك \(model.energy(s.remaining)) \(model.energyUnit)")
    }
    private func insight(_ i: Insight) -> some View {
        let c: Color = i.tone == .good ? .brand : i.tone == .warn ? .carbs : .water
        return HStack(alignment: .top, spacing: 14) {
            Round(i.tone == .good ? "check" : i.tone == .warn ? "target" : "info", 42, fill: c.opacity(0.15), tint: c)
            VStack(alignment: .leading, spacing: 3) { Text(i.title).lq(16, .semi, .ink); Text(i.body).lq(14, .regular, .mute) }
        }
        .card(16)
    }
    private var eatNow: some View {
        let s = model.summary(Day.key()), protein = max(0, s.goal.target.protein - s.food.protein)
        let list = Planner.suggestions(model.catalog, remaining: Nutrients(calories: s.remaining, protein: protein))
        return Card(L("وش آكل الحين؟")) {
            Text(list.isEmpty ? L("وصلت هدفك اليوم. إذا جعت خذ شي خفيف.") : L("باقي لك \(model.energy(s.remaining)) \(model.energyUnit) و\(Fmt.int(protein)) غ بروتين.")).lq(14, .regular, .mute)
            ForEach(list) { c in
                HStack(spacing: 12) {
                    NavigationLink { RecipeDetail(item: c).covers() } label: {
                        HStack(spacing: 12) {
                            Plate(c.recipe.asFood, 58)
                            VStack(alignment: .leading, spacing: 1) { Text(tr(c.recipe.name)).lq(15, .semi, .ink).multilineTextAlignment(.leading); Text("\(model.energy(c.recipe.perServing.calories)) \(model.energyUnit)" + L("، ") + L("بروتين \(Fmt.int(c.recipe.perServing.protein)) غ")).lq(13, .regular, .mute) }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press)
                    Button { eat = c } label: { Round("plus") }.buttonStyle(Press(scale: 0.86)).accessibilityLabel(L("سجّل \(tr(c.recipe.name))"))
                }
            }
        }
    }
    private func ideas(_ key: AIAccount) -> some View {
        let q = [L("كيف أزيد البروتين؟"), L("وش أتعشى الليلة؟"), L("ليش وزني ثابت؟"), L("سناك أقل من 150 سعرة")]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) { ForEach(q, id: \.self) { x in Button { text = x; Task { await ask(key) } } label: { Text(x).lq(14, .medium, .brand).padding(.horizontal, 16).frame(minHeight: 42).background(Color.brandSoft, in: Capsule()) }.buttonStyle(.press) } }
        }
        .scrollClipDisabled()
    }
    private var offer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("تبي تسأله أي شي؟")).lq(17, .semi)
            Text(L("التحليل والاقتراحات فوق تشتغل بدون إنترنت. للسؤال الحر أضف مفتاحك من ChatGPT أو Gemini أو Claude أو غيرهم، أو اربط Claude بيومياتك.")).lq(14, .regular, .mute)
            HStack(spacing: 10) {
                NavigationLink { AIView().covers() } label: { Text(L("أضف مزودًا")) }.buttonStyle(Primary(height: 52))
                NavigationLink { AdvancedView().covers() } label: { Text(L("ربط Claude")) }.buttonStyle(Primary(fill: .brandSoft, text: .brand, height: 52))
            }
        }
        .card()
    }
    private func askBar(_ key: AIAccount) -> some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        return HStack(alignment: .bottom, spacing: 8) {
            TextField(L("اسأل \(key.title)"), text: $text, axis: .vertical).lineLimit(1...4).focused($typing).padding(.vertical, 17).padding(.leading, 20)
            Button { Task { await ask(key) } } label: { Round("arrow-up", 44, fill: empty || busy ? .line : .brand, tint: empty || busy ? .mute : .onBrand) }.buttonStyle(.press).disabled(busy || empty).accessibilityLabel(L("إرسال")).padding(6)
        }
        .background { RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.card).shadow(color: .black.opacity(0.12), radius: 14, y: 6) }
    }
    private func ask(_ key: AIAccount) async {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !busy else { return }
        typing = false
        animate { turns.append((true, q)); text = ""; busy = true; error = nil }
        defer { animate { busy = false } }
        do {
            let r = try await AIStore.send(key, AI.coach(key, context: Coach.context(model.journal), turns: turns))
            let answer = try AI.text(key, r.data, status: r.status, after: r.after)
            animate { turns.append((false, answer)) }
        } catch {
            turns.removeLast(); text = q
            if !(error is CancellationError) { self.error = AIFailure(any: error, key) }
        }
    }
}
