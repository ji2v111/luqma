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
public struct SyncRequest: Codable, Sendable { public var changes: [SyncItem]; public var cursor: Int }
/// `changes` holds only what was written on the server side (for example by Claude) after `cursor`.
public struct SyncResponse: Codable, Sendable {
    public var changes: [SyncItem]; public var cursor: Int; public var more: Bool
    public init(changes: [SyncItem], cursor: Int, more: Bool = false) { self.changes = changes; self.cursor = cursor; self.more = more }
}

extension Store {
    public func pendingCount() throws -> Int { try db.query("select count(*) from outbox") { $0.int(0) }.first ?? 0 }

    func meta(_ key: String) throws -> String? { try db.query("select value from meta where key=?", [key]) { $0.text(0) }.first ?? nil }
    func setMeta(_ key: String, _ v: String?) throws {
        if let v { try db.run("insert or replace into meta values(?,?)", [key, v]) } else { try db.run("delete from meta where key=?", [key]) }
    }
    public var lastSync: Date? { ((try? meta("lastSync")) ?? nil).flatMap(Double.init).map(Date.init(timeIntervalSince1970:)) }

    /// Queues everything again: used when a new server is connected.
    public func queueAll() throws {
        try db.transaction {
            try db.run("insert or replace into outbox(kind,id) select kind,id from record order by seq")
            try setMeta("cursor", nil); try setMeta("lastSync", nil)
        }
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
    @discardableResult
    public func sync(batch: Int = 200, send: (SyncRequest) async throws -> SyncResponse) async throws -> Bool {
        var changed = false
        while true {
            let p = try pending(limit: batch)
            let cursor = Int(try meta("cursor") ?? "") ?? 0
            let r = try await send(SyncRequest(changes: p.map(\.item), cursor: cursor))
            try confirm(p.map(\.rev), r)
            changed = changed || !r.changes.isEmpty
            if p.count < batch && !(r.more && r.cursor > cursor) { break }
        }
        try setMeta("lastSync", String(Date().timeIntervalSince1970))
        return changed
    }
}
