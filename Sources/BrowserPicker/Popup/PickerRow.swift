import AppKit
import BrowserPickerCore

/// One target in the popup: avatar, name, detail and the key that picks it.
final class PickerRow: NSView {
    var onHover: (() -> Void)?
    var onPick: (() -> Void)?

    var isSelected = false {
        didSet {
            name.textColor = isSelected ? Wye.Palette.onAccent : Wye.Palette.ink
            detail.textColor = isSelected ? Wye.Palette.onAccent : Wye.Palette.inkMuted
            key?.onAccent = isSelected
            needsDisplay = true
        }
    }

    private let name: NSTextField
    private let detail: NSTextField
    private let key: KeyCapView?

    init(target: Target, index: Int, home: URL) {
        name = NSTextField(labelWithString: TargetStyle.name(target))
        detail = NSTextField(labelWithString: TargetStyle.detail(target))
        // Rows past 9 have no key.
        key = index < 9 ? KeyCapView("\(index + 1)") : nil
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = Wye.Radius.md

        let size = Wye.Picker.avatarSize
        let avatar = NSImageView(image: TargetStyle.avatar(target, size: size, home: home))
        avatar.imageScaling = .scaleProportionallyUpOrDown
        NSLayoutConstraint.activate([
            avatar.widthAnchor.constraint(equalToConstant: size),
            avatar.heightAnchor.constraint(equalToConstant: size),
        ])

        name.font = Wye.TypeStyle.headline
        name.textColor = Wye.Palette.ink
        name.lineBreakMode = .byTruncatingTail
        detail.font = Wye.TypeStyle.secondary
        detail.textColor = Wye.Palette.inkMuted
        detail.lineBreakMode = .byTruncatingTail
        for field in [name, detail] {
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        let labels = NSStackView(views: [name, detail])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 1

        let row = NSStackView()
        row.spacing = Wye.Space.s2
        row.edgeInsets = NSEdgeInsets(
            top: Wye.Picker.rowVerticalPadding, left: Wye.Space.s2,
            bottom: Wye.Picker.rowVerticalPadding, right: Wye.Space.s2)
        row.addView(avatar, in: .leading)
        row.addView(labels, in: .leading)
        if let key { row.addView(key, in: .trailing) }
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

    override var wantsUpdateLayer: Bool { true }

    // The user's accent colour, not Wye's: selection belongs to the system.
    override func updateLayer() {
        layer?.backgroundColor = isSelected ? NSColor.selectedContentBackgroundColor.cgColor : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { onHover?() }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) { onPick?() }
}
