import CoreMotion
import Security
import UserNotifications
import LuqmaCore

/// The user's own Claude key. Never leaves the device except to api.anthropic.com.
enum Keychain {
    private static var base: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "luqma.claude", kSecAttrAccount: "key"] }
    static func get() -> String? {
        var out: AnyObject?
        guard SecItemCopyMatching(base.merging([kSecReturnData: true]) { $1 } as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    @discardableResult static func set(_ v: String?) -> Bool {
        SecItemDelete(base as CFDictionary)
        guard let v, !v.isEmpty else { return true }
        return SecItemAdd(base.merging([kSecValueData: Data(v.utf8), kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]) { $1 } as CFDictionary, nil) == errSecSuccess
    }
}

/// Steps from the iPhone's motion chip. Unlike HealthKit this needs no entitlement, so it works with a free Apple ID.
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
                n.title = "لقمة"; n.body = r.title; n.sound = .default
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
        n.title = "كملت صيامك"; n.body = "وصلت لهدف ساعات الصيام."; n.sound = .default
        c.add(UNNotificationRequest(identifier: "fast", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: d.timeIntervalSinceNow, repeats: false)))
    }
}
