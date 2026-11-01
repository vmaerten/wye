import Foundation

/// Every step the app takes with a link, for the window's URL tester.
public struct Explanation: Sendable, Equatable {
    public let cleaned: URL
    /// The text the globs are matched against.
    public let matchText: String
    public let decision: Decision
}

extension RuleFile {
    public func explain(_ url: URL, catalog: Catalog) -> Explanation {
        let cleaned = URLCleaner.clean(url, settings: settings)
        return Explanation(cleaned: cleaned, matchText: Self.matchText(for: cleaned), decision: decide(cleaned, catalog: catalog))
    }
}
