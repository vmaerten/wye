import AppKit

// Layer colours are set in updateLayer, where AppKit resolves the dynamic
// Wye colours against the view's light or dark appearance.

/// A key as it must be typed: `1`, `⇧`, `esc`.
final class KeyCapView: NSView {
    var onAccent = false {
        didSet {
            label.textColor = onAccent ? Wye.Palette.onAccent : Wye.Palette.inkMuted
            needsDisplay = true
        }
    }

    private let label: NSTextField

    init(_ key: String) {
        label = NSTextField(labelWithString: key)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = Wye.Radius.sm
        layer?.borderWidth = 1
        label.font = Wye.TypeStyle.key
        label.textColor = Wye.Palette.inkMuted
        label.alignment = .center
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Wye.Space.s1),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Wye.Space.s1),
            heightAnchor.constraint(equalToConstant: Wye.KeyCap.size),
            widthAnchor.constraint(greaterThanOrEqualToConstant: Wye.KeyCap.size),
        ])
    }

    required init?(coder: NSCoder) { fatalError("unused") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.borderColor = (onAccent ? Wye.Palette.onAccent : Wye.Palette.lineStrong).cgColor
    }
}

/// A one-point rule in the `line` colour.
final class LineView: NSView {
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        heightAnchor.constraint(equalToConstant: 1).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("unused") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = Wye.Palette.line.cgColor
    }
}

/// Why the popup opened when it was not expected, with a way to fix it.
final class BannerView: NSView {
    private let action: (() -> Void)?

    /// `text` alternates plain and code runs: ["Règle ", "github.com/x/*", " → cible ", "Foo", " introuvable"].
    init(symbol: String, text: [String], action: (title: String, run: () -> Void)? = nil) {
        self.action = action?.run
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = Wye.Radius.md

        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.symbolConfiguration = .init(pointSize: Wye.TypeStyle.body.pointSize, weight: .regular)
        icon.contentTintColor = Wye.Palette.warn

        let message = NSMutableAttributedString()
        for (index, run) in text.enumerated() {
            let code = index % 2 == 1
            message.append(NSAttributedString(string: run, attributes: [
                .font: code ? Wye.TypeStyle.url : Wye.TypeStyle.body,
                .foregroundColor: Wye.Palette.warn,
            ]))
        }
        let label = NSTextField(wrappingLabelWithString: "")
        label.attributedStringValue = message
        label.preferredMaxLayoutWidth = Wye.Picker.width - 2 * Wye.Space.s2 - 2 * Wye.Space.s3
            - icon.intrinsicContentSize.width - Wye.Space.s2

        var lines: [NSView] = [label]
        if let action {
            let button = NSButton(title: "", target: self, action: #selector(runAction))
            button.isBordered = false
            button.attributedTitle = NSAttributedString(string: action.title, attributes: [
                .font: Wye.TypeStyle.headline,
                .foregroundColor: Wye.Palette.warn,
                .underlineStyle: NSUnderlineStyle.single.rawValue,
            ])
            lines.append(button)
        }
        let body = NSStackView(views: lines)
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 2

        let row = NSStackView(views: [icon, body])
        row.alignment = .top
        row.spacing = Wye.Space.s2
        row.edgeInsets = NSEdgeInsets(top: Wye.Space.s2, left: Wye.Space.s3, bottom: Wye.Space.s2, right: Wye.Space.s3)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("unused") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = Wye.Palette.warnSoft.cgColor
    }

    @objc private func runAction() { action?() }
}
