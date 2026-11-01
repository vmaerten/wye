import AppKit
import BrowserPickerCore

/// Everything the window shows, read once when it opens.
struct Snapshot {
    let home: URL
    let version: String
    let isDefaultBrowser: Bool
    let catalog: Catalog
    let rules: RuleFile
    let journalLines: [String]

    @MainActor
    static func load(journal: Journal) -> Snapshot {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let handler = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        return Snapshot(
            home: home,
            version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?",
            isDefaultBrowser: handler.flatMap { Bundle(url: $0)?.bundleIdentifier } == Bundle.main.bundleIdentifier,
            catalog: Catalog.load(home: home) { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil },
            rules: RuleFile.load(home: home),
            journalLines: journal.recentLines(limit: 200))
    }

    var unknownTargetRules: [Rule] {
        rules.rules.filter { catalog.resolve($0.target) == nil }
    }

    var deniedBrowsers: [Browser] {
        catalog.entries.filter { $0.profiles == .denied }.map(\.browser)
    }

    var rulesPath: String {
        (rules.source ?? RuleFile.candidates(home: home)[0]).path
            .replacingOccurrences(of: home.path, with: "~")
    }
}

enum SystemSettings {
    static func openDefaultBrowser() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
    }

    static func openFilesAndFolders() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")!)
    }
}
