import UIKit

final class BackupViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let table = UITableView(frame: .zero, style: .insetGrouped)
    private var items: [String] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "备份"
        view.backgroundColor = .systemGroupedBackground

        table.dataSource = self
        table.delegate = self
        table.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        table.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(table)

        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "立即备份",
                                                            style: .plain,
                                                            target: self,
                                                            action: #selector(onBackup))
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "刷新",
                                                           style: .plain,
                                                           target: self,
                                                           action: #selector(onReload))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    private func reload() {
        items = BackupStore.list()
        table.reloadData()
    }

    @objc private func onReload() { reload() }

    @objc private func onBackup() {
        do {
            let name = try BackupStore.backupLocalDB()
            reload()
            alert("已备份", "文件名：\(name)")
        } catch {
            alert("备份失败", error.localizedDescription)
        }
    }

    // MARK: - Table

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var c = cell.defaultContentConfiguration()
        c.text = items[indexPath.row]
        c.secondaryText = "点一下还原"
        cell.contentConfiguration = c
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let name = items[indexPath.row]
        confirm("还原到这个备份？",
                "会先把现在的数据库再存一份，然后覆盖成 \(name)。",
                ok: "还原") {
            do {
                ProcUtil.kill(named: "ScreenTimeAgent")
                try BackupStore.restore(name)
                ProcUtil.kill(named: "ScreenTimeAgent")
                self.reload()
                self.alert("已还原", "重启一次手机后看效果更准。")
            } catch {
                self.alert("还原失败", error.localizedDescription)
            }
        }
    }

    func tableView(_ tableView: UITableView,
                   commit editingStyle: UITableViewCell.EditingStyle,
                   forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            BackupStore.delete(items[indexPath.row])
            items.remove(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
        }
    }
}
