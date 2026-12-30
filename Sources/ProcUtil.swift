import Foundation

enum ProcUtil {
    /// 按进程名找 pid
    static func pids(named name: String) -> [pid_t] {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 0 else { return [] }
        let count = size / MemoryLayout<kinfo_proc>.stride
        var procs = [kinfo_proc](repeating: kinfo_proc(), count: count)
        guard sysctl(&mib, 3, &procs, &size, nil, 0) == 0 else { return [] }
        let actual = min(count, size / MemoryLayout<kinfo_proc>.stride)

        var out: [pid_t] = []
        for i in 0..<actual {
            var p = procs[i]
            let comm: String = withUnsafeBytes(of: &p.kp_proc.p_comm) { raw in
                guard let base = raw.bindMemory(to: CChar.self).baseAddress else { return "" }
                return String(cString: base)
            }
            if comm == name {
                out.append(p.kp_proc.p_pid)
            }
        }
        return out
    }

    @discardableResult
    static func kill(named name: String) -> Int {
        var n = 0
        for pid in pids(named: name) where pid > 1 {
            if Darwin.kill(pid, SIGTERM) == 0 { n += 1 }
        }
        return n
    }

    static func alive(named name: String) -> Bool {
        return !pids(named: name).isEmpty
    }
}
