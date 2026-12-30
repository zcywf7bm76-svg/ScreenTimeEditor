import UIKit

final class RootTabController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()

        let diag = DiagViewController()
        diag.tabBarItem = UITabBarItem(title: "概览",
                                       image: UIImage(systemName: "waveform.path.ecg"),
                                       tag: 0)

        let auto = AutoFixViewController()
        auto.tabBarItem = UITabBarItem(title: "改用量",
                                       image: UIImage(systemName: "slider.horizontal.3"),
                                       tag: 1)

        let sql = SQLViewController()
        sql.tabBarItem = UITabBarItem(title: "SQL",
                                      image: UIImage(systemName: "chevron.left.forwardslash.chevron.right"),
                                      tag: 2)

        let bak = BackupViewController()
        bak.tabBarItem = UITabBarItem(title: "备份",
                                      image: UIImage(systemName: "arrow.counterclockwise.circle"),
                                      tag: 3)

        viewControllers = [diag, auto, sql, bak].map {
            UINavigationController(rootViewController: $0)
        }
        selectedIndex = 0
    }
}
