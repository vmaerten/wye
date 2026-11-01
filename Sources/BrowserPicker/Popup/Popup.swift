import AppKit
import BrowserPickerCore

/// Asks where to open links no rule decided. Links arriving within a short
/// delay share one popup: macOS delivers `open a b c` as separate events.
@MainActor
final class Popup {
    private struct Request {
        var urls: [URL]
        var unknownRule: Rule?
        let choices: Choices
    }

    private static let groupingDelay: Duration = .milliseconds(150)
    private static let width: CGFloat = 320

    private let launcher: Launcher
    private let journal: Journal
    private let home: URL

    private var request: Request?
    private var showing: Task<Void, Never>?
    private var panel: Panel?
    private var rows: [PickerRow] = []
    private var selected = 0 {
        didSet { for (index, row) in rows.enumerated() { row.isSelected = index == selected } }
    }
    private var footer: NSTextField?
    private var keyMonitor: Any?
    private var flagsMonitor: Any?
    private var clickMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    init(launcher: Launcher, journal: Journal, home: URL) {
        self.launcher = launcher
        self.journal = journal
        self.home = home
    }

    func ask(_ url: URL, unknownRule: Rule?, catalog: Catalog) {
        if request == nil {
            let choices = catalog.choices
            // A single choice needs no question.
            guard choices.targets.count > 1 else {
                if let only = choices.targets.first {
                    launcher.open(url, in: only)
                } else {
                    launcher.openInFallbackBrowser(url)
                }
                return
            }
            request = Request(urls: [], unknownRule: unknownRule, choices: choices)
        }
        request?.urls.append(url)
        if request?.unknownRule == nil { request?.unknownRule = unknownRule }

        if panel != nil {
            show()
            return
        }
        showing?.cancel()
        showing = Task { [weak self] in
            try? await Task.sleep(for: Self.groupingDelay)
            guard !Task.isCancelled else { return }
            self?.show()
        }
    }

    // MARK: - Choosing

    /// ⇧ opens a private window, ⌥ leaves the link's app in the foreground.
    private func pick(_ index: Int, modifiers: NSEvent.ModifierFlags) {
        guard let request, request.choices.targets.indices.contains(index) else { return }
        let target = request.choices.targets[index]
        let options = Launcher.Options(
            privateWindow: modifiers.contains(.shift), inBackground: modifiers.contains(.option))
        close()
        journal.record("picked \(target) for \(request.urls.count) link(s)"
            + (options.privateWindow ? ", private" : "") + (options.inBackground ? ", background" : ""))
        for url in request.urls {
            launcher.open(url, in: target, options: options)
        }
    }

    private func copy() {
        guard let request else { return }
        close()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(request.urls.map(\.absoluteString).joined(separator: "\n"), forType: .string)
        journal.record("copied: \(request.urls.map(\.absoluteString).joined(separator: " "))")
    }

    private func cancel(_ reason: String) {
        guard let request else { return }
        close()
        journal.record("cancelled (\(reason)): \(request.urls.map(\.absoluteString).joined(separator: " "))")
    }

    // Physical keys 1 to 9, top row then keypad: they stay put whatever the
    // layout, and ⇧ + digit works on AZERTY where the digits need ⇧.
    private static let digitKeyCodes: [UInt16: Int] = [
        18: 0, 19: 1, 20: 2, 21: 3, 23: 4, 22: 5, 26: 6, 28: 7, 25: 8,
        83: 0, 84: 1, 85: 2, 86: 3, 87: 4, 88: 5, 89: 6, 91: 7, 92: 8,
    ]

    private func handleKey(_ event: NSEvent) -> Bool {
        guard let count = request?.choices.targets.count else { return false }
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if modifiers.contains(.command) {
            guard event.charactersIgnoringModifiers?.lowercased() == "c" else { return false }
            copy()
            return true
        }
        switch event.keyCode {
        case 53: cancel("escape")
        case 36, 76: pick(selected, modifiers: modifiers)
        case 125: selected = (selected + 1) % count
        case 126: selected = (selected - 1 + count) % count
        case 48: selected = (selected + (modifiers.contains(.shift) ? count - 1 : 1)) % count
        default:
            guard let index = Self.digitKeyCodes[event.keyCode] else { return false }
            pick(index, modifiers: modifiers)
        }
        return true
    }

    private func updateFooter(_ modifiers: NSEvent.ModifierFlags) {
        footer?.stringValue = if modifiers.contains(.shift) {
            "⇧  Fenêtre de navigation privée"
        } else if modifiers.contains(.option) {
            "⌥  En arrière-plan : l'app d'origine reste devant"
        } else {
            "↩ ouvrir    ⇧ privé    ⌥ arrière-plan    ⌘C copier    esc"
        }
    }

    // MARK: - Panel

