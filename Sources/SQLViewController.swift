import UIKit

final class SQLViewController: UIViewController {
    private let sqlView = UITextView()
    private let outView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "SQL"
        view.backgroundColor = .systemGroupedBackground

        sqlView.font = UI.mono
        sqlView.backgroundColor = .secondarySystemGroupedBackground
        sqlView.layer.cornerRadius = 12
        sqlView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        sqlView.autocorrectionType = .no
        sqlView.autocapitalizationType = .none
        sqlView.spellCheckingType = .no
        sqlView.smartQuotesType = .no
        sqlView.smartDashesType = .no
        sqlView.smartInsertDeleteType = .no
        sqlView.text = "SELECT name FROM sqlite_master WHERE type='table'"
        sqlView.heightAnchor.constraint(equalToConstant: 170).isActive = true

        let runBtn = UI.button("执行", target: self, action: #selector(onRun))
        let showBtn = UI.button("看完整的表清单", target: self, action: #selector(onShowSchema))

        outView.font = UI.mono
        outView.backgroundColor = .secondarySystemGroupedBackground
        outView.layer.cornerRadius = 12
        outView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        outView.isEditable = false
        outView.alwaysBounceVertical = true
        outView.setContentHuggingPriority(.defaultLow, for: .vertical)

        let stack = UIStackView(arrangedSubviews: [sqlView, UI.hstack([runBtn, showBtn]), outView])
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

    /// 简单的分号切句
    private func splitStatements(_ sql: String) -> [String] {
        var out: [String] = []
        for part in sql.components(separatedBy: ";") {
            let s = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty { out.append(s) }
        }
        return out
    }

    @objc private func onShowSchema() {
        guard STPaths.exists(STPaths.localDB) else {
            outView.text = "找不到数据库。"
            return
        }
        do {
            let db = try SQLiteDB(path: STPaths.localDB)
            let r = try db.query("SELECT sql FROM sqlite_master WHERE sql IS NOT NULL ORDER BY name")
            outView.text = r.rows.compactMap { $0.first }.joined(separator: "\n\n")
        } catch {
            outView.text = "出错：\(error.localizedDescription)"
        }
    }

    @objc private func onRun() {
        let sql = sqlView.text ?? ""
        let stmts = splitStatements(sql)
        guard !stmts.isEmpty else { return }

        guard STPaths.exists(STPaths.localDB) else {
            outView.text = "找不到数据库。"
            return
        }

        // 有写操作就自动备份一次
        let hasWrite = stmts.contains { s in
            let up = s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            return !(up.hasPrefix("SELECT") || up.hasPrefix("PRAGMA") || up.hasPrefix("WITH") || up.hasPrefix("EXPLAIN"))
        }
        var L: [String] = []
        if hasWrite {
            if let name = try? BackupStore.backupLocalDB() {
                L.append("已自动备份：\(name)")
            }
        }

        do {
            let db = try SQLiteDB(path: STPaths.localDB)
            for s in stmts {
                let up = s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                if up.hasPrefix("SELECT") || up.hasPrefix("PRAGMA") || up.hasPrefix("WITH") {
                    let r = try db.query(s)
                    L.append("> \(s.prefix(70))")
                    L.append(r.columns.joined(separator: "\t"))
                    for row in r.rows.prefix(300) {
                        L.append(row.joined(separator: "\t"))
                    }
                    L.append("（\(r.rows.count) 行）")
                    L.append("")
                } else {
                    try db.run(s)
                    L.append("> \(s.prefix(70))")
                    L.append("OK，影响 \(db.changes) 行")
                    L.append("")
                }
            }
        } catch {
            L.append("出错：\(error.localizedDescription)")
        }
        outView.text = L.joined(separator: "\n")
    }
}
