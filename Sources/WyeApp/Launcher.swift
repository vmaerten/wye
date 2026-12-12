import AppKit
import WyeCore

/// Opens URLs in a browser chosen explicitly. Since this app is the default
/// browser, `NSWorkspace.open(url)` would hand an http(s) link straight back
/// to it, so it is only ever used for other schemes.
@MainActor
struct Launcher {
    struct Options {
        var privateWindow = false
        var inBackground = false
    }

    let journal: Journal

    private static let fallbackBrowsers = ["com.google.Chrome", "com.apple.Safari"]

    func open(_ url: URL, in target: Target, options: Options = Options()) {
        let browser: Browser
        var arguments: [String] = []
        switch target {
        case .profile(let profileBrowser, let profile):
            browser = profileBrowser
            arguments.append("--profile-directory=\(profile.directory)")
        case .browser(let plainBrowser):
            browser = plainBrowser
        }
        if options.privateWindow {
            if let argument = browser.privateArgument {
                arguments.append(argument)
            } else {
                journal.record("\(browser.name) cannot be asked for a private window, opening a normal one")
            }
        }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleID) else {
            journal.record("error: \(browser.name) is not installed, falling back")
            openInFallbackBrowser(url)
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = !options.inBackground
        let completion: @Sendable (NSRunningApplication?, (any Error)?) -> Void = { [journal] _, error in
            guard let error else {
                journal.record("opened \(url.absoluteString) in \(target)")
                return
            }
            journal.record("error: \(target) failed to open \(url.absoluteString): \(error.localizedDescription)")
            DispatchQueue.main.async { Launcher(journal: journal).openInFallbackBrowser(url) }
        }
        if arguments.isEmpty {
            NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: configuration, completionHandler: completion)
        } else {
            // A running browser ignores launch arguments unless a new instance
            // is started; Chromium then hands them to the running one.
            configuration.createsNewApplicationInstance = true
            configuration.arguments = arguments + [url.absoluteString]
            if options.inBackground, let origin = NSWorkspace.shared.frontmostApplication,
               origin.bundleIdentifier != browser.bundleID {
                FocusKeeper.start(origin: origin, browser: browser, journal: journal)
            }
            NSWorkspace.shared.openApplication(at: appURL, configuration: configuration, completionHandler: completion)
        }
    }

    /// Chrome without a profile, then Safari: a link is never lost.
    func openInFallbackBrowser(_ url: URL) {
        // A file goes to a browser too: as default browser, the app may also be
        // the HTML file handler, and handing the file back to macOS would loop.
        guard url.scheme == "http" || url.scheme == "https" || url.isFileURL else {
            NSWorkspace.shared.open(url)
            return
        }
        openInFirstAvailable(url, candidates: Self.fallbackBrowsers)
    }

    private func openInFirstAvailable(_ url: URL, candidates: [String]) {
        guard let bundleID = candidates.first else {
            journal.record("error: no browser could open \(url.absoluteString)")
            return
        }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            openInFirstAvailable(url, candidates: Array(candidates.dropFirst()))
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: .init()) { [journal] _, error in
            guard let error else {
                journal.record("opened \(url.absoluteString) in \(bundleID)")
                return
            }
            journal.record("error: \(bundleID) failed to open \(url.absoluteString): \(error.localizedDescription)")
            DispatchQueue.main.async {
                Launcher(journal: journal).openInFirstAvailable(url, candidates: Array(candidates.dropFirst()))
            }
        }
    }
}

/// The running browser brings itself to the front when a new instance hands
/// it the link, whatever `activates` says: give the focus back once it has.
@MainActor
private final class FocusKeeper {
    /// Covers a cold start of the browser.
    private static let timeout: Duration = .seconds(5)

    private let origin: NSRunningApplication
    private let browser: Browser
    private let journal: Journal
    private var observer: (any NSObjectProtocol)?

    private init(origin: NSRunningApplication, browser: Browser, journal: Journal) {
        self.origin = origin
        self.browser = browser
        self.journal = journal
    }

    static func start(origin: NSRunningApplication, browser: Browser, journal: Journal) {
        let keeper = FocusKeeper(origin: origin, browser: browser, journal: journal)
        // The observer and the timeout keep the keeper alive until one of them stops it.
        keeper.observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { notification in
            let activated = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            MainActor.assumeIsolated { keeper.activated(activated) }
        }
        Task {
            try? await Task.sleep(for: timeout)
            keeper.stop()
        }
    }

    private func activated(_ bundleID: String?) {
        guard observer != nil, bundleID == browser.bundleID else { return }
        stop()
        origin.activate()
        journal.record("gave the focus back to \(origin.localizedName ?? "the link's app") after \(browser.name)")
    }

    private func stop() {
        observer.map(NSWorkspace.shared.notificationCenter.removeObserver)
        observer = nil
    }
}
