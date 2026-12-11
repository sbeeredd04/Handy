import UIKit

final class KeyboardViewController: UIInputViewController {
    private let insert = UIButton(type: .system)
    private let status = UILabel()
    private let nextKeyboard = UIButton(type: .system)
    private var expiry: Timer?

    override func viewDidLoad() {
        super.viewDidLoad()
        status.font = .preferredFont(forTextStyle: .footnote)
        status.textColor = .secondaryLabel
        status.adjustsFontForContentSizeCategory = true
        status.numberOfLines = 0
        status.textAlignment = .center
        var primary = UIButton.Configuration.filled()
        primary.title = String(localized: "Insert transcript")
        primary.image = UIImage(systemName: "text.insert")
        primary.imagePadding = 8
        primary.cornerStyle = .capsule
        insert.configuration = primary
        insert.accessibilityIdentifier = "keyboard.insert"
        insert.addTarget(self, action: #selector(insertTranscript), for: .touchUpInside)

        nextKeyboard.setImage(UIImage(systemName: "globe"), for: .normal)
        nextKeyboard.accessibilityLabel = String(localized: "Next keyboard")
        nextKeyboard.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let space = key(String(localized: "Space")) { [weak self] in self?.textDocumentProxy.insertText(" ") }
        let delete = key(String(localized: "Delete")) { [weak self] in self?.textDocumentProxy.deleteBackward() }
        let row = UIStackView(arrangedSubviews: [nextKeyboard, space, delete])
        row.distribution = .fillEqually
        let stack = UIStackView(arrangedSubviews: [status, insert, row])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: guide.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: guide.bottomAnchor, constant: -4),
            insert.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
        let height = view.heightAnchor.constraint(greaterThanOrEqualToConstant: 152)
        height.priority = .defaultHigh
        height.isActive = true
    }

    private func key(_ title: String, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        nextKeyboard.isHidden = !needsInputModeSwitchKey
        refresh()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        expiry?.invalidate()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        refresh()
    }

    private func refresh() {
        expiry?.invalidate()
        let entry = TranscriptHandoff.latest()
        insert.isEnabled = entry != nil
        status.text = entry == nil
            ? String(localized: "Record in Handy, then tap Send to Keyboard.")
            : String(localized: "Handy transcript ready")
        if let entry {
            expiry = Timer.scheduledTimer(withTimeInterval: max(0.05, entry.expires.timeIntervalSinceNow), repeats: false) { [weak self] _ in
                self?.refresh()
            }
        }
    }

    @objc private func insertTranscript() {
        guard let entry = TranscriptHandoff.latest() else { refresh(); return }
        textDocumentProxy.insertText(entry.text)
    }
}
