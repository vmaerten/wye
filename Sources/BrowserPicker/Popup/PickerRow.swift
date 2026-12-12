import AppKit
import BrowserPickerCore

/// One choice in the popup: avatar, name, subtitle and number key.
final class PickerRow: NSView {
    var onHover: (() -> Void)?
    var onPick: (() -> Void)?

    var isSelected = false {
        didSet {
            layer?.backgroundColor = isSelected
                ? NSColor.controlAccentColor.withAlphaComponent(0.3).cgColor : nil
        }
    }

    init(target: Target, index: Int, home: URL) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 8

        let avatarSize: CGFloat = 32
        let avatar = NSImageView(image: Self.avatar(for: target, size: avatarSize, home: home))
        avatar.imageScaling = .scaleProportionallyUpOrDown
        avatar.wantsLayer = true
        if case .profile = target {
            avatar.layer?.cornerRadius = avatarSize / 2
            avatar.layer?.masksToBounds = true
        }
        NSLayoutConstraint.activate([
            avatar.widthAnchor.constraint(equalToConstant: avatarSize),
            avatar.heightAnchor.constraint(equalToConstant: avatarSize),
        ])

        let (title, subtitle) = Self.labels(for: target)
        let name = NSTextField(labelWithString: title)
        name.font = .systemFont(ofSize: 13, weight: .medium)
        let detail = NSTextField(labelWithString: subtitle)
        detail.font = .systemFont(ofSize: 11)
        detail.textColor = .secondaryLabelColor
        detail.lineBreakMode = .byTruncatingTail
        let labels = NSStackView(views: subtitle.isEmpty ? [name] : [name, detail])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 1

        let key = NSTextField(labelWithString: index < 9 ? "\(index + 1)" : "")
        key.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        key.textColor = .tertiaryLabelColor

        let row = NSStackView()
        row.spacing = 10
        row.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 10)
        row.addView(avatar, in: .leading)
        row.addView(labels, in: .leading)
        row.addView(key, in: .trailing)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError("unused") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { onHover?() }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) { onPick?() }

    private static func labels(for target: Target) -> (String, String) {
        switch target {
        case .profile(let browser, let profile):
            // Chrome is the usual case: only other browsers are named.
            let parts = [profile.email, browser.name == "Chrome" ? "" : browser.name].filter { !$0.isEmpty }
            return (profile.name, parts.joined(separator: " · "))
        case .browser(let browser):
            return (browser.name, "")
        }
    }

    private static func avatar(for target: Target, size: CGFloat, home: URL) -> NSImage {
        switch target {
        case .profile(let browser, let profile):
            if let url = browser.pictureURL(of: profile, home: home), let picture = NSImage(contentsOf: url) {
                return picture
            }
            return initialAvatar(profile, size: size)
        case .browser(let browser):
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleID) else {
                return NSImage(systemSymbolName: "globe", accessibilityDescription: browser.name) ?? NSImage()
            }
            return NSWorkspace.shared.icon(forFile: appURL.path)
        }
    }

    private static func initialAvatar(_ profile: Profile, size: CGFloat) -> NSImage {
        let color = profile.color.map { argb in
            NSColor(srgbRed: CGFloat((argb >> 16) & 0xff) / 255, green: CGFloat((argb >> 8) & 0xff) / 255,
                    blue: CGFloat(argb & 0xff) / 255, alpha: 1)
        } ?? .systemGray
        return NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            color.setFill()
            NSBezierPath(ovalIn: rect).fill()
            let initial = String(profile.name.prefix(1)).uppercased() as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: size * 0.45, weight: .semibold),
                .foregroundColor: NSColor.white,
            ]
            let text = initial.size(withAttributes: attributes)
            initial.draw(at: NSPoint(x: rect.midX - text.width / 2, y: rect.midY - text.height / 2), withAttributes: attributes)
            return true
        }
    }
}
