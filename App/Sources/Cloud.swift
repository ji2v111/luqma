import Network
import SwiftUI
import LuqmaCore

/// A photo of a product or a meal on its way to Claude and back. The picture stays on the phone only until the server has it.
struct PhotoJob: Codable, Identifiable, Equatable {
    enum State: String, Codable { case waiting, sent, failed }
    var id = newID()
    var kind: String
    var day: String
    var meal: Int
    var note: String
    var barcode: String
    var state = State.waiting
    var message: String?
    var at = Date()
}

/// The link to the user's own server: https://host plus a random key. The same key opens the Claude connector.
struct ServerLink: Equatable {
    var base: String, key: String
    /// The owner's code. A server takes a key it does not know only with it.
    var code = ""
    var connector: String { "\(base)/mcp/\(key)" }
    init(base: String, key: String, code: String = "") { self.base = base; self.key = key; self.code = code }
    /// Takes a server address, or a full connector link copied from another device.
    init?(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let c = URLComponents(string: t.contains("://") ? t : "https://" + t), c.scheme == "https", let host = c.host, host.contains(".") else { return nil }
        base = "https://" + host + (c.port.map { ":\($0)" } ?? "")
        let parts = c.path.split(separator: "/").map(String.init)
        if parts.first == "mcp" {
            guard parts.count == 2, parts[1].range(of: "^[A-Za-z0-9_-]{32,64}$", options: .regularExpression) != nil else { return nil }
            key = parts[1]
        } else { key = Self.newKey() }
    }
    static func newKey() -> String {
        Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}

/// Watches the connection and syncs by itself. Logging never waits for it.
@MainActor @Observable
final class Cloud {
    private(set) var online = true
    private(set) var syncing = false
    private(set) var error: String?
    private(set) var locked = false
    private(set) var pending = 0
    private(set) var last: Date?
    private(set) var link: ServerLink?
    private(set) var jobs: [PhotoJob] = []

    @ObservationIgnored private weak var model: AppModel?
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var soon: Task<Void, Never>?
    @ObservationIgnored private var again = false
    private static let folder = URL.applicationSupportDirectory.appending(path: "captures")
    private static let list = folder.appending(path: "jobs.json")
    private static var device: String {
        if let d = UserDefaults.standard.string(forKey: "device") { return d }
        let d = newID(); UserDefaults.standard.set(d, forKey: "device"); return d
    }

    func start(_ m: AppModel) {
        model = m
        link = Keychain.get("sync").flatMap { s in let p = s.split(separator: "|", maxSplits: 2).map(String.init); return p.count >= 2 ? ServerLink(base: p[0], key: p[1], code: p.count > 2 ? p[2] : "") : nil }
        jobs = (try? JSONDecoder().decode([PhotoJob].self, from: Data(contentsOf: Self.list))) ?? []
        refresh()
        monitor.pathUpdateHandler = { [weak self] p in
            let up = p.status == .satisfied
            Task { @MainActor in
                guard let self, up != self.online || up else { return }
                let back = up && !self.online
                animate { self.online = up }
                if back || self.last == nil { self.soonSync(1) }
            }
        }
        monitor.start(queue: DispatchQueue(label: "net"))
    }
    private func refresh() {
        guard let s = model?.journal.store else { return }
        pending = (link == nil ? 0 : (try? s.pendingCount()) ?? 0) + jobs.filter { $0.state == .waiting }.count
        last = s.lastSync
    }

    /// Called after every change on the phone.
    func changed() { refresh(); if link != nil { soonSync(3) } }
    func soonSync(_ seconds: Double) {
        soon?.cancel()
        soon = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled { await sync() } }
    }

    // MARK: Connecting

    func connect(_ text: String, code: String = "") async -> Bool {
        locked = false
        guard var l = ServerLink(text) else { error = L("العنوان غير صحيح. مثاله: \("luqma.your-name.workers.dev")"); return false }
        l.code = code
        let old = link
        link = l
        try? model?.journal.store.queueAll()
        await sync()
        if error == nil { Keychain.set("\(l.base)|\(l.key)|\(l.code)", "sync"); return true }
        link = old; refresh()
        return false
    }
    /// Also deletes what the server still holds, unless it cannot be reached.
    func disconnect() async -> Bool {
        guard let link else { return true }
        let ok = (try? await post("erase", Data("{}".utf8), link)) != nil
        Keychain.set(nil, "sync"); self.link = nil; error = nil; locked = false
        for j in jobs where j.state != .waiting { remove(j) }
        refresh()
        return ok
    }

    /// Forgets the server, waiting photos and all sync state on this phone.
    func wipe() async -> Bool {
        let ok = await disconnect()
        soon?.cancel(); jobs = []; again = false
        try? FileManager.default.removeItem(at: Self.folder)
        return ok
    }

    // MARK: Syncing

