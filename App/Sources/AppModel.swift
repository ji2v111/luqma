import SwiftUI
import LuqmaCore

/// Without a meal, the user picks one after confirming.
enum Sheet: Identifiable, Equatable {
    case logFood(meal: Int?), barcode(meal: Int?), voice(meal: Int?), mealScan(meal: Int?), productPhoto(meal: Int?, barcode: String), quickAdd(meal: Int?)
    case water, weight, exercise, fasting, glp1, sync, advanced
    var id: String { "\(self)" }
}

@MainActor @Observable
final class AppModel {
    let journal: Journal
    let foods: FoodDatabase
    let catalog: [CatalogRecipe]
    var day = Day.key()
    var sheet: Sheet?
    var alert: String?
    var toast: String?
    var layers = 0
    /// Pages pushed over a tab hide the floating bar.
    var covered = 0
    var tab = Tab.today
    /// 0 recipes, 1 plan, 2 groceries.
    var planTab = 0
    let chat = CoachChat()
    let cloud = Cloud()
    let ai = AIStore()
    let shared = SharedBook()
    @ObservationIgnored private(set) lazy var places = loadPlaces()
    @ObservationIgnored private(set) lazy var kitchenCounts = counted()
    private func counted() -> [String: Int] { (catalog + shared.list).reduce(into: [String: Int]()) { m, c in for k in c.kitchens { m[k, default: 0] += 1 } } }
    /// Recipes came from other people or left.
    func recount() { kitchenCounts = counted(); revision += 1 }
    /// What other people shared, without what the user already keeps.
    var sharedRecipes: [CatalogRecipe] { let l = shared.list; if l.isEmpty { return l }; let own = Set(myRecipes.map(\.id)); return l.filter { !own.contains($0.id) } }
    @ObservationIgnored private(set) lazy var ingredientNames = Set(catalog.flatMap { $0.recipe.ingredients.map(\.food.name) })
    @ObservationIgnored private(set) lazy var askIndex = AskIndex(foods)
    @ObservationIgnored private var suits: (out: [String], list: [CatalogRecipe]) = ([], [])
    @ObservationIgnored private(set) lazy var recipeWords = loadRecipeWords()
    private(set) var revision = 0

    init() throws {
        let dir = URL.applicationSupportDirectory
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        journal = try Journal(store: Store(path: dir.appending(path: "luqma.sqlite").path(percentEncoded: false)))
        guard let db = Bundle.main.path(forResource: "foods", ofType: "sqlite") else { throw CocoaError(.fileNoSuchFile) }
        foods = try FoodDatabase(path: db)
        catalog = Catalog.load(foods, book: Prefs.recipeBook)
        cloud.start(self); shared.start(self)
    }

    /// Reading through here makes the view refresh after any change.
    func read<T>(_ fallback: T, _ f: (Journal) throws -> T) -> T {
        _ = revision
        do { return try f(journal) } catch { return fallback }
    }
    @discardableResult
    func change(_ done: String? = nil, _ f: (Journal) throws -> Void) -> Bool {
        do {
            try f(journal); revision += 1; cloud.changed()
            if let done { show(done) }
            return true
        } catch {
            alert = sentences(L("ما قدرنا نحفظ التغيير"), error.localizedDescription)
            return false
        }
    }
    /// Records came from the server: read them again without queueing them back.
    func pulled() { try? journal.reload(); revision += 1 }
    /// Puts back what was just taken out, while its message is up.
    @ObservationIgnored private(set) var undo: (() -> Void)?
    @ObservationIgnored private var shown = 0
    func show(_ text: String, undo: (() -> Void)? = nil) {
        toast = text; self.undo = undo; shown += 1
        let mine = shown, wait = undo == nil ? max(2, Double(text.count) * 0.06) : 5
        Task { try? await Task.sleep(for: .seconds(wait)); if shown == mine { toast = nil } }
    }
    /// Deletes records and offers to bring them back.
    func remove<T: Record>(_ list: [T], _ text: String) {
        guard change(nil, { j in for x in list { try j.store.delete(x) } }) else { return }
        show(text, undo: { [weak self] in self?.toast = nil; self?.change { try $0.store.save(all: list) } })
    }

    var settings: AppSettings { _ = revision; return journal.settings }
    var profile: Profile { _ = revision; return journal.profile }
    var isSetUp: Bool { _ = revision; return journal.isSetUp }
    func set(_ f: (inout AppSettings) -> Void) { change { j in var s = j.settings; f(&s); try j.update(settings: s) } }

    /// The user's own recipes, in the shape of the built-in ones, the newest first.
    var myRecipes: [CatalogRecipe] { read([Recipe]()) { try $0.store.all(Recipe.self) }.map(CatalogRecipe.init(own:)).reversed() }
    /// The built-in recipes without what the user leaves out of their food.
    var suited: [CatalogRecipe] {
        let out = PlanChoices.load().out; if out.isEmpty { return catalog }
        if suits.out != out { let no = PlanRules.banned(out, in: ingredientNames); suits = (out, catalog.filter { c in !c.recipe.ingredients.contains { no.contains($0.food.name) } }) }
        return suits.list
    }
    /// What is left of today, for suggestions.
    var left: Nutrients { let s = summary(Day.key()); return Nutrients(calories: s.remaining, protein: max(0, s.goal.target.protein - s.food.protein)) }

