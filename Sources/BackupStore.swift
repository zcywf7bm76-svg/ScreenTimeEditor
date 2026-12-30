import Foundation

enum BackupStore {
    static func list() -> [String] {
        let root = STPaths.backupRoot
        let items = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
        return items.filter { $0.hasSuffix(".sqlite") }.sorted(by: >)
    }

    @discardableResult
    static func backupLocalDB() throws -> String {
        guard STPaths.exists(STPaths.localDB) else {
            throw NSError(domain: "ST", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "找不到屏幕使用时间数据库"])
        }
        let name = "RMAdminStore-Local-\(UI.fmt(Date(), "yyyyMMdd-HHmmss")).sqlite"
        let dst = STPaths.backupRoot + "/" + name
        try? FileManager.default.removeItem(atPath: dst)
        try FileManager.default.copyItem(atPath: STPaths.localDB, toPath: dst)
        return name
    }

    static func restore(_ name: String) throws {
        let src = STPaths.backupRoot + "/" + name
        guard STPaths.exists(src) else {
            throw NSError(domain: "ST", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "备份文件不存在"])
        }
        // 先把当前这一份也存下来，万一还原错了还能回来
        _ = try? backupLocalDB()

        try? FileManager.default.removeItem(atPath: STPaths.localDB + "-wal")
        try? FileManager.default.removeItem(atPath: STPaths.localDB + "-shm")
        try? FileManager.default.removeItem(atPath: STPaths.localDB)
        try FileManager.default.copyItem(atPath: src, toPath: STPaths.localDB)
    }

    static func delete(_ name: String) {
        try? FileManager.default.removeItem(atPath: STPaths.backupRoot + "/" + name)
    }
}
