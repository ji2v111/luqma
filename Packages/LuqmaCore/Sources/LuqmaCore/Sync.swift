import Foundation

/// One record as it travels between the phone and the user's own server. `json == nil` means deleted.
public struct SyncItem: Codable, Equatable, Sendable {
    public var kind, id: String
    public var day: String?
    public var json: String?
    public init(kind: String, id: String, day: String? = nil, json: String? = nil) {
        self.kind = kind; self.id = id; self.day = day; self.json = json
    }
}
public struct SyncRequest: Codable, Sendable {
    public var changes: [SyncItem]; public var cursor: Int
    /// Filled in by the app: who is asking, and what the server needs to work out "today".
    public var device: String?, tz: String?, lang: String?, weightKg: Double?
    public init(changes: [SyncItem], cursor: Int) { self.changes = changes; self.cursor = cursor }
}
/// What became of a photo sent for Claude to read.
public struct CaptureStatus: Codable, Equatable, Sendable { public var id, status: String; public var message: String? }
/// `changes` holds only what another writer (Claude, or a second device) wrote after `cursor`.
public struct SyncResponse: Codable, Sendable {
    public var changes: [SyncItem]; public var cursor: Int; public var more: Bool
    /// The server had already deleted this device's data, so the last week must go up again.
    public var reset: Bool?
    public var captures: [CaptureStatus]?
    public init(changes: [SyncItem], cursor: Int, more: Bool = false, reset: Bool? = nil) { self.changes = changes; self.cursor = cursor; self.more = more; self.reset = reset }
}

/// Only these leave the phone, and only the last week: enough for Claude, and nothing is kept for long. Same as web/src/core.js.
public enum SyncScope {
    public static let kinds = ["profile", "settings", "entry", "exercise", "day", "measure", "fast"]
    public static let days = 7
}

extension Store {
    /// Drops what never goes to the server from the queue.
    func trimOutbox() throws {
        let list = SyncScope.kinds.map { "'\($0)'" }.joined(separator: ",")
        try db.run("delete from outbox where kind not in (\(list)) or exists(select 1 from record r where r.kind=outbox.kind and r.id=outbox.id and r.day<?)", [Day.add(Day.key(), -SyncScope.days)])
    }
    public func pendingCount() throws -> Int { try trimOutbox(); return try db.query("select count(*) from outbox") { $0.int(0) }.first ?? 0 }

    func meta(_ key: String) throws -> String? { try db.query("select value from meta where key=?", [key]) { $0.text(0) }.first ?? nil }
    func setMeta(_ key: String, _ v: String?) throws {
        if let v { try db.run("insert or replace into meta values(?,?)", [key, v]) } else { try db.run("delete from meta where key=?", [key]) }
    }
    public var lastSync: Date? { ((try? meta("lastSync")) ?? nil).flatMap(Double.init).map(Date.init(timeIntervalSince1970:)) }

    /// Queues everything again: used when a new server is connected.
    public func queueAll() throws {
        try requeue(); try setMeta("cursor", nil); try setMeta("lastSync", nil)
    }
    private func requeue() throws {
        try db.run("insert or replace into outbox(kind,id) select kind,id from record order by seq"); try trimOutbox()
    }

    func pending(limit: Int) throws -> [(rev: Int, item: SyncItem)] {
        try db.query("select o.rev,o.kind,o.id,r.day,r.json from outbox o left join record r on r.kind=o.kind and r.id=o.id order by o.rev limit ?", [limit]) {
            ($0.int(0), SyncItem(kind: $0.text(1)!, id: $0.text(2)!, day: $0.text(3), json: $0.text(4)))
        }
    }
    /// Removes only the confirmed revisions, so a record edited during the request stays queued.
    func confirm(_ revs: [Int], _ r: SyncResponse) throws {
        try db.transaction {
            for v in revs { try db.run("delete from outbox where rev=?", [v]) }
            try setMeta("pulling", "1")
            for c in r.changes where try db.query("select 1 from outbox where kind=? and id=?", [c.kind, c.id], { _ in 1 }).isEmpty {
                if let j = c.json {
                    try db.run("insert into record(kind,id,day,json) values(?,?,?,?) on conflict(kind,id) do update set day=excluded.day, json=excluded.json", [c.kind, c.id, c.day, j])
                } else { try db.run("delete from record where kind=? and id=?", [c.kind, c.id]) }
            }
            try setMeta("pulling", nil)
            try setMeta("cursor", String(r.cursor))
        }
    }

    /// Sends the queue and takes what is new. The app never waits for it: every screen reads the phone's own data.
    /// Returns true if something new came down.
    @discardableResult @MainActor
    public func sync(batch: Int = 200, send: (SyncRequest) async throws -> SyncResponse) async throws -> Bool {
        var changed = false, resets = 0
        try trimOutbox()
        while true {
            let p = try pending(limit: batch)
            let cursor = Int(try meta("cursor") ?? "") ?? 0
            let r = try await send(SyncRequest(changes: p.map(\.item), cursor: cursor))
            try confirm(p.map(\.rev), r)
            changed = changed || !r.changes.isEmpty
            if r.reset == true, resets == 0 { resets = 1; try requeue(); continue }
            if p.count < batch && !(r.more && r.cursor > cursor) { break }
        }
        try setMeta("lastSync", String(Date().timeIntervalSince1970))
        return changed
    }
}