    func summary(_ d: String? = nil) -> DaySummary {
        let d = d ?? day
        return read(DaySummary(day: d, goal: journal.goal(on: d), entries: [], exercises: [], log: DayLog(day: d), stepCalories: 0, food: Nutrients(), exerciseCalories: 0)) { try $0.summary(d) }
    }
    func mealName(_ i: Int) -> String { settings.mealNames.indices.contains(i) ? tr(settings.mealNames[i]) : L("وجبة \(i + 1)") }
    /// The meal that usually matches the time of day.
    var mealNow: Int {
        let h = Calendar.current.component(.hour, from: Date())
        let i = h < 11 ? 0 : h < 16 ? 1 : h < 18 ? 3 : 2
        return min(i, settings.mealNames.count - 1)
    }

    func log(_ portions: [Portion], meal: Int, at: Date = Date()) {
        let d = day
        change(L("انضاف إلى \(mealName(meal))")) { try $0.add(portions, day: d, meal: meal, at: at) }
    }

    /// Once a week the goal follows the user's own diary; say so when it moved enough to notice.
    func retune() {
        guard journal.isSetUp, settings.tuning?.day != Day.add(Day.key(), 1 - Day.weekday(Day.key())) else { return }
        var by = 0.0
        change { by = try $0.retune() }
        if abs(by) >= 30 { show(by > 0 ? L("زاد هدفك \(Fmt.int(by)) سعرة حسب سجلك") : L("نقص هدفك \(Fmt.int(-by)) سعرة حسب سجلك")) }
    }

    // MARK: units
    var energyUnit: String { settings.useKilojoules ? L("ك.جول") : L("سعرة") }
    func energy(_ kcal: Double) -> String { Fmt.big(settings.useKilojoules ? kcal * 4.184 : kcal) }
    var weightUnit: String { settings.usePounds ? L("رطل") : L("كغ") }
    func weightValue(_ kg: Double) -> Double { settings.usePounds ? kg * 2.20462 : kg }
    func kilograms(_ v: Double) -> Double { settings.usePounds ? v / 2.20462 : v }
    func weight(_ kg: Double, _ places: Int = 1) -> String { "\(Fmt.num(weightValue(kg), places)) \(weightUnit)" }

    // MARK: photos
    nonisolated static var photoFolder: URL { URL.applicationSupportDirectory.appending(path: "photos") }
    func savePhoto(_ image: UIImage) -> String? {
        let max: CGFloat = 1600, k = min(1, max / Swift.max(image.size.width, image.size.height))
        guard let data = image.resized(k).jpegData(compressionQuality: 0.8) else { return nil }
        let name = newID() + ".jpg"
        do {
            try FileManager.default.createDirectory(at: Self.photoFolder, withIntermediateDirectories: true)
            try data.write(to: Self.photoFolder.appending(path: name), options: [.atomic, .completeFileProtection])
            return name
        } catch { alert = L("ما قدرنا نحفظ الصورة"); return nil }
    }

    // MARK: the user's own copy

    /// One file that this app opens again, here or on the web.
    func backup() throws -> Data {
        let names = try journal.store.all(BodyMeasure.self).compactMap(\.photo)
        return try journal.store.backup(photos: Dictionary(names.compactMap { n in (try? Data(contentsOf: Self.photoFolder.appending(path: n))).map { (n, $0) } }, uniquingKeysWith: { a, _ in a }))
    }
    @discardableResult func restore(_ d: Data) -> Bool {
        do {
            let photos = try journal.store.restore(d)
            try journal.reload(); revision += 1
            try? FileManager.default.removeItem(at: Self.photoFolder)
            try FileManager.default.createDirectory(at: Self.photoFolder, withIntermediateDirectories: true)
            for (n, p) in photos where !n.isEmpty && !n.contains("/") && !n.hasPrefix(".") { try p.write(to: Self.photoFolder.appending(path: n), options: [.atomic, .completeFileProtection]) }
            Reminders.schedule(settings.reminders); cloud.changed(); show(L("رجعت بياناتك"))
            return true
        } catch { alert = error is Store.NotBackup ? L("هذا الملف مو نسخة من لقمة") : sentences(L("ما قدرنا نرجّع كل النسخة"), error.localizedDescription); return false }
    }
    /// Leaves nothing of the user's on this phone.
    func eraseEverything() async {
        let told = await cloud.wipe()
        let fm = FileManager.default
        for u in [Self.photoFolder] + ((try? fm.contentsOfDirectory(at: .temporaryDirectory, includingPropertiesForKeys: nil)) ?? []) { try? fm.removeItem(at: u) }
        ai.clear(); chat.clear(); shared.wipe(); URLCache.shared.removeAllCachedResponses()
        Reminders.schedule([]); Reminders.fast(endsAt: nil)
        let d = UserDefaults.standard
        for k in d.dictionaryRepresentation().keys where ["planOptions", "planVeg", "planQuick", "groceriesDone", "voiceLocale", "device", "wall"].contains(k) { d.removeObject(forKey: k) }
        do { try journal.store.wipe(); try journal.reload() } catch { alert = sentences(L("ما قدرنا نحذف كل شي"), error.localizedDescription); return }
        sheet = nil; day = Day.key(); revision += 1
        if !told { alert = L("انفصل الجوال، بس ما وصلنا للسيرفر عشان نمسح. ينمسح لحاله بعد أسبوع") }
    }
    func photo(_ name: String) -> UIImage? { UIImage(contentsOfFile: Self.photoFolder.appending(path: name).path(percentEncoded: false)) }
}

extension UIImage {
    func resized(_ k: CGFloat) -> UIImage {
        let s = CGSize(width: size.width * k, height: size.height * k)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: s, format: f).image { _ in draw(in: CGRect(origin: .zero, size: s)) }
    }
}
