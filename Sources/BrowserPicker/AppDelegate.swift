import AppKit
import BrowserPickerCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let journal = Journal()
    private lazy var launcher = Launcher(journal: journal)
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private lazy var popup = Popup(launcher: launcher, journal: journal, home: home)

    // Registered before launch finishes: the URL that launched the app arrives
    // before applicationDidFinishLaunching. Each URL comes in its own event.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL))
    }

    /// An HTML file opened with the app (declared only so macOS lists it as a browser).
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            journal.record("received \(url.absoluteString)")
            route(url)
        }
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard let raw = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else { return }
        journal.record("received \(raw)")
        guard let url = URL(string: raw) else {
            journal.record("error: not a URL: \(raw)")
            return
        }
        route(url)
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

        // fn (as in Velja) or ⇧ held while clicking the link skips the rules.
        // ⇧ because ⌘-click opens links in a terminal, and fn can sit far from ⌘.
        if !NSEvent.modifierFlags.intersection([.function, .shift]).isEmpty {
            journal.record("fn or shift held: popup forced")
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
