import AppKit
import WyeCore

/// Asks where to open links no rule decided. Links arriving within a short
/// delay share one popup: macOS delivers `open a b c` as separate events.
@MainActor
final class Popup {
    private struct Request {
        var urls: [URL]
        var unknownRule: Rule?
        let choices: Choices
        let shortcuts: Shortcuts
        /// Letters from `@key`, by target index.
        let letters: [Int: Character]
    }

    private static let groupingDelay: Duration = .milliseconds(150)
    private static let width = Wye.Picker.width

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
    private var footerLabels: [(Modifiers, NSTextField)] = []
    private var keyMonitor: Any?
    private var flagsMonitor: Any?
    private var clickMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    init(launcher: Launcher, journal: Journal, home: URL) {
        self.launcher = launcher
        self.journal = journal
        self.home = home
    }

    func ask(_ url: URL, unknownRule: Rule?, rules: RuleFile, catalog: Catalog) {
        if request == nil {
            let choices = rules.choices(catalog: catalog)
            let shortcuts = rules.shortcuts
            // A single choice needs no question.
            guard choices.targets.count > 1 else {
                if let only = choices.targets.first {
                    launcher.open(url, in: only)
                } else {
                    launcher.openInFallbackBrowser(url)
                }
                return
            }
            request = Request(
                urls: [], unknownRule: unknownRule, choices: choices, shortcuts: shortcuts,
                letters: shortcuts.letters(for: choices.targets, catalog: catalog))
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

    /// ⇧ opens a private window, ⌥ leaves the link's app in the foreground,
    /// unless `@key` says otherwise.
    private func pick(_ index: Int, modifiers: Modifiers) {
        guard let request, request.choices.targets.indices.contains(index) else { return }
        let target = request.choices.targets[index]
        let options = Launcher.Options(
            privateWindow: modifiers.isSuperset(of: request.shortcuts.privateWindow),
            inBackground: modifiers.isSuperset(of: request.shortcuts.background))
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
        guard let request else { return false }
        let count = request.choices.targets.count
        let shortcuts = request.shortcuts
        // Arrow keys carry fn: only the modifiers someone holds count.
        let held = Modifiers(event.modifierFlags).subtracting(.function)
        // The letter on the key, whatever the layout and the modifiers held.
        let typed = event.characters(byApplyingModifiers: [])?.lowercased().first
        if held == shortcuts.copy.modifiers && typed == shortcuts.copy.key {
            copy()
            return true
        }
        switch event.keyCode {
        case 53: cancel("escape")
        case 36, 76: pick(selected, modifiers: held)
        case 125: selected = (selected + 1) % count
        case 126: selected = (selected - 1 + count) % count
        case 48: selected = (selected + (held.contains(.shift) ? count - 1 : 1)) % count
        default:
            // Other combinations, such as ⌘Q, are not the popup's.
            guard held.subtracting(shortcuts.privateWindow.union(shortcuts.background)).isEmpty else { return false }
            if let index = Self.digitKeyCodes[event.keyCode] {
                pick(index, modifiers: held)
            } else if let index = request.letters.first(where: { $0.value == typed })?.key {
                pick(index, modifiers: held)
            } else {
                return false
            }
        }
        return true
    }

    /// The held modifier's hint stands out: the next pick will use it.
    private func updateFooter(_ flags: NSEvent.ModifierFlags) {
        let modifiers = Modifiers(flags)
        for (flag, label) in footerLabels {
            let held = modifiers.isSuperset(of: flag)
            label.textColor = held ? Wye.Palette.ink : Wye.Palette.inkMuted
            label.font = held ? .systemFont(ofSize: 11, weight: .semibold) : Wye.TypeStyle.secondary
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
        footerLabels = []
        clickMonitor = nil
        resignObserver = nil
        panel?.orderOut(nil)
        panel = nil
        rows = []
        request = nil
    }

    private func makeContent(for request: Request) -> NSView {
        rows = request.choices.targets.enumerated().map { index, target in
            // Rows past 9 without a letter have no key.
            let key = request.letters[index].map { $0.uppercased() } ?? (index < 9 ? "\(index + 1)" : nil)
            let row = PickerRow(target: target, key: key, home: home)
            row.onHover = { [weak self] in self?.selected = index }
            row.onPick = { [weak self] in self?.pick(index, modifiers: Modifiers(NSEvent.modifierFlags)) }
            return row
        }
        selected = rows.indices.contains(selected) && panel != nil ? selected : request.choices.preselected

        // The banner sits between the header and the list, never below it.
        var views: [NSView] = [header(for: request.urls)]
        if let rule = request.unknownRule {
            views.append(BannerView(
                symbol: "exclamationmark.triangle.fill",
                text: ["Règle ", rule.pattern, " → cible ", rule.target, " introuvable"]))
        }
        for browser in request.choices.denied {
            views.append(BannerView(
                symbol: "lock.fill", text: ["Lecture des profils \(browser.name) refusée"],
                action: ("Ouvrir Accès complet au disque", { [weak self] in
                    SystemSettings.openFullDiskAccess()
                    self?.cancel("privacy settings opened")
                })))
        }
        views += [list(), footer(request.shortcuts)]

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = Wye.Space.s2
        let inset = Wye.Space.s2
        stack.edgeInsets = NSEdgeInsets(top: inset, left: inset, bottom: inset, right: inset)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: Self.width).isActive = true
        for view in views {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -2 * inset).isActive = true
        }

        let background = NSVisualEffectView()
        background.material = .popover
        background.state = .active
        background.blendingMode = .behindWindow
        background.maskImage = Self.roundedMask(radius: Wye.Radius.lg)
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            stack.topAnchor.constraint(equalTo: background.topAnchor),
            background.widthAnchor.constraint(equalTo: stack.widthAnchor),
            background.heightAnchor.constraint(equalTo: stack.heightAnchor),
        ])
        return background
    }

    /// One URL: the host in bold, the rest dimmed, so the eye reads where the
    /// link goes first. Several: their count, since one pick opens them all.
    private func header(for urls: [URL]) -> NSView {
        let field: NSTextField
        if urls.count > 1 {
            field = NSTextField(labelWithString: "\(urls.count) liens")
            field.font = Wye.TypeStyle.headline
            field.textColor = Wye.Palette.ink
        } else {
            let text = urls[0].absoluteString.replacingOccurrences(of: "^https?://", with: "", options: .regularExpression)
            let hostEnd = text.firstIndex(of: "/") ?? text.endIndex
            let truncating = NSMutableParagraphStyle()
            truncating.lineBreakMode = .byTruncatingTail
            let value = NSMutableAttributedString(string: String(text[..<hostEnd]), attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: Wye.Palette.ink,
            ])
            value.append(NSAttributedString(string: String(text[hostEnd...]), attributes: [
                .font: Wye.TypeStyle.url,
                .foregroundColor: Wye.Palette.inkMuted,
            ]))
            value.addAttribute(.paragraphStyle, value: truncating, range: NSRange(location: 0, length: value.length))
            field = NSTextField(labelWithAttributedString: value)
        }
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = NSStackView(views: [field])
        stack.edgeInsets = NSEdgeInsets(top: Wye.Space.s1, left: Wye.Space.s2, bottom: 0, right: Wye.Space.s2)
        return stack
    }

    /// The rows, with a rule between profiles and browsers without profiles.
    private func list() -> NSView {
        guard let request else { return NSView() }
        var views: [NSView] = []
        var previousIsProfile = false
        for (row, target) in zip(rows, request.choices.targets) {
            let isProfile = if case .profile = target { true } else { false }
            if previousIsProfile && !isProfile {
                let line = LineView()
                let inset = NSStackView(views: [line])
                inset.edgeInsets = NSEdgeInsets(top: 2, left: Wye.Space.s2, bottom: 2, right: Wye.Space.s2)
                views.append(inset)
            }
            previousIsProfile = isProfile
            views.append(row)
        }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.spacing = 1
        for view in views {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        return stack
    }

    /// Only the modifiers that work, in a fixed order; `1` shows as `1`, never `⌘1`.
    private func footer(_ shortcuts: Shortcuts) -> NSView {
        let copy = shortcuts.copy
        let hints: [(keys: [String], label: String, flag: Modifiers)] = [
            (shortcuts.privateWindow.symbols, "privé", shortcuts.privateWindow),
            (shortcuts.background.symbols, "arrière-plan", shortcuts.background),
            (copy.modifiers.symbols + [copy.key.uppercased()], "copier", copy.modifiers),
            (["esc"], "annuler", []),
        ]
        footerLabels = []
        let items = hints.map { hint -> NSView in
            let label = NSTextField(labelWithString: hint.label)
            label.font = Wye.TypeStyle.secondary
            label.textColor = Wye.Palette.inkMuted
            if !hint.flag.isEmpty { footerLabels.append((hint.flag, label)) }
            let item = NSStackView(views: hint.keys.map { KeyCapView($0) } + [label])
            item.spacing = Wye.Space.s1
            return item
        }
        updateFooter(NSEvent.modifierFlags)
        let row = NSStackView(views: items)
        row.distribution = .equalSpacing
        row.spacing = 2
        row.edgeInsets = NSEdgeInsets(top: 0, left: Wye.Space.s1, bottom: 2, right: Wye.Space.s1)
        let line = LineView()
        let stack = NSStackView(views: [line, row])
        stack.orientation = .vertical
        stack.spacing = Wye.Space.s2
        for view in [line, row] {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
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
