import AppKit
import BrowserPickerCore
import SwiftUI

/// The read-only window shown when the app is launched without a link. It
/// changes nothing: the rules file stays the single source of truth.
@MainActor
final class AppWindow: NSObject, NSWindowDelegate {
    private let journal: Journal
    private var window: NSWindow?
    private let model = WindowView.Model()

    init(journal: Journal) {
        self.journal = journal
    }

    func show() {
        // The app has no Dock icon; give it one while the window is open so
        // that it can be found with ⌘Tab.
        NSApp.setActivationPolicy(.regular)
        let view = WindowView(snapshot: Snapshot.load(journal: journal), model: model)
        if let window {
            window.contentViewController = NSHostingController(rootView: view)
        } else {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 860, height: 560),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            window.title = "browser-picker"
            window.contentViewController = NSHostingController(rootView: view)
            window.setContentSize(NSSize(width: 860, height: 560))
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
