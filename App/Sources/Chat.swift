import SwiftUI
import LuqmaCore

/// One line of the talk with the coach, with what hangs under it.
struct ChatTurn: Codable, Identifiable {
    enum Act: Codable { case log([Portion]), water(Double), weight(Double), plan }
    var id = newID()
    var user: Bool, text: String
    /// The question that an answer belongs to.
    var q = ""
    /// Not about food, so nothing was sent; `sure` when it is plainly another subject.
    var off = false, sure = false
    var ai: String?, tokens: Int?
    var notes: [String] = [], recipes: [String] = [], foods: [Food] = [], made: [Recipe] = []
    var act: Act?, done: String?
    /// What may be offered next: a new recipe, a longer answer, a service to add.
    var write = false, more = false, need = false
}

/// The talk with the coach. The app answers what it can by itself; the user's AI service gets only the rest.
@MainActor @Observable
final class CoachChat {
    private(set) var turns: [ChatTurn] = []
    private(set) var busy = false
    var error: AIFailure?
    /// Text to put in the box, from a button elsewhere.
    var draft: String?
    @ObservationIgnored private var retrying: (q: String, how: Ask.Step?)?
    @ObservationIgnored private var run = 0

    init() { turns = UserDefaults.standard.data(forKey: "chat").flatMap { try? JSONDecoder().decode([ChatTurn].self, from: $0) } ?? [] }
    #if DEBUG
    func seed(_ l: [ChatTurn]) { turns = l }
    #endif
    func clear() { run += 1; turns = []; busy = false; error = nil; keep() }
    private func keep() {
        turns = Array(turns.suffix(40))
        if turns.isEmpty { UserDefaults.standard.removeObject(forKey: "chat") } else if let d = try? JSONEncoder().encode(turns) { UserDefaults.standard.set(d, forKey: "chat") }
    }
    func offer(_ r: Recipe) {
        var t = ChatTurn(user: false, text: L("وش تبغى أغير في \(r.name)؟")); t.made = [r]
        turns.append(t); keep()
    }
    func update(_ id: String, _ f: (inout ChatTurn) -> Void) { if let i = turns.firstIndex(where: { $0.id == id }) { f(&turns[i]); keep() } }

    /// The questions and answers that a new question may lean on.
    private var past: [AI.Turn] {
        var out: [AI.Turn] = [], asked: String?
        for t in turns {
            if t.user { asked = t.text } else if let q = asked, !t.off, !t.text.isEmpty { out += [(true, q), (false, t.text)]; asked = nil }
        }
        return Array(out.suffix(Ask.turns))
    }

