import AppKit
import BrowserPickerCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let journal = Journal()
    private lazy var launcher = Launcher(journal: journal)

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
            launcher.open(url)
        }
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard let raw = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else { return }
        journal.record("received \(raw)")
        guard let url = URL(string: raw) else {
            journal.record("error: not a URL: \(raw)")
            return
        }
        launcher.open(url)
    }
}
