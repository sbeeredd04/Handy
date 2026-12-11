import UIKit

final class KeyboardViewController: UIInputViewController {
    private let heading = UILabel()
    private let preview = UILabel()
    private let insert = UIButton(type: .custom)
    private let nextKeyboard = UIButton(type: .custom)
    private let space = UIButton(type: .custom)
    private let delete = UIButton(type: .custom)
    private let transcript = UIStackView()
    private let content = UIStackView()
    private let scroll = UIScrollView()

    private var keyboardHeight: NSLayoutConstraint!
    private var previewHeight: NSLayoutConstraint!
    private var landscapeActionWidth: NSLayoutConstraint!
    private var expiryTimer: Timer?
    private var lastExpiry: Date?
    private var isReady = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.paper

        let mark = UIImageView(image: UIImage(systemName: "waveform", withConfiguration:
            UIImage.SymbolConfiguration(textStyle: .footnote, scale: .medium)))
        mark.tintColor = Ink.accent
        mark.contentMode = .scaleAspectFit
        mark.setContentHuggingPriority(.required, for: .horizontal)
        mark.isAccessibilityElement = false

        heading.textColor = Ink.secondary
        heading.numberOfLines = 0
        heading.accessibilityTraits = [.header, .staticText]
        heading.accessibilityIdentifier = "keyboard.heading"
        let byline = UIStackView(arrangedSubviews: [mark, heading])
        byline.alignment = .center
        byline.spacing = 6

        preview.textColor = Ink.foreground
        preview.numberOfLines = 2
        preview.lineBreakMode = .byTruncatingTail
        preview.accessibilityIdentifier = "keyboard.preview"
        let excerpt = UIStackView(arrangedSubviews: [byline, preview])
        excerpt.axis = .vertical
        excerpt.spacing = 4

        configureButton(insert, title: String(localized: "Insert transcript"), symbol: "text.insert", primary: true)
        insert.accessibilityIdentifier = "keyboard.insert"
        insert.addTarget(self, action: #selector(insertTranscript), for: .touchUpInside)

        configureButton(nextKeyboard, symbol: "globe")
        nextKeyboard.accessibilityIdentifier = "keyboard.next"
        nextKeyboard.accessibilityLabel = String(localized: "Next keyboard")
        nextKeyboard.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)

        configureButton(space, title: String(localized: "space"))
        space.accessibilityLabel = String(localized: "Space")
        space.accessibilityIdentifier = "keyboard.space"
        space.addAction(UIAction { [weak self] _ in self?.textDocumentProxy.insertText(" ") }, for: .touchUpInside)

        configureButton(delete, symbol: "delete.backward")
        delete.accessibilityLabel = String(localized: "Delete")
        delete.accessibilityIdentifier = "keyboard.delete"
        delete.addAction(UIAction { [weak self] _ in self?.textDocumentProxy.deleteBackward() }, for: .touchUpInside)

        let keys = UIStackView(arrangedSubviews: [nextKeyboard, space, delete])
        keys.spacing = 6
        // Hidden arranged subviews must be able to collapse when iOS provides the globe.
        for key in [nextKeyboard, delete] {
            let width = key.widthAnchor.constraint(equalToConstant: 64)
            width.priority = .defaultHigh
            width.isActive = true
        }

