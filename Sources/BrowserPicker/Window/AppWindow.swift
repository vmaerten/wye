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
        if window != nil {
            refresh()
        } else {
            let view = WindowView(snapshot: Snapshot.load(journal: journal), model: model)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 680, height: 780),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            // The content carries the title; the bar keeps it for ⌘Tab and the Window menu.
            window.title = "Wye"
            window.titleVisibility = .hidden
            window.contentViewController = NSHostingController(rootView: view)
            window.setContentSize(NSSize(width: 680, height: 780))
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    /// Read everything again when the window comes back to the front, for
    /// instance after granting access to Chrome's data in System Settings.
    func windowDidBecomeKey(_ notification: Notification) {
        refresh()
    }

    // In place: a new content view controller would shrink the window.
    private func refresh() {
        let hosting = window?.contentViewController as? NSHostingController<WindowView>
        hosting?.rootView = WindowView(snapshot: Snapshot.load(journal: journal), model: model)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
