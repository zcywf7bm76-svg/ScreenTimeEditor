import UIKit

final class DiagViewController: UIViewController {
    private let statusLabel = UILabel()
    private let textView = UITextView()
    private var report = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "概览"
        view.backgroundColor = .systemGroupedBackground

        statusLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        statusLabel.numberOfLines = 0
        statusLabel.setContentHuggingPriority(.required, for: .vertical)

        textView.font = UI.mono
        textView.backgroundColor = .secondarySystemGroupedBackground
        textView.layer.cornerRadius = 12
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        textView.isEditable = false
        textView.alwaysBounceVertical = true
        textView.setContentHuggingPriority(.defaultLow, for: .vertical)

        let b1 = UI.button("刷新", target: self, action: #selector(onRefresh))
        let b2 = UI.button("备份数据库", target: self, action: #selector(onBackup))
        let b3 = UI.button("结束 ScreenTimeAgent", color: .systemOrange,
                           target: self, action: #selector(onKill))
        let b4 = UI.button("导出诊断文件", target: self, action: #selector(onExport))

        let stack = UIStackView(arrangedSubviews: [
            statusLabel, UI.hstack([b1, b2]), UI.hstack([b3, b4]), textView
        ])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    // MARK: - 操作

    @objc private func onRefresh() { refresh() }

    @objc private func onBackup() {
        do {
            let name = try BackupStore.backupLocalDB()
            alert("已备份", "文件名：\(name)")
        } catch {
            alert("备份失败", error.localizedDescription)
        }
    }

    @objc private func onKill() {
        let n = ProcUtil.kill(named: "ScreenTimeAgent")
        if n > 0 {
            alert("完成", "已结束 ScreenTimeAgent（\(n) 个）")
        } else {
            alert("完成", "没找到 ScreenTimeAgent 进程，可能本来就没在跑")
        }
    }

    @objc private func onExport() {
        let name = "diag-\(Int(Date().timeIntervalSince1970)).txt"
        let path = STPaths.documentsDir + "/" + name
        do {
            try report.write(toFile: path, atomically: true, encoding: .utf8)
            alert("已导出", "文件名：\(name)\n在「文件」App → 我的 iPhone → 屏幕时间编辑器 里能找到")
        } catch {
            alert("导出失败", error.localizedDescription)
        }
    }

    // MARK: - 读取

    private func refresh() {
        var L: [String] = []
        let path = STPaths.localDB
        let exists = STPaths.exists(path)

        if exists {
            statusLabel.text = "✅ 已找到屏幕使用时间的数据库"
            statusLabel.textColor = .systemGreen
        } else {
            statusLabel.text = "❌ 读不到数据库 —— 多半是没拿到脱沙盒权限，或者「屏幕使用时间」没打开"
            statusLabel.textColor = .systemRed
        }

        L.append("路径：\(path)")
        L.append("存在：\(exists ? "是" : "否")")

        if exists {
            L.append("大小：\(STPaths.fileSize(path)) 字节")
            if let d = STPaths.mtime(path) {
                L.append("最后修改：\(UI.fmt(d))")
            }
            L.append("当前时间：\(UI.fmt(Date()))")
            L.append("")
            L.append("== 表结构 ==")

            do {
                let db = try SQLiteDB(path: path)
                let tables = try db.tables()
                if tables.isEmpty { L.append("（空）") }
                for t in tables {
                    let cnt = (try? db.count(of: t)) ?? -1
                    L.append("")
                    L.append("· \(t)   行数=\(cnt)")
                    let cols = (try? db.columns(of: t)) ?? []
                    L.append("  " + cols.map { "\($0.name):\($0.type)" }.joined(separator: " | "))
                    if cnt > 0 && cnt <= 5 {
                        if let r = try? db.query("SELECT * FROM \(SQLiteDB.quote(t)) LIMIT 5") {
                            for row in r.rows {
                                let pairs = zip(r.columns, row).map { "\($0.0)=\($0.1)" }
                                L.append("   → " + pairs.joined(separator: ", "))
                            }
                        }
                    }
                }
            } catch {
                L.append("读取失败：\(error.localizedDescription)")
            }

            L.append("")
            L.append("== 进程 ==")
            L.append("ScreenTimeAgent 在跑：\(ProcUtil.alive(named: "ScreenTimeAgent") ? "是" : "否")")
        } else {
            L.append("")
            L.append(contentsOf: Probe.report())
        }

        report = L.joined(separator: "\n")
        textView.text = report
    }
}
