import UIKit

enum UI {
    static let mono = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    static func button(_ title: String,
                       color: UIColor = .systemBlue,
                       target: Any?,
                       action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        b.setTitleColor(color, for: .normal)
        b.backgroundColor = color.withAlphaComponent(0.14)
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        b.addTarget(target, action: action, for: .touchUpInside)
        return b
    }

    static func label(_ text: String,
                      font: UIFont = .systemFont(ofSize: 14),
                      color: UIColor = .label) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = font
        l.textColor = color
        l.numberOfLines = 0
        return l
    }

    static func hstack(_ views: [UIView]) -> UIStackView {
        let s = UIStackView(arrangedSubviews: views)
        s.axis = .horizontal
        s.spacing = 8
        s.distribution = .fillEqually
        return s
    }

    static func fmt(_ d: Date, _ format: String = "yyyy-MM-dd HH:mm:ss") -> String {
        let f = DateFormatter()
        f.dateFormat = format
        return f.string(from: d)
    }
}

extension UIViewController {
    func alert(_ title: String, _ message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "好", style: .default))
        present(a, animated: true)
    }

    func confirm(_ title: String, _ message: String, ok: String = "确定", onOK: @escaping () -> Void) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "取消", style: .cancel, handler: nil))
        a.addAction(UIAlertAction(title: ok, style: .destructive) { _ in onOK() })
        present(a, animated: true)
    }
}
