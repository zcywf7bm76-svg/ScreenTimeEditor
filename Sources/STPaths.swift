import Foundation

enum STPaths {
    /// 屏幕使用时间本地数据库
    static let storeDir = "/var/mobile/Library/Application Support/com.apple.ScreenTimeAgent/Store"
    static let localDB = storeDir + "/RMAdminStore-Local.sqlite"
    static let cloudDB = storeDir + "/RMAdminStore-Cloud.sqlite"

    static var documentsDir: String {
        if let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return u.path
        }
        return "/var/mobile/Documents"
    }

    static var backupRoot: String {
        let p = documentsDir + "/STBackups"
        try? FileManager.default.createDirectory(atPath: p, withIntermediateDirectories: true)
        return p
    }

    static func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    static func fileSize(_ path: String) -> Int64 {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else { return 0 }
        return (attrs[.size] as? NSNumber)?.int64Value ?? 0
    }

    static func mtime(_ path: String) -> Date? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else { return nil }
        return attrs[.modificationDate] as? Date
    }

    /// 屏幕使用时间的日期用的是 Apple 纪元（2001-01-01 UTC），偏移 978307200 秒
    static let appleEpochOffset: Double = 978_307_200
}
