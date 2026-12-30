import Foundation
import SQLite3

enum DBError: LocalizedError {
    case open(String)
    case sql(String)

    var errorDescription: String? {
        switch self {
        case .open(let m): return "打开失败：\(m)"
        case .sql(let m): return "执行失败：\(m)"
        }
    }
}

struct QueryResult {
    let columns: [String]
    let rows: [[String]]
}

final class SQLiteDB {
    private var db: OpaquePointer?

    init(path: String, readOnly: Bool = false) throws {
        let flags: Int32 = readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE
        var h: OpaquePointer?
        let rc = sqlite3_open_v2(path, &h, flags, nil)
        guard rc == SQLITE_OK, let handle = h else {
            let msg = h.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "未知错误"
            if h != nil { sqlite3_close(h) }
            throw DBError.open(msg)
        }
        db = handle
        sqlite3_busy_timeout(handle, 5000)
    }

    deinit {
        if let db = db { sqlite3_close(db) }
    }

    private func lastError() -> String {
        guard let db = db else { return "连接已关闭" }
        return String(cString: sqlite3_errmsg(db))
    }

    /// 受影响的最后一条语句的行数
    var changes: Int {
        guard let db = db else { return 0 }
        return Int(sqlite3_changes(db))
    }

    /// 不回结果的语句
    func run(_ sql: String) throws {
        guard let db = db else { throw DBError.sql("连接已关闭") }
        var errmsg: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errmsg)
        if rc != SQLITE_OK {
            let m = errmsg.map { String(cString: $0) } ?? lastError()
            if let e = errmsg { sqlite3_free(e) }
            throw DBError.sql(m)
        }
    }

    /// 查询
    func query(_ sql: String) throws -> QueryResult {
        guard let db = db else { throw DBError.sql("连接已关闭") }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let s = stmt else {
            throw DBError.sql(lastError())
        }
        defer { sqlite3_finalize(s) }

        var columns: [String] = []
        let n = sqlite3_column_count(s)
        for i in 0..<n {
            if let c = sqlite3_column_name(s, i) {
                columns.append(String(cString: c))
            } else {
                columns.append("col\(i)")
            }
        }

        var rows: [[String]] = []
        while true {
            let rc = sqlite3_step(s)
            if rc == SQLITE_ROW {
                var row: [String] = []
                for i in 0..<n {
                    switch sqlite3_column_type(s, i) {
                    case SQLITE_NULL:
                        row.append("NULL")
                    case SQLITE_INTEGER:
                        row.append(String(sqlite3_column_int64(s, i)))
                    case SQLITE_FLOAT:
                        let v = sqlite3_column_double(s, i)
                        if v == floor(v), abs(v) < 9_000_000_000_000_000 {
                            row.append(String(Int64(v)))
                        } else {
                            row.append(String(format: "%.4f", v))
                        }
                    case SQLITE_BLOB:
                        row.append("<BLOB \(sqlite3_column_bytes(s, i)) 字节>")
                    default:
                        if let t = sqlite3_column_text(s, i) {
                            row.append(String(cString: t))
                        } else {
                            row.append("")
                        }
                    }
                }
                rows.append(row)
            } else if rc == SQLITE_DONE {
                break
            } else {
                throw DBError.sql(lastError())
            }
        }
        return QueryResult(columns: columns, rows: rows)
    }

    func tables() throws -> [String] {
        let r = try query("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")
        return r.rows.compactMap { $0.first }
    }

    func columns(of table: String) throws -> [(name: String, type: String)] {
        let r = try query("PRAGMA table_info(\(SQLiteDB.quote(table)))")
        var out: [(name: String, type: String)] = []
        for row in r.rows {
            guard row.count >= 3 else { continue }
            out.append((row[1], row[2]))
        }
        return out
    }

    func count(of table: String) throws -> Int {
        let r = try query("SELECT COUNT(*) FROM \(SQLiteDB.quote(table))")
        return Int(r.rows.first?.first ?? "0") ?? 0
    }

    static func quote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
