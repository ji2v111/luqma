import SwiftUI
import LuqmaCore

/// Recipes that people share with each other. What the coach wrote for one person, once they read and added it, goes to the
/// public site without their name or anything from their diary; what others added comes back once a day and stays on the phone.
@MainActor @Observable
final class SharedBook {
    private(set) var list: [CatalogRecipe] = []
    private(set) var gives: Bool
    private(set) var takes: Bool

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private var raw: [SharedRecipe] = []
    @ObservationIgnored private var busy = false
    private let store = UserDefaults.standard
    private static let site = "https://luqma-71e.pages.dev/api/recipes"
    private static let file = URL.applicationSupportDirectory.appending(path: "shared.json")
    private static let day = 86400.0
    /// The names of everything kept in the settings, for erasing.
    static let keys = ["give", "take", "giving", "giver", "giveAfter", "sharedAt", "sharedNext", "sharedOff"]

    init() { gives = store.object(forKey: "give") as? Bool ?? true; takes = store.object(forKey: "take") as? Bool ?? true }

    func start(_ m: AppModel) {
        model = m
        #if DEBUG
        // The screenshots must be the same every time, and tests must not write to the real book.
        if ProcessInfo.processInfo.arguments.contains(where: { ["-demo", "-empty"].contains($0) }) { return }
        #endif
        raw = (try? JSONDecoder().decode([SharedRecipe].self, from: Data(contentsOf: Self.file))) ?? []
        show(); live = true; run()
    }
    @ObservationIgnored private var live = false

    /// In the language of the app, the newest first, without what the user hid.
    func show() {
        guard let model else { return }
        let lang = Lang.isEnglish ? "en" : "ar", gone = Set(store.stringArray(forKey: "sharedOff") ?? [])
        list = raw.filter { ($0.lang ?? "ar") == lang && !gone.contains($0.id) }.reversed().map { var c = CatalogRecipe(own: $0.recipe(model.foods)); c.mine = false; return c }
        model.recount()
    }
    private func keep(_ l: [SharedRecipe]) { raw = l; try? JSONEncoder().encode(l).write(to: Self.file, options: .atomic); show() }
    func give(_ on: Bool) { gives = on; store.set(on, forKey: "give"); if !on { store.removeObject(forKey: "giving") } }
    func take(_ on: Bool) {
        takes = on; store.set(on, forKey: "take")
        store.removeObject(forKey: "sharedAt"); store.removeObject(forKey: "sharedNext")
        if takes { run() } else { keep([]) }
    }
    func wipe() { for k in Self.keys { store.removeObject(forKey: k) }; gives = true; takes = true; keep([]) }

    /// Hands in what waits, then asks for news when the last time is a day ago. Quiet when there is no internet.
    func run() {
        guard live, !busy, model?.cloud.online == true else { return }
        busy = true
        Task { defer { busy = false }; do { try await send(); try await fetch() } catch {} }
    }
    func add(_ r: Recipe) {
        guard gives, r.by == Ask.chat, r.from != SharedRecipe.mark else { return }
        let l = store.stringArray(forKey: "giving") ?? []; if !l.contains(r.id) { store.set(l + [r.id], forKey: "giving") }
        run()
    }
    private func ask(_ path: String, _ body: Data? = nil) async throws -> (Data, Int) {
        guard let u = URL(string: Self.site + path) else { throw URLError(.badURL) }
        var q = URLRequest(url: u, timeoutInterval: 20)
        if let body { q.httpMethod = "POST"; q.httpBody = body; q.setValue("application/json", forHTTPHeaderField: "content-type") }
        let (d, r) = try await URLSession.shared.data(for: q)
        return (d, (r as? HTTPURLResponse)?.statusCode ?? 0)
    }
    private struct Gift: Encodable { var device: String, recipe: SharedRecipe }
    private func send() async throws {
        // A name for this phone made for this alone, so it cannot be tied to the user's own server.
        let device = store.string(forKey: "giver") ?? newID(); store.set(device, forKey: "giver")
        guard store.double(forKey: "giveAfter") < Date().timeIntervalSince1970 else { return }
        for id in store.stringArray(forKey: "giving") ?? [] {
            if gives, let r = model?.recipe(id)?.recipe {
                let (_, status) = try await ask("", JSONEncoder().encode(Gift(device: device, recipe: SharedRecipe(r))))
                if status == 429 { store.set(Date().timeIntervalSince1970 + Self.day / 2, forKey: "giveAfter"); return }   // enough for today; it goes tomorrow
                if status >= 500 || status == 0 { return }
            }
            store.set((store.stringArray(forKey: "giving") ?? []).filter { $0 != id }, forKey: "giving")
        }
    }
    private func fetch() async throws {
        guard takes, Date().timeIntervalSince1970 - store.double(forKey: "sharedAt") > Self.day * 0.9 else { return }
        var next = store.integer(forKey: "sharedNext"), l = raw, more = true
        while more {
            let (d, status) = try await ask("?after=\(next)")
            guard status == 200 else { return }
            let n = try JSONDecoder().decode(SharedNews.self, from: d)
            l = n.added(to: l); more = n.more && n.next > next; next = n.next
        }
        guard takes else { return }   // turned off while it was on its way
        keep(l); store.set(next, forKey: "sharedNext"); store.set(Date().timeIntervalSince1970, forKey: "sharedAt")
    }
    /// Hides it here at once, and tells the site.
    func report(_ id: String) {
        store.set(Array(((store.stringArray(forKey: "sharedOff") ?? []) + [id]).suffix(300)), forKey: "sharedOff"); show()
        if live { Task { _ = try? await ask("/\(id)/report", Data("{}".utf8)) } }
    }
}

extension CatalogRecipe {
    /// Written for someone else; not the user's own until they add it.
    var fromPeople: Bool { !mine && recipe.from == SharedRecipe.mark }
}