        transcript.addArrangedSubview(excerpt)
        transcript.addArrangedSubview(insert)
        transcript.axis = .vertical
        transcript.spacing = 10
        content.axis = .vertical
        content.spacing = 7
        content.addArrangedSubview(transcript)
        content.addArrangedSubview(keys)
        content.translatesAutoresizingMaskIntoConstraints = false

        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.contentInsetAdjustmentBehavior = .never
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            // The keyboard has no overlaid bars. Their automatic scroll-edge blur obscures the preview.
            scroll.topEdgeEffect.isHidden = true
            scroll.bottomEdgeEffect.isHidden = true
        }
        #endif
        view.addSubview(scroll)
        scroll.addSubview(content)
        let safe = view.safeAreaLayoutGuide
        let edges = scroll.contentLayoutGuide
        landscapeActionWidth = insert.widthAnchor.constraint(equalTo: transcript.widthAnchor, multiplier: 0.38)
        previewHeight = preview.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: safe.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: edges.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: edges.trailingAnchor, constant: -12),
            content.topAnchor.constraint(equalTo: edges.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: edges.bottomAnchor, constant: -6),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -24),
            previewHeight,
            insert.heightAnchor.constraint(greaterThanOrEqualToConstant: 46),
            keys.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
        keyboardHeight = view.heightAnchor.constraint(equalToConstant: 190)
        keyboardHeight.priority = .defaultHigh
        keyboardHeight.isActive = true

        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: Self, _: UITraitCollection) in
            controller.applyTypography()
            [controller.insert, controller.space, controller.delete, controller.nextKeyboard].forEach { $0.setNeedsUpdateConfiguration() }
            controller.view.setNeedsLayout()
        }
        applyTypography()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let hideGlobe = !needsInputModeSwitchKey
        if nextKeyboard.isHidden != hideGlobe {
            nextKeyboard.isHidden = hideGlobe
            updateAccessibilityOrder()
        }
        let width = view.safeAreaLayoutGuide.layoutFrame.width
        guard width > 24 else { return }
        // Side by side in landscape. At accessibility sizes, allow the full width for reading.
        let wide = width >= 600 && !traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        landscapeActionWidth.isActive = wide
        transcript.axis = wide ? .horizontal : .vertical
        transcript.alignment = wide ? .center : .fill
        let fitting = content.systemLayoutSizeFitting(
            CGSize(width: width - 24, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
        )
        // Scroll only when the system offers less space or very large type needs more room.
        let cap: CGFloat = view.bounds.width >= 600 ? 196 : 320
        let wanted = min(cap, ceil(fitting.height + 16 + view.safeAreaInsets.top + view.safeAreaInsets.bottom))
        if keyboardHeight.constant != wanted { keyboardHeight.constant = wanted }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        expiryTimer?.invalidate()
        preview.text = nil
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if isViewLoaded && view.window != nil { refresh() }
    }

    private func refresh() {
        expiryTimer?.invalidate()
        let entry = TranscriptHandoff.latest()
        isReady = entry != nil
        insert.isEnabled = isReady
        if let entry {
            lastExpiry = entry.expires
            heading.text = String(localized: "Shared from Handy")
            preview.text = entry.text
            expiryTimer = Timer.scheduledTimer(withTimeInterval: max(0.05, entry.expires.timeIntervalSinceNow), repeats: false) { [weak self] _ in
                self?.refresh()
            }
        } else {
            let expired = lastExpiry.map { $0 <= Date() } ?? false
            if !expired { lastExpiry = nil }
            heading.text = expired ? String(localized: "Transcript expired") : String(localized: "No shared transcript")
            preview.text = expired ? String(localized: "In Handy, tap Send to Keyboard again.")
                : String(localized: "In Handy, tap Send to Keyboard after recording.")
        }
        preview.numberOfLines = isReady ? 2 : 0
        applyTypography()
        updateAccessibilityOrder()
        view.setNeedsLayout()
    }

    private func updateAccessibilityOrder() {
        var elements: [UIView] = [heading, preview, insert]
        if !nextKeyboard.isHidden { elements.append(nextKeyboard) }
        view.accessibilityElements = elements + [space, delete]
    }

    private func applyTypography() {
        let metrics = UIFontMetrics(forTextStyle: .body)
        let base = UIFont.systemFont(ofSize: isReady ? 20 : 17, weight: .regular)
        let serif = base.fontDescriptor.withDesign(.serif)
        let face = isReady ? serif.map { UIFont(descriptor: $0, size: base.pointSize) } ?? base : base
        preview.font = metrics.scaledFont(for: face, compatibleWith: traitCollection)
        heading.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .semibold), compatibleWith: traitCollection)
        previewHeight.constant = ceil(preview.font.lineHeight * 2)
    }

    private func configureButton(_ button: UIButton, title: String? = nil, symbol: String? = nil, primary: Bool = false) {
        button.configuration = .plain()
        button.configurationUpdateHandler = { button in
            var style = UIButton.Configuration.plain()
            style.title = title
            style.image = symbol.flatMap { UIImage(systemName: $0) }
            style.imagePadding = 8
            style.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(textStyle: .body, scale: .medium)
            style.titleAlignment = .center
            style.titleLineBreakMode = .byWordWrapping
            style.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 8, bottom: 5, trailing: 8)
            style.background.cornerRadius = primary ? 12 : 7
            style.background.backgroundColor = primary && button.isEnabled ? Ink.foreground
                : (button.isHighlighted ? Ink.keyPressed : Ink.key)
            style.background.strokeColor = primary && button.isEnabled ? .clear : Ink.border
            style.background.strokeWidth = 1 / max(button.traitCollection.displayScale, 1)
            if primary && !button.isEnabled { style.background.backgroundColor = Ink.inactive }
            let foreground = primary && button.isEnabled ? Ink.paper : (button.isEnabled ? Ink.foreground : Ink.secondary)
            style.baseForegroundColor = foreground
            style.imageColorTransformer = UIConfigurationColorTransformer { _ in foreground }
            if primary && button.isHighlighted { style.background.backgroundColor = Ink.pressedInk }
            let face = UIFont.systemFont(ofSize: 17, weight: primary ? .semibold : .regular)
            let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: face, compatibleWith: button.traitCollection)
            style.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { original in
                var adjusted = original
                adjusted.font = font
                adjusted.foregroundColor = foreground
                return adjusted
            }
            button.configuration = style
        }
    }

    @objc private func insertTranscript() {
        guard let entry = TranscriptHandoff.latest() else { refresh(); return }
        textDocumentProxy.insertText(entry.text)
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Transcript inserted"))
    }
}

// Paired semantic colors keep the action and utility keys legible in either appearance.
private enum Ink {
    private static func pair(_ light: UInt32, _ dark: UInt32, strongLight: UInt32? = nil, strongDark: UInt32? = nil) -> UIColor {
        UIColor { traits in
            let contrast = traits.accessibilityContrast == .high
            let value = traits.userInterfaceStyle == .dark ? (contrast ? strongDark ?? dark : dark)
                : (contrast ? strongLight ?? light : light)
            return UIColor(red: CGFloat((value >> 16) & 255) / 255, green: CGFloat((value >> 8) & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        }
    }

    static let paper = pair(0xF8F4EF, 0x251D24)
    static let foreground = pair(0x251D24, 0xF8F4EF, strongLight: 0x130D12, strongDark: 0xFFFFFF)
    static let secondary = pair(0x665660, 0xD2C2CB, strongLight: 0x3E323A, strongDark: 0xF8F4EF)
    static let accent = pair(0xA13A64, 0xF59DB8, strongLight: 0x852748, strongDark: 0xFFD0DF)
    static let key = pair(0xFFFCF8, 0x392F37)
    static let inactive = pair(0xEAE3E5, 0x352C34)
    static let keyPressed = pair(0xE6DCD8, 0x53444D)
    static let pressedInk = pair(0x493140, 0xEACBD7)
    static let border = pair(0xC4B6BD, 0x695A63, strongLight: 0x77656F, strongDark: 0xAE9BA6)
}
