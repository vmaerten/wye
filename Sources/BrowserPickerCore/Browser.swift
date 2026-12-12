import Foundation

public struct Browser: Sendable, Equatable {
    public enum Family: Sendable, Equatable {
        /// Profiles listed in `<Application Support>/<dataDirectory>/Local State`.
        case chromium(dataDirectory: String)
        case profileless
    }

    /// Name used in rules, as in `Brave:Perso`.
    public let name: String
    public let bundleID: String
    public let family: Family
    /// Command-line argument opening a private window, when the browser has one.
    public let privateArgument: String?

    /// Browsers the app knows, in the order the popup lists the profileless ones.
    public static let known: [Browser] = [
        Browser(name: "Chrome", bundleID: "com.google.Chrome",
                family: .chromium(dataDirectory: "Google/Chrome"), privateArgument: "--incognito"),
        Browser(name: "Brave", bundleID: "com.brave.Browser",
                family: .chromium(dataDirectory: "BraveSoftware/Brave-Browser"), privateArgument: "--incognito"),
        Browser(name: "Edge", bundleID: "com.microsoft.edgemac",
                family: .chromium(dataDirectory: "Microsoft Edge"), privateArgument: "--inprivate"),
        Browser(name: "Vivaldi", bundleID: "com.vivaldi.Vivaldi",
                family: .chromium(dataDirectory: "Vivaldi"), privateArgument: "--incognito"),
        Browser(name: "Chromium", bundleID: "org.chromium.Chromium",
                family: .chromium(dataDirectory: "Chromium"), privateArgument: "--incognito"),
        Browser(name: "Helium", bundleID: "net.imput.helium",
                family: .chromium(dataDirectory: "net.imput.helium"), privateArgument: "--incognito"),
        Browser(name: "Safari", bundleID: "com.apple.Safari", family: .profileless, privateArgument: nil),
        Browser(name: "Firefox", bundleID: "org.mozilla.firefox", family: .profileless, privateArgument: "--private-window"),
        Browser(name: "Arc", bundleID: "company.thebrowser.Browser", family: .profileless, privateArgument: nil),
    ]
}