    /// `how` skips the choice of what to do; `again` answers a question that is already there.
    func send(_ text: String, _ model: AppModel, how: Ask.Step? = nil, again: Bool = false) {
        let q = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Ask.limit))
        guard !q.isEmpty, !busy else { return }
        let key = model.ai.active, env = model.askEnv(), past = self.past
        if again, turns.last?.user == false { turns.removeLast() }
        let last = turns.last { !$0.user }, going = last.map { !$0.off } ?? false
        let before = !going ? [] : last!.made.isEmpty ? last!.recipes.compactMap { id in env.catalog.first { $0.id == id } } : last!.made.map(CatalogRecipe.init(own:))
        run += 1; let mine = run
        animate { if !again { turns.append(ChatTurn(user: true, text: q)) }; busy = true; error = nil }
        Task {
            let step = how ?? Ask.plan(q, env, before: before, going: going)
            do {
                var t = try await answer(step, q, env, key, past, model)
                guard mine == run else { return }
                t.q = q
                animate { turns.append(t); busy = false }
                keep()
            } catch {
                guard mine == run else { return }
                animate {
                    if turns.last?.user == true { turns.removeLast() }
                    busy = false; draft = q; retrying = (q, how)
                    if let key, !(error is CancellationError) { self.error = AIFailure(any: error, key) }
                }
                keep()
            }
        }
    }
    func retry(_ model: AppModel) { if let r = retrying { draft = ""; send(r.q, model, how: r.how) } }

    private func answer(_ step: Ask.Step, _ q: String, _ env: AskEnv, _ key: AIAccount?, _ past: [AI.Turn], _ model: AppModel) async throws -> ChatTurn {
        func say(_ t: String) -> ChatTurn { ChatTurn(user: false, text: t) }
        func ids(_ l: [CatalogRecipe], _ n: Int = 4) -> [String] { l.prefix(n).map(\.id) }
        var t = say("")
        switch step {
        case .ask where key != nil, .write where key != nil: break
        default: if Motion.on { try? await Task.sleep(for: .milliseconds(420)) }
        }
        switch step {
        case .say(let s): t.text = s
        case .off(let sure):
            t = say(sure ? L("هذا خارج شغلي، أنا مدرب أكل وصحة. ما أرسلت سؤالك لأحد، فما انحسب عليك شي") : L("ما فهمت علاقته بالأكل، فما أرسلته عشان ما ينحسب عليك"))
            t.off = true; t.sure = sure
        case .left:
            t = say(env.left.calories > 0 ? L("باقي لك اليوم \(model.energy(env.left.calories)) \(model.energyUnit) و\(Fmt.int(env.left.protein)) غ بروتين") : L("وصلت هدفك اليوم. إذا جعت خذ شي خفيف"))
            t.recipes = ids(Planner.suggestions(env.catalog, remaining: env.left))
        case .food(let l):
            t = say(l.map { f in let p = Portion(food: f); return L("\(f.title): \(model.energy(p.nutrients.calories)) \(model.energyUnit) في \(p.amountText)") }.joined(separator: "\n"))
            t.foods = l; t.more = true
        case .recipes(let l): t = say(L("عندنا أصلًا وصفات بهذا الاسم. إذا مو اللي تبيها أكتب لك وحدة جديدة")); t.recipes = ids(l); t.write = true
        case .log(let l): t = say(L("راجع الكميات وأسجلها لك")); t.act = .log(l)
        case .water(let ml): t = say(L("أسجل \(Fmt.int(ml)) مل ماء؟")); t.act = .water(ml)
        case .weight(let kg): t = say(L("أسجل وزنك اليوم \(model.weight(kg))؟")); t.act = .weight(kg)
        case .plan: t = say(L("اختر وجباتك ومطابخك وأوزعها على أيامك حسب هدفك")); t.act = .plan
        case .write(let from):
            guard let key else {
                t = say(L("هذي الوصفة ما هي عندنا. أضف مزودًا ويكتبها لك كاملة بالمقادير والأوقات، وتراجعها قبل ما تنضاف"))
                t.recipes = ids(Ask.recipes(q, env)); t.need = true; return t
            }
            let r = try await AIStore.send(key, AI.recipe(key, q, env, from: from)), got = try AI.recipes(key, r.data, status: r.status, after: r.after, env)
            t = say(got.text.isEmpty ? L("هذي وصفتك، راجعها قبل ما تضيفها") : got.text)
            t.made = got.made; if t.made.count == 1, let old = from?.recipe, model.keeps(old) { t.made[0].was = old.id }
            t.ai = key.title; t.tokens = AI.tokens(r.data)
        case .ask:
            let f = try Ask.facts(q, env), found = f.found
            guard let key else {
                t.need = true
                if found.notes.isEmpty, found.recipes.isEmpty, found.foods.isEmpty { t.text = L("ما عندي جواب جاهز لهذا السؤال. أضف مزودًا وأجاوبك من يومياتك"); return t }
                t.text = found.notes.first.map { tr($0.text) } ?? (found.recipes.isEmpty ? L("هذي قيمه من بيانات التطبيق") : L("هذي أقرب شي عندنا لطلبك"))
                t.notes = found.notes.prefix(1).map(\.id); t.recipes = ids(found.recipes, found.notes.isEmpty ? 4 : 2); t.foods = found.recipes.isEmpty ? Array(found.foods.prefix(2)) : []
                return t
            }
            let r = try await AIStore.send(key, AI.coach(key, facts: f.text, turns: past + [(true, q)]))
            let c = Ask.cite(try AI.text(key, r.data, status: r.status, after: r.after), found)
            t = say(c.text); t.ai = key.title; t.tokens = AI.tokens(r.data)
            t.notes = c.found.notes.map(\.id); t.recipes = ids(c.found.recipes); t.foods = c.found.foods
        }
        return t
    }
}

extension AppModel {
    /// What the coach may look at: the app's foods and recipes, the user's day, and what they do not eat.
    func askEnv() -> AskEnv {
        let o = PlanChoices.load(), no = PlanRules.banned(o.out, in: ingredientNames), own = myRecipes.filter { c in no.isEmpty || !c.recipe.ingredients.contains { no.contains($0.food.name) } }
        return AskEnv(db: foods, catalog: own + suited + sharedRecipes.filter { c in no.isEmpty || !c.recipe.ingredients.contains { no.contains($0.food.name) } }, journal: journal, left: left, out: o.out, mine: read([CustomFood]()) { try $0.store.all(CustomFood.self) }.map(\.food), kitchens: o.kitchens, index: askIndex)
    }
    /// A saved recipe of the coach changes only by asking for it: the new one takes its place when it is added.
    func tweak(_ r: Recipe) { chat.offer(r); askCoach(L("خلها "), type: true) }
    /// Adds a recipe the user has read, and shares it when it is the coach's own.
    func keep(_ r: Recipe) -> Bool {
        let ok = change(L("انضافت لوصفاتك")) { j in try j.store.save(r); if let id = r.was, let old = try j.store.get(Recipe.self, id) { try j.store.delete(old) } }
        if ok { shared.add(r) }
        return ok
    }
    /// Opens the chat from anywhere, with a question to send or to finish typing.
    func askCoach(_ q: String, type: Bool = false) {
        tab = .coach
        if type { chat.draft = q } else { chat.send(q, self) }
    }
    func recipe(_ id: String) -> CatalogRecipe? { catalog.first { $0.id == id } ?? myRecipes.first { $0.id == id } ?? shared.list.first { $0.id == id } }
    func keeps(_ r: Recipe) -> Bool { read(false) { try $0.store.get(Recipe.self, r.id) != nil } }
}
