import SwiftUI
import LuqmaCore

enum Sheet: Identifiable, Equatable {
    case logFood(meal: Int), barcode(meal: Int), voice(meal: Int), mealScan(meal: Int), productPhoto(meal: Int, barcode: String), quickAdd(meal: Int)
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
    let cloud = Cloud()
    private(set) var revision = 0

    init() throws {
        let dir = URL.applicationSupportDirectory
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        journal = try Journal(store: Store(path: dir.appending(path: "luqma.sqlite").path(percentEncoded: false)))
        guard let db = Bundle.main.path(forResource: "foods", ofType: "sqlite") else { throw CocoaError(.fileNoSuchFile) }
        foods = try FoodDatabase(path: db)
        catalog = Catalog.load(foods)
        cloud.start(self)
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
            alert = L("ما قدرنا نحفظ التغيير.") + " " + error.localizedDescription
            return false
        }
    }
    /// Records came from the server: read them again without queueing them back.
    func pulled() { try? journal.reload(); revision += 1 }
    func show(_ text: String) {
        toast = text
        Task { try? await Task.sleep(for: .seconds(2)); if toast == text { toast = nil } }
    }

    var settings: AppSettings { _ = revision; return journal.settings }
    var profile: Profile { _ = revision; return journal.profile }
    var isSetUp: Bool { _ = revision; return journal.isSetUp }
    func set(_ f: (inout AppSettings) -> Void) { change { j in var s = j.settings; f(&s); try j.update(settings: s) } }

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
        } catch { alert = L("ما قدرنا نحفظ الصورة."); return nil }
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
