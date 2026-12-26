import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

public struct SQLiteError: Error, CustomStringConvertible { public let description: String }

/// A small wrapper over the system SQLite library.
public final class SQLite {
    private var db: OpaquePointer?
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    public init(path: String, readOnly: Bool = false) throws {
        let flags = readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
        guard sqlite3_open_v2(path, &db, flags | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else { throw error() }
    }
    deinit { sqlite3_close_v2(db) }

    private func error() -> SQLiteError { SQLiteError(description: db.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open") }

    public struct Row {
        let s: OpaquePointer
        public func text(_ i: Int32) -> String? { sqlite3_column_text(s, i).map { String(cString: $0) } }
        public func double(_ i: Int32) -> Double? { sqlite3_column_type(s, i) == SQLITE_NULL ? nil : sqlite3_column_double(s, i) }
        public func int(_ i: Int32) -> Int { Int(sqlite3_column_int64(s, i)) }
    }

    @discardableResult
    public func query<T>(_ sql: String, _ args: [Any?] = [], _ map: (Row) throws -> T) throws -> [T] {
        var st: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK, let st else { throw error() }
        defer { sqlite3_finalize(st) }
        for (i, a) in args.enumerated() {
            let n = Int32(i + 1)
            switch a {
            case let v as String: sqlite3_bind_text(st, n, v, -1, Self.transient)
            case let v as Int: sqlite3_bind_int64(st, n, Int64(v))
            case let v as Double: sqlite3_bind_double(st, n, v)
            default: sqlite3_bind_null(st, n)
            }
        }
        var out: [T] = []
        while true {
            switch sqlite3_step(st) {
            case SQLITE_ROW: out.append(try map(Row(s: st)))
            case SQLITE_DONE: return out
            default: throw error()
            }
        }
    }
    public func run(_ sql: String, _ args: [Any?] = []) throws { try query(sql, args) { _ in } }

    public func transaction(_ body: () throws -> Void) throws {
        try run("begin immediate")
        do { try body(); try run("commit") } catch { try? run("rollback"); throw error }
    }
}

/// The user's data: one JSON document per record, indexed by kind and day.
public final class Store {
    let db: SQLite
    private let enc: JSONEncoder
    private let dec = JSONDecoder()

    public init(path: String) throws {
        db = try SQLite(path: path)
        enc = JSONEncoder()
        enc.outputFormatting = .sortedKeys
        try db.run("create table if not exists record(kind text not null, id text not null, day text, json text not null, seq integer primary key autoincrement, unique(kind,id))")
        try db.run("create index if not exists record_day on record(kind, day)")
        // Records changed on this phone that the server has not confirmed yet. `rev` grows on every change.
        try db.run("create table if not exists outbox(rev integer primary key autoincrement, kind text not null, id text not null, unique(kind,id))")
        try db.run("create table if not exists meta(key text primary key, value text)")
        // Delete then insert: inside an upsert SQLite ignores the trigger's own "or replace".
        for (name, event, row) in [("ins", "insert", "new"), ("upd", "update", "new"), ("del", "delete", "old")] {
            try db.run("""
            create trigger if not exists record_\(name) after \(event) on record
            when (select value from meta where key='pulling') is null
            begin delete from outbox where kind=\(row).kind and id=\(row).id; insert into outbox(kind,id) values(\(row).kind,\(row).id); end
            """)
        }
    }

    public func save<T: Record>(_ r: T) throws {
        let json = String(decoding: try enc.encode(r), as: UTF8.self)
        try db.run("insert into record(kind,id,day,json) values(?,?,?,?) on conflict(kind,id) do update set day=excluded.day, json=excluded.json",
                   [T.kind, r.id, r.day, json])
    }
    public func save<T: Record>(all rs: [T]) throws { try db.transaction { for r in rs { try save(r) } } }

    public func delete<T: Record>(_ r: T) throws { try db.run("delete from record where kind=? and id=?", [T.kind, r.id]) }

    private func decode<T: Record>(_ sql: String, _ args: [Any?]) throws -> [T] {
        try db.query(sql, args) { row in try dec.decode(T.self, from: Data((row.text(0) ?? "").utf8)) }
    }
    public func get<T: Record>(_ type: T.Type, _ id: String) throws -> T? {
        try decode("select json from record where kind=? and id=?", [T.kind, id]).first
    }
    public func all<T: Record>(_ type: T.Type) throws -> [T] {
        try decode("select json from record where kind=? order by seq", [T.kind])
    }
    public func on<T: Record>(_ type: T.Type, day: String) throws -> [T] {
        try decode("select json from record where kind=? and day=? order by seq", [T.kind, day])
    }
    public func between<T: Record>(_ type: T.Type, _ a: String, _ b: String) throws -> [T] {
        try decode("select json from record where kind=? and day between ? and ? order by day, seq", [T.kind, a, b])
    }

    // MARK: Backup

    private struct Dump: Codable {
        struct Item: Codable { var kind, id: String; var day: String?; var json: String }
        var format = "luqma-backup", version = 1
        var items: [Item]
        /// Progress photos by name, as base64 JPEG. The web app writes the same.
        var photos: [String: Data]?
    }
    public func backup(photos: [String: Data] = [:]) throws -> Data {
        let items = try db.query("select kind,id,day,json from record order by seq") {
            Dump.Item(kind: $0.text(0)!, id: $0.text(1)!, day: $0.text(2), json: $0.text(3)!)
        }
        return try enc.encode(Dump(items: items, photos: photos.isEmpty ? nil : photos))
    }
    /// Replaces everything and returns the photos of the file. The old data stays if the file is not a valid backup.
    @discardableResult public func restore(_ data: Data) throws -> [String: Data] {
        guard let d = try? dec.decode(Dump.self, from: data), d.format == "luqma-backup", d.version == 1,
              d.items.allSatisfy({ i in (try? JSONSerialization.jsonObject(with: Data(i.json.utf8)) as? [String: Any])?["id"] as? String == i.id })
        else { throw NotBackup() }
        try db.transaction {
            try db.run("delete from record")
            for i in d.items { try db.run("insert into record(kind,id,day,json) values(?,?,?,?)", [i.kind, i.id, i.day, i.json]) }
        }
        return d.photos ?? [:]
    }
    public struct NotBackup: LocalizedError { public var errorDescription: String? { L("ملف غير معروف") } }
    public func eraseAll() throws { try db.run("delete from record") }
    /// Leaves nothing behind: no records, nothing waiting to sync, and no traces in the file's free pages.
    public func wipe() throws {
        try db.transaction { for t in ["record", "outbox", "meta"] { try db.run("delete from \(t)") } }
        try db.run("vacuum")
    }
}