    private final class Panel: NSPanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
    }

    /// Builds the panel, or rebuilds its content when more links arrive.
    private func show() {
        guard let request else { return }
        let content = makeContent(for: request)
        let size = NSSize(width: Self.width, height: content.fittingSize.height)

        if let panel {
            panel.contentView = content
            panel.setContentSize(size)
            return
        }

        // Non-activating: the panel takes the keyboard without pulling the
        // link's app out of the foreground.
        let panel = Panel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = content
        panel.setFrameOrigin(Self.origin(for: size))
        self.panel = panel

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let handled = MainActor.assumeIsolated { self?.handleKey(event) ?? false }
            return handled ? nil : event
        }
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let modifiers = event.modifierFlags
            MainActor.assumeIsolated { self?.updateFooter(modifiers) }
            return event
        }
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.cancel("click outside") }
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.cancel("focus lost") }
        }
        panel.makeKeyAndOrderFront(nil)
        if !panel.isKeyWindow {
            journal.record("warning: the popup did not get keyboard focus")
        }
    }

    private func close() {
        showing?.cancel()
        showing = nil
        keyMonitor.map(NSEvent.removeMonitor)
        flagsMonitor.map(NSEvent.removeMonitor)
        clickMonitor.map(NSEvent.removeMonitor)
        resignObserver.map(NotificationCenter.default.removeObserver)
        keyMonitor = nil
        flagsMonitor = nil
        footer = nil
        clickMonitor = nil
        resignObserver = nil
        panel?.orderOut(nil)
        panel = nil
        rows = []
        request = nil
    }

    private func makeContent(for request: Request) -> NSView {
        rows = request.choices.targets.enumerated().map { index, target in
            let row = PickerRow(target: target, index: index, home: home)
            row.onHover = { [weak self] in self?.selected = index }
            row.onPick = { [weak self] in self?.pick(index, modifiers: NSEvent.modifierFlags) }
            return row
        }
        selected = rows.indices.contains(selected) && panel != nil ? selected : request.choices.preselected

        var views: [NSView] = [header(for: request.urls)]
        if let rule = request.unknownRule {
            views.append(banner(
                title: "Profil « \(rule.target) » introuvable",
                detail: "Ligne \(rule.line) des règles : \(rule.pattern)  \(rule.target)"))
        }
        for browser in request.choices.denied {
            views.append(banner(
                title: "macOS bloque la lecture des profils \(browser.name)",
                detail: "Autoriser dans Réglages Système › Confidentialité et sécurité › Accès complet au disque."))
        }
        let beforeRows = views.last!
        let separator = NSBox()
        separator.boxType = .separator
        let footerSeparator = NSBox()
        footerSeparator.boxType = .separator
        let footer = NSTextField(labelWithString: "")
        footer.font = .systemFont(ofSize: 11)
        footer.textColor = .secondaryLabelColor
        self.footer = footer
        updateFooter(NSEvent.modifierFlags)
        views += [separator] + rows as [NSView] + [footerSeparator, padded(footer)]

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 8, bottom: 8, right: 8)
        stack.setCustomSpacing(8, after: beforeRows)
        stack.setCustomSpacing(6, after: separator)
        stack.setCustomSpacing(6, after: rows.last ?? separator)
        stack.setCustomSpacing(6, after: footerSeparator)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: Self.width).isActive = true
        for view in views {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
        }

        let background = NSVisualEffectView()
        background.material = .popover
        background.state = .active
        background.blendingMode = .behindWindow
        background.maskImage = Self.roundedMask(radius: 12)
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            stack.topAnchor.constraint(equalTo: background.topAnchor),
            background.widthAnchor.constraint(equalTo: stack.widthAnchor),
            background.heightAnchor.constraint(equalTo: stack.heightAnchor),
        ])
        return background
    }

    private func header(for urls: [URL]) -> NSView {
        func label(_ text: String, bold: Bool = false) -> NSTextField {
            let field = NSTextField(labelWithString: text)
            field.font = .systemFont(ofSize: 11, weight: bold ? .semibold : .regular)
            field.textColor = bold ? .labelColor : .secondaryLabelColor
            field.lineBreakMode = .byTruncatingMiddle
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            return field
        }
        let withoutScheme = urls.map { $0.absoluteString.replacingOccurrences(of: "^https?://", with: "", options: .regularExpression) }
        guard urls.count > 1 else { return padded(label(withoutScheme[0])) }

        let shown = withoutScheme.prefix(3).map { label($0) }
        let more = urls.count > 3 ? [label("et \(urls.count - 3) autres")] : []
        let stack = NSStackView(views: [label("\(urls.count) liens, un seul choix pour tous", bold: true)] + shown + more)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        return padded(stack)
    }

    private func banner(title: String, detail: String) -> NSView {
        let titleField = NSTextField(labelWithString: title)
        titleField.font = .systemFont(ofSize: 12, weight: .semibold)
        let detailField = NSTextField(wrappingLabelWithString: detail)
        detailField.font = .systemFont(ofSize: 11)
        detailField.textColor = .secondaryLabelColor
        detailField.preferredMaxLayoutWidth = Self.width - 40
        let stack = NSStackView(views: [titleField, detailField])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        stack.wantsLayer = true
        stack.layer?.cornerRadius = 8
        stack.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.16).cgColor
        return stack
    }

    private func padded(_ view: NSView) -> NSView {
        let stack = NSStackView(views: [view])
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        return stack
    }

    /// Above the cursor so the clicked link stays visible; below it when the
    /// top of the screen is too close.
    private static func origin(for size: NSSize) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return mouse }
        let above = mouse.y + 12
        let below = mouse.y - size.height - 12
        let y = above + size.height <= visible.maxY - 8 ? above : below
        return NSPoint(
            x: min(max(mouse.x - 24, visible.minX + 8), visible.maxX - size.width - 8),
            y: min(max(y, visible.minY + 8), visible.maxY - size.height - 8))
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let mask = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        mask.resizingMode = .stretch
        return mask
    }
}
