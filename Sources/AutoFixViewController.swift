import UIKit

struct UsageHit {
    var table: String
    var durationColumns: [String]
    var timeColumns: [String]
    var timeCol: String
    var rowsAll: Int
    var rowsToday: Int
}

final class AutoFixViewController: UIViewController {
    private let minutesField = UITextField()
    private let infoView = UITextView()
    private var hits: [UsageHit] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "改用量"
        view.backgroundColor = .systemGroupedBackground

        let desc = UI.label("自动找出屏幕使用时间的用量表，把「今天」的用时改成你填的分钟数。\n改之前会自动备份，改坏了去「备份」页还原。",
                            font: .systemFont(ofSize: 14),
                            color: .secondaryLabel)
        desc.setContentHuggingPriority(.required, for: .vertical)

        minutesField.text = "30"
        minutesField.keyboardType = .numberPad
        minutesField.borderStyle = .roundedRect
        minutesField.textAlignment = .center
        minutesField.font = .systemFont(ofSize: 16, weight: .semibold)
        minutesField.widthAnchor.constraint(equalToConstant: 80).isActive = true

        let l1 = UI.label("今天用量改成", font: .systemFont(ofSize: 15))
        let l2 = UI.label("分钟", font: .systemFont(ofSize: 15))
        l1.setContentHuggingPriority(.required, for: .horizontal)
        l2.setContentHuggingPriority(.required, for: .horizontal)

        let row1 = UIStackView(arrangedSubviews: [l1, minutesField, l2])
        row1.axis = .horizontal
        row1.spacing = 8
        row1.alignment = .center

        let bScan = UI.button("扫描", target: self, action: #selector(onScan))
        let bApply = UI.button("执行修改", color: .systemRed, target: self, action: #selector(onApplyTapped))
        let row2 = UI.hstack([bScan, bApply])

        infoView.font = UI.mono
        infoView.backgroundColor = .secondarySystemGroupedBackground
        infoView.layer.cornerRadius = 12
        infoView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        infoView.isEditable = false
        infoView.alwaysBounceVertical = true
        infoView.setContentHuggingPriority(.defaultLow, for: .vertical)
        infoView.text = "点「扫描」先看看能不能认出来。"

        let stack = UIStackView(arrangedSubviews: [desc, row1, row2, infoView])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
    }

    // MARK: - 列名识别

    private func isDurationColumn(_ name: String) -> Bool {
        let u = name.uppercased()
        return u.contains("DURATION") || u.contains("SECS") || u.contains("SECONDS") || u.contains("ELAPSED")
    }

    private func isTimeColumn(_ name: String) -> Bool {
        let u = name.uppercased()
        return u.contains("TIMESTAMP") || u.contains("START") || u.contains("DATE") || u.contains("END")
    }

    /// 今天的时间区间，同时给出 Apple 纪元 和 Unix 纪元 两种可能
    private func todayBounds() -> (String, String, String, String) {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        let us = start.timeIntervalSince1970
        let ue = end.timeIntervalSince1970
        let as1 = us - STPaths.appleEpochOffset
        let ae1 = ue - STPaths.appleEpochOffset
        return ("\(Int(as1))", "\(Int(ae1))", "\(Int(us))", "\(Int(ue))")
    }

    private func todayWhere(_ col: String) -> String {
        let b = todayBounds()
        let q = SQLiteDB.quote(col)
        return "(\(q)>=\(b.0) AND \(q)<=\(b.1)) OR (\(q)>=\(b.2) AND \(q)<=\(b.3))"
    }

    private func countToday(_ db: SQLiteDB, table: String, timeCol: String) throws -> Int {
        let sql = "SELECT COUNT(*) FROM \(SQLiteDB.quote(table)) WHERE \(todayWhere(timeCol))"
        let r = try db.query(sql)
        return Int(r.rows.first?.first ?? "0") ?? 0
    }

    // MARK: - 扫描

    @objc private func onScan() {
        var L: [String] = []
        hits = []

        guard STPaths.exists(STPaths.localDB) else {
            infoView.text = "找不到数据库，先看「概览」页的状态。"
            return
        }

        do {
            let db = try SQLiteDB(path: STPaths.localDB)
            let tables = try db.tables()

            for t in tables {
                let cols = try db.columns(of: t)
                let dur = cols.filter { isDurationColumn($0.name) }.map { $0.name }
                if dur.isEmpty { continue }

                let time = cols.filter { isTimeColumn($0.name) }.map { $0.name }
                let total = (try? db.count(of: t)) ?? 0

                var todayCount = 0
                var timeCol = ""
                for tc in time {
                    if let c = try? countToday(db, table: t, timeCol: tc), c > 0 {
                        todayCount = c
                        timeCol = tc
                        break
                    }
                }

                let hit = UsageHit(table: t,
                                   durationColumns: dur,
                                   timeColumns: time,
                                   timeCol: timeCol,
                                   rowsAll: total,
                                   rowsToday: todayCount)
                hits.append(hit)

                L.append("表 \(t)")
                L.append("  总行数 \(total)，今日行数 \(todayCount)")
                L.append("  时间列：\(timeCol.isEmpty ? "没识别出来" : timeCol)")
                L.append("  用量列：\(dur.joined(separator: ", "))")
                L.append("")
            }
        } catch {
            L.append("扫描失败：\(error.localizedDescription)")
        }

        if hits.isEmpty {
            L.append("没找到像「用量表」的表。把「概览」页的内容导出来发我，我照着写精确语句。")
        }

        infoView.text = L.joined(separator: "\n")
    }

    // MARK: - 执行

    @objc private func onApplyTapped() {
        guard let m = Int(minutesField.text ?? ""), m >= 0, m <= 100000 else {
            alert("数字不对", "先填一个分钟数，比如 30")
            return
        }
        if hits.isEmpty { onScan() }

        let usable = hits.filter { !$0.durationColumns.isEmpty && !$0.timeCol.isEmpty }
        guard !usable.isEmpty else {
            alert("没东西可改", "先点「扫描」；要是还是没识别到，把「概览」页的内容导出来发我。")
            return
        }

        confirm("确认修改", "把今天的用量改成 \(m) 分钟？\n改之前会自动备份，能还原。", ok: "改") {
            self.apply(minutes: m, hits: usable)
        }
    }

    private func apply(minutes: Int, hits: [UsageHit]) {
        var L: [String] = []
        do {
            let bak = try BackupStore.backupLocalDB()
            L.append("已备份：\(bak)")

            ProcUtil.kill(named: "ScreenTimeAgent")
            L.append("已结束 ScreenTimeAgent")

            let db = try SQLiteDB(path: STPaths.localDB)
            try db.run("BEGIN")
            var affected = 0

            for h in hits {
                let sets = h.durationColumns
                    .map { "\(SQLiteDB.quote($0)) = \(minutes * 60)" }
                    .joined(separator: ", ")
                let sql = "UPDATE \(SQLiteDB.quote(h.table)) SET \(sets) WHERE \(todayWhere(h.timeCol))"
                try db.run(sql)
                let c = db.changes
                affected += c
                L.append("\(h.table)：影响 \(c) 行")
            }

            try db.run("COMMIT")
            try? db.run("PRAGMA wal_checkpoint(TRUNCATE)")

            ProcUtil.kill(named: "ScreenTimeAgent")

            L.append("")
            L.append("共影响 \(affected) 行")
            L.append("现在去「设置 → 屏幕使用时间」看。没变的话重启一次手机。")
        } catch {
            L.append("失败：\(error.localizedDescription)")
            L.append("可以去「备份」页还原。")
        }
        infoView.text = L.joined(separator: "\n")
    }
}
