import AppKit
import WyeCore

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

    private func route(_ received: URL) {
        // Read afresh for each link: editing the rules or a profile needs no reload.
        let rules = RuleFile.load(home: home)
        let catalog = Catalog.loadInstalled(home: home)
        let route = rules.route(received, held: Modifiers(NSEvent.modifierFlags), catalog: catalog)
        if route.url != received {
            journal.record("cleaned into \(route.url.absoluteString)")
        }
        switch route.reason {
        case .rule(let rule): journal.record("rule line \(rule.line) \(rule.pattern) -> \(rule.target)")
        case .unknownTarget(let rule): journal.record("rule line \(rule.line) \(rule.pattern) -> unknown target \(rule.target)")
        case .noRule: journal.record("no rule")
        case .forced: journal.record("modifier held: popup forced")
        case .notWeb: break
        }

        switch route.action {
        case .open(let target):
            launcher.open(route.url, in: target)
        case .ask(let choices):
            popup.ask(route.url, choices: choices, unknownRule: route.rule, shortcuts: rules.shortcuts, catalog: catalog)
        case .fallback:
            launcher.openInFallbackBrowser(route.url)
        }
    }
}
