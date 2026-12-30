import Foundation
import Darwin
import UIKit

private typealias ZSecTask = CFTypeRef

@_silgen_name("SecTaskCreateFromSelf")
private func zSecTaskCreateFromSelf(_ allocator: CFAllocator?) -> ZSecTask?

@_silgen_name("SecTaskCopyValueForEntitlement")
private func zSecTaskCopyValueForEntitlement(_ task: ZSecTask?,
                                             _ entitlement: CFString?,
                                             _ error: UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Unmanaged<CFTypeRef>?

/// 深诊断：搞清楚到底是「沙箱挡了」还是「路径变了」
enum Probe {

    static let keyEntitlements = [
        "platform-application",
        "com.apple.private.security.no-sandbox",
        "com.apple.private.skip-library-validation",
        "get-task-allow"
    ]

    // MARK: - 自身 entitlements

    static func hasEntitlement(_ key: String) -> Bool {
        guard let task = zSecTaskCreateFromSelf(nil) else { return false }
        guard let v = zSecTaskCopyValueForEntitlement(task, key as CFString, nil) else { return false }
        let obj = v.takeRetainedValue()
        if let b = obj as? Bool { return b }
        if let n = obj as? NSNumber { return n.boolValue }
        return true
    }

    // MARK: - 探测

    static func listing(_ path: String, limit: Int = 40) -> [String] {
        guard let arr = try? FileManager.default.contentsOfDirectory(atPath: path) else { return [] }
        return Array(arr.sorted().prefix(limit))
    }

    static func errnoText(_ e: Int32) -> String {
        "errno=\(e) (\(String(cString: strerror(e))))"
    }

    static func probe(_ path: String, list: Bool = false) -> String {
        var isDir: ObjCBool = false
        let ok = FileManager.default.fileExists(atPath: path, isDirectory: &isDir)

        // access() 能给出真实 errno：EACCES=13 被沙箱挡，ENOENT=2 真没有
        let ac = access(path, F_OK)
        let e = errno

        if !ok && ac != 0 {
            return "读不到 · \(errnoText(e))"
        }
        if !ok {
            return "不存在"
        }
        if isDir.boolValue {
            if !list { return "OK 目录" }
            do {
                let items = try FileManager.default.contentsOfDirectory(atPath: path).sorted()
                return "OK 目录，\(items.count) 项：\(items.prefix(40).joined(separator: ", "))"
            } catch {
                return "目录在但列不了：\(error.localizedDescription)"
            }
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        return "OK 文件，\(size) 字节"
    }

    // MARK: - 报告

    static func report() -> [String] {
        var L: [String] = []
        L.append("== 环境 ==")
        L.append("系统：\(UIDevice.current.systemName) \(UIDevice.current.systemVersion) · \(UIDevice.current.model)")
        L.append("App 容器：\(NSHomeDirectory())")

        L.append("")
        L.append("== 当前进程拿到的签名权限 ==")
        for k in keyEntitlements {
            L.append("· \(k)：\(hasEntitlement(k) ? "有" : "没有")")
        }

        L.append("")
        L.append("== 逐级探测 ==")
        let chain = [
            "/var",
            "/var/mobile",
            "/var/mobile/Library",
            "/var/mobile/Library/Application Support",
            "/var/mobile/Library/Application Support/com.apple.ScreenTimeAgent",
            "/var/mobile/Library/Application Support/com.apple.ScreenTimeAgent/Store"
        ]
        for p in chain {
            L.append(p)
            L.append("   → \(probe(p, list: p.hasSuffix("Application Support") || p.hasSuffix("Store")))")
        }

        L.append("")
        L.append("== 候选位置 ==")
        let alt = [
            "/private/var/mobile/Library/Application Support/com.apple.ScreenTimeAgent/Store",
            "/var/mobile/Library/Application Support/com.apple.ScreenTimeAgent",
            "/var/mobile/Library/Application Support/com.apple.DeviceActivity",
            "/var/mobile/Library/Application Support/com.apple.FamilyScreenTime",
            "/var/mobile/Library/ScreenTime",
            "/var/mobile/Containers/Shared/SystemGroup"
        ]
        for p in alt {
            L.append(p)
            L.append("   → \(probe(p, list: p.hasSuffix("com.apple.ScreenTimeAgent") || p.hasSuffix("DeviceActivity")))")
        }

        // 若 Application Support 能列，按名字找屏幕使用时间相关目录
        let asDir = "/var/mobile/Library/Application Support"
        let asItems = listing(asDir, limit: 500)
        if !asItems.isEmpty {
            let hits = asItems.filter {
                let s = $0.lowercased()
                return s.contains("screen") || s.contains("time") || s.contains("deviceactivity")
            }
            L.append("")
            L.append("== Application Support 里含 screen/time 的目录 ==")
            L.append(hits.isEmpty ? "（没有）" : hits.joined(separator: ", "))
            for h in hits {
                L.append("· \(h) → \(probe(asDir + "/" + h, list: true))")
            }
        }

        L.append("")
        L.append("== 判断 ==")
        let ac = access("/var/mobile", F_OK)
        if ac != 0 {
            L.append("/var/mobile 进不去（\(errnoText(errno))）→ 沙箱还在，签名没把脱沙盒权限带进去")
        } else if !hasEntitlement("com.apple.private.security.no-sandbox") {
            L.append("/var/mobile 能进，但进程里没有 no-sandbox 权限字段 → 签名工具把权限剥了")
        } else {
            L.append("权限在、/var/mobile 能进 → 是这个系统版本把数据库挪了位置，看上面的候选位置")
        }
        return L
    }
}
