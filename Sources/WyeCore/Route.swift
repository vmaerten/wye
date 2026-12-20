import Foundation

/// What the app does with a link, and why: the path the app takes and the one
/// the window's URL tester shows.
public struct Route: Sendable, Equatable {
    /// Why the rules led to the action.
    public enum Reason: Sendable, Equatable {
        case rule(Rule)
        /// A rule matched but names a target the catalog does not know.
        case unknownTarget(Rule)
        case noRule
        /// A modifier held while clicking forced the popup.
        case forced
        /// Neither http nor https: the rules do not apply.
        case notWeb
    }

    public enum Action: Sendable, Equatable {
        /// By a rule, or as the popup's only choice.
        case open(Target)
        case ask(Choices)
        /// Chrome or Safari, when there is nothing to choose from.
        case fallback
    }

    /// The link once cleaned.
    public let url: URL
    public let reason: Reason
    public let action: Action

    /// The text the globs are matched against.
    public var matchText: String { RuleFile.matchText(for: url) }

    /// The rule that matched, if any.
    public var rule: Rule? {
        switch reason {
        case .rule(let rule), .unknownTarget(let rule): rule
        case .noRule, .forced, .notWeb: nil
        }
    }
}

extension RuleFile {
    /// A rule whose target does not exist opens the popup; the next rule is
    /// not tried, so that a typo never sends a link to the wrong profile.
    public func route(_ url: URL, held: Modifiers = [], catalog: Catalog) -> Route {
        guard url.isWebLink else { return Route(url: url, reason: .notWeb, action: .fallback) }
        let cleaned = URLCleaner.clean(url, settings: settings)
        let reason: Route.Reason
        if shortcuts.forcesPopup(held) {
            reason = .forced
        } else if let rule = firstMatch(for: cleaned) {
            if let target = catalog.resolve(rule.target) {
                return Route(url: cleaned, reason: .rule(rule), action: .open(target))
            }
            reason = .unknownTarget(rule)
        } else {
            reason = .noRule
        }
        return ask(cleaned, reason: reason, catalog: catalog)
    }

    /// A single choice needs no question.
    private func ask(_ url: URL, reason: Route.Reason, catalog: Catalog) -> Route {
        let choices = choices(catalog: catalog)
        let action: Route.Action = switch choices.targets.count {
        case 0: .fallback
        case 1: .open(choices.targets[0])
        default: .ask(choices)
        }
        return Route(url: url, reason: reason, action: action)
    }
}
