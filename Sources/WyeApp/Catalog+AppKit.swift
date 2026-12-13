import AppKit
import WyeCore

extension Catalog {
    /// The known browsers LaunchServices finds installed, with their profiles.
    static func loadInstalled(home: URL) -> Catalog {
        load(home: home) { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
    }
}