    func sync() async {
        guard let model, let link, model.isSetUp else { return }
        if syncing { again = true; return }
        guard online else { return }
        syncing = true; error = nil
        defer {
            syncing = false; refresh()
            if again { again = false; soonSync(2) } else if error == nil, jobs.contains(where: { $0.state == .sent }), UIApplication.shared.applicationState == .active { soonSync(20) }
        }
        do {
            try await upload(link)
            var done: [CaptureStatus] = []
            let store = model.journal.store, weight = try? model.journal.weight()
            let new = try await store.sync { r in
                var r = r
                r.device = Self.device; r.tz = TimeZone.current.identifier; r.lang = Lang.isEnglish ? "en" : "ar"; r.weightKg = weight
                let out = try JSONDecoder().decode(SyncResponse.self, from: try await post("sync", JSONEncoder().encode(r), link))
                done = out.captures ?? done
                return out
            }
            if new { model.pulled() }
            settle(done)
        } catch let e as Failure { error = e.text }
        catch is CancellationError {}
        catch { self.error = L("ما وصلنا للسيرفر. نحاول مرة ثانية لحالنا") }
    }
    struct Failure: Error { var text: String }
    private func post(_ path: String, _ body: Data, _ l: ServerLink) async throws -> Data {
        guard let u = URL(string: "\(l.base)/api/\(path)") else { throw URLError(.badURL) }
        var r = URLRequest(url: u, timeoutInterval: 30)
        r.httpMethod = "POST"; r.httpBody = body
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.setValue("Bearer " + l.key, forHTTPHeaderField: "authorization")
        if !l.code.isEmpty { r.setValue(l.code.addingPercentEncoding(withAllowedCharacters: .alphanumerics), forHTTPHeaderField: "x-owner-code") }
        let (d, resp) = try await URLSession.shared.data(for: r)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        locked = code == 403
        guard code == 200 else {
            if locked { throw Failure(text: l.code.isEmpty ? L("هذا السيرفر خاص بصاحبه، ويحتاج الرمز السري") : L("الرمز السري غير صحيح، أو ما انضاف في Cloudflare")) }
            throw Failure(text: code == 429 ? L("طلبات كثيرة، نحاول بعد دقيقة") : code == 404 ? L("الرابط ما فيه سيرفر لقمة") : L("السيرفر رد بخطأ") + " (\(code))")
        }
        return d
    }

    // MARK: Photos for Claude

    func send(_ image: UIImage, kind: String, day: String, meal: Int, note: String, barcode: String) -> Bool {
        let j = PhotoJob(kind: kind, day: day, meal: meal, note: note, barcode: barcode)
        let small = image.resized(min(1, 1400 / max(image.size.width, image.size.height)))
        guard let d = small.jpegData(compressionQuality: 0.72) else { return false }
        do {
            try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            try d.write(to: Self.file(j), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch { return false }
        animate { jobs.append(j) }
        keep(); refresh(); soonSync(0.1)
        return true
    }
    func remove(_ j: PhotoJob) { try? FileManager.default.removeItem(at: Self.file(j)); animate { jobs.removeAll { $0.id == j.id } }; keep(); refresh() }
    private static func file(_ j: PhotoJob) -> URL { folder.appending(path: j.id + ".jpg") }
    private func keep() { try? JSONEncoder().encode(jobs).write(to: Self.list, options: .atomic) }

    private func upload(_ l: ServerLink) async throws {
        for j in jobs where j.state == .waiting {
            guard let d = try? Data(contentsOf: Self.file(j)) else { remove(j); continue }
            let body: [String: Any] = ["id": j.id, "kind": j.kind, "day": j.day, "meal": j.meal, "note": j.note, "barcode": j.barcode, "mime": "image/jpeg", "image": d.base64EncodedString()]
            _ = try await post("capture", JSONSerialization.data(withJSONObject: body), l)
            try? FileManager.default.removeItem(at: Self.file(j))
            if let i = jobs.firstIndex(where: { $0.id == j.id }) { animate { jobs[i].state = .sent } }
            keep()
        }
    }
    /// Finished photos leave the list; unreadable ones say why; ones the server deleted after a day are marked too.
    private func settle(_ s: [CaptureStatus]) {
        let by = Dictionary(s.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var bad = false
        for j in jobs where j.state == .sent {
            let i = jobs.firstIndex { $0.id == j.id }!
            switch by[j.id]?.status {
            case "done": jobs.remove(at: i); model?.show(L("وصلت من Claude وانضافت ليومك"))
            case "failed": jobs[i].state = .failed; jobs[i].message = by[j.id]?.message; bad = true
            case nil where Date().timeIntervalSince(j.at) > 86_400: jobs[i].state = .failed; jobs[i].message = L("ما انقرت خلال 24 ساعة، فانحذفت الصورة")
            default: break
            }
        }
        if bad { model?.show(L("فيه صورة ما انقرت، والسبب في صفحة اليوم")) }
        keep()
    }
    static let openClaude = URL(string: "https://claude.ai/new")!
}
