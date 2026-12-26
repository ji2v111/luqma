import AppIntents
import CoreMotion
import Security
import UserNotifications
import LuqmaCore

/// "key" is the user's own Claude key and only ever goes to api.anthropic.com. "sync" is the link to their server.
enum Keychain {
    private static func base(_ a: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "luqma.claude", kSecAttrAccount: a] }
    static func get(_ account: String = "key") -> String? {
        var out: AnyObject?
        guard SecItemCopyMatching(base(account).merging([kSecReturnData: true]) { $1 } as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    @discardableResult static func set(_ v: String?, _ account: String = "key") -> Bool {
        SecItemDelete(base(account) as CFDictionary)
        guard let v, !v.isEmpty else { return true }
        return SecItemAdd(base(account).merging([kSecValueData: Data(v.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 } as CFDictionary, nil) == errSecSuccess
    }
}

/// "Log steps" in the Shortcuts app. Reading Health directly needs an entitlement that AltStore drops when it signs the app,
/// and a Shortcut may read Health for us: it adds up today's steps, the watch's too, and hands them over, even with the app closed.
struct LogStepsIntent: AppIntent {
    static let title: LocalizedStringResource = "تسجيل الخطوات"
    static let description = IntentDescription("يحط خطوات اليوم في يومياتك.")
    @Parameter(title: "عدد الخطوات") var steps: Double
    static var parameterSummary: some ParameterSummary { Summary("سجّل \(\.$steps) خطوة اليوم") }
    @MainActor func perform() async throws -> some IntentResult {
        guard let m = AppModel.current, m.isSetUp, (0...200_000).contains(steps) else { throw $steps.needsValueError() }
        let n = Int(steps.rounded()), d = Day.key()
        m.change { try $0.updateLog(d) { $0.steps = n } }
        return .result()
    }
}

/// Steps from the iPhone's motion chip, the same count Health shows for the phone itself. It needs no entitlement.
@MainActor
final class Steps {
    static let shared = Steps()
    private let pedometer = CMPedometer()
    var denied: Bool { [.denied, .restricted].contains(CMPedometer.authorizationStatus()) }

    func sync(_ model: AppModel) async {
        guard model.isSetUp, CMPedometer.isStepCountingAvailable(), !denied else { return }
        var new: [(String, Int)] = []
        for d in Day.last(7) {                       // iOS keeps seven days
            let start = Day.calendar.startOfDay(for: Day.date(d))
            let end = min(Date(), Day.calendar.date(byAdding: .day, value: 1, to: start) ?? Date())
            if let n = await steps(start, end), n > model.summary(d).log.steps { new.append((d, n)) }
        }
        if !new.isEmpty { model.change { j in for (d, n) in new { try j.updateLog(d) { $0.steps = n } } } }
    }
    private func steps(_ a: Date, _ b: Date) async -> Int? {
        await withCheckedContinuation { c in pedometer.queryPedometerData(from: a, to: b) { d, _ in c.resume(returning: d?.numberOfSteps.intValue) } }
    }
}

enum Reminders {
    static func ask() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }

    static func schedule(_ list: [Reminder]) {
        let c = UNUserNotificationCenter.current()
        c.getPendingNotificationRequests { old in
            c.removePendingNotificationRequests(withIdentifiers: old.map(\.identifier).filter { $0.hasPrefix("r:") })
            for r in list where r.enabled {
                let n = UNMutableNotificationContent()
                n.title = L("لقمة"); n.body = tr(r.title); n.sound = .default
                c.add(UNNotificationRequest(identifier: "r:" + r.id, content: n,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: r.hour, minute: r.minute, weekday: r.weekday), repeats: true)))
            }
        }
    }
    static func fast(endsAt d: Date?) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["fast"])
        guard let d, d.timeIntervalSinceNow > 1 else { return }
        let n = UNMutableNotificationContent()
        n.title = L("كملت صيامك"); n.body = L("وصلت لهدف ساعات الصيام."); n.sound = .default
        c.add(UNNotificationRequest(identifier: "fast", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: d.timeIntervalSinceNow, repeats: false)))
    }
}
