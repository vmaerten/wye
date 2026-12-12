import Foundation

/// Where a link can be opened.
public enum Target: Sendable, Equatable, CustomStringConvertible {
    case profile(Browser, Profile)
    case browser(Browser)

    public var browser: Browser {
        switch self {
        case .profile(let browser, _), .browser(let browser): browser
        }
    }

    public var description: String {
        switch self {
        case .profile(let browser, let profile): "\(browser.name):\(profile.name) (\(profile.directory))"
        case .browser(let browser): browser.name
        }
    }
}

/// The installed browsers and their profiles, read afresh for each link.
public struct Catalog: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        public let browser: Browser
        public let profiles: ProfileList

        public init(browser: Browser, profiles: ProfileList) {
            self.browser = browser
            self.profiles = profiles
        }
    }

    public let entries: [Entry]

    public init(entries: [Entry]) {
        self.entries = entries
    }

    public static func load(home: URL, isInstalled: (String) -> Bool) -> Catalog {
        Catalog(entries: Browser.known
            .filter { isInstalled($0.bundleID) }
            .map { Entry(browser: $0, profiles: $0.profiles(home: home)) })
    }

    /// Resolves a rule's target: `Browser:Profile`, or a bare name, which is
    /// a Chrome profile's display name first, then a browser name.
    public func resolve(_ name: String) -> Target? {
        if let colon = name.firstIndex(of: ":"),
           let entry = entry(named: String(name[..<colon])) {
            let profileName = String(name[name.index(after: colon)...])
            return profile(named: profileName, in: entry).map { .profile(entry.browser, $0) }
        }
        if let chrome = entry(named: "Chrome"), let profile = profile(named: name, in: chrome) {
            return .profile(chrome.browser, profile)
        }
        return entry(named: name).map { .browser($0.browser) }
    }

    /// Browsers whose profiles macOS refused to let the app read.
    public var deniedBrowsers: [Browser] {
        entries.filter { $0.profiles == .denied }.map(\.browser)
    }

    private func entry(named name: String) -> Entry? {
        entries.first { $0.browser.name == name }
    }

    private func profile(named name: String, in entry: Entry) -> Profile? {
        guard case .loaded(let profiles) = entry.profiles else { return nil }
        return profiles.first { $0.name == name }
    }
}
