import AppKit
import BrowserPickerCore

/// Opens URLs in a browser chosen explicitly. Since this app is the default
/// browser, `NSWorkspace.open(url)` would hand an http(s) link straight back
/// to it, so it is only ever used for other schemes.
struct Launcher {
    let journal: Journal

    private static let fallbackBrowsers = ["com.google.Chrome", "com.apple.Safari"]

    func open(_ url: URL) {
        // A file goes to a browser too: as default browser, the app may also be
        // the HTML file handler, and handing the file back to macOS would loop.
        guard url.scheme == "http" || url.scheme == "https" || url.isFileURL else {
            NSWorkspace.shared.open(url)
            return
        }
        openInFallbackBrowser(url, candidates: Self.fallbackBrowsers)
    }

    /// Tries each browser in turn so that a link is never lost.
    private func openInFallbackBrowser(_ url: URL, candidates: [String]) {
        guard let bundleID = candidates.first else {
            journal.record("error: no browser could open \(url.absoluteString)")
            return
        }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            openInFallbackBrowser(url, candidates: Array(candidates.dropFirst()))
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: .init()) { _, error in
            guard let error else {
                journal.record("opened \(url.absoluteString) in \(bundleID)")
                return
            }
            journal.record("error: \(bundleID) failed to open \(url.absoluteString): \(error.localizedDescription)")
            DispatchQueue.main.async {
                openInFallbackBrowser(url, candidates: Array(candidates.dropFirst()))
            }
        }
    }
}
