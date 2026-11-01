import AppKit
import BrowserPickerCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let journal = Journal()
    private lazy var launcher = Launcher(journal: journal)
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private lazy var popup = Popup(launcher: launcher, journal: journal, home: home)
    private lazy var window = AppWindow(journal: journal)
    private var receivedLink = false

    // Registered before launch finishes: the URL that launched the app arrives
    // before applicationDidFinishLaunching. Each URL comes in its own event.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL))
    }

    /// Launched by hand rather than by a link: show the window.
    func applicationDidFinishLaunching(_ notification: Notification) {
        if !receivedLink {
            window.show()
        }
    }

    /// Launched again by hand while already running.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.show()
        return false
    }

    /// An HTML file opened with the app (declared only so macOS lists it as a browser).
    func application(_ application: NSApplication, open urls: [URL]) {
        receivedLink = true
        for url in urls {
            journal.record("received \(url.absoluteString)")
            route(url)
        }
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        receivedLink = true
        guard let raw = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else { return }
        journal.record("received \(raw)")
        guard let url = URL(string: raw) else {
            journal.record("error: not a URL: \(raw)")
            return
        }
        route(url)
    }

    /// fn as in Velja, or ⇧, held while clicking the link skips the rules.
    /// Terminals open links with ⌘-click and Rex keeps ⌘⇧-click for its own
    /// preview, so ⌘⌥ works too; ⌥ alone would clash with Slack's ⌥-click.
    private static func forcesPopup(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.contains(.function) || flags.contains(.shift) || flags.isSuperset(of: [.command, .option])
    }

    private func route(_ received: URL) {
        guard received.scheme == "http" || received.scheme == "https" else {
            launcher.openInFallbackBrowser(received)
            return
        }
        // Read afresh for each link: editing the rules or a profile needs no reload.
        let rules = RuleFile.load(home: home)
        let catalog = Catalog.load(home: home) { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
        let url = URLCleaner.clean(received, settings: rules.settings)
        if url != received {
            journal.record("cleaned into \(url.absoluteString)")
        }

        if Self.forcesPopup(NSEvent.modifierFlags) {
            journal.record("modifier held: popup forced")
            popup.ask(url, unknownRule: nil, catalog: catalog)
            return
        }

        switch rules.decide(url, catalog: catalog) {
        case .open(let target, let rule):
            journal.record("rule line \(rule.line) \(rule.pattern) -> \(target)")
            launcher.open(url, in: target)
        case .ask(let unknownTarget):
            if let rule = unknownTarget {
                journal.record("rule line \(rule.line) \(rule.pattern) -> unknown target \(rule.target)")
            } else {
                journal.record("no rule")
            }
            popup.ask(url, unknownRule: unknownTarget, catalog: catalog)
        }
    }
}
