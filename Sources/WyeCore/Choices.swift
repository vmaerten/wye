import Foundation

/// What the popup offers, in a stable order so that number keys do not move:
/// every profile in each browser's own order, then browsers without profiles.
public struct Choices: Sendable, Equatable {
    public let targets: [Target]
    /// The most recently used profile, which Return opens.
    public let preselected: Int
    /// Browsers whose profiles macOS refused to let the app read.
    public let denied: [Browser]
}

extension Catalog {
    public var choices: Choices { choices(hiding: []) }

    /// Leaves out the hidden targets; a hidden browser hides all its profiles.
    public func choices(hiding hidden: [Target]) -> Choices {
        func isHidden(_ target: Target) -> Bool {
            hidden.contains(target) || hidden.contains(.browser(target.browser))
        }
        var profiles: [(target: Target, lastActive: Date?)] = []
        var browsers: [Target] = []
        var denied: [Browser] = []
        for entry in entries {
            switch entry.profiles {
            case .loaded(let list) where !list.isEmpty:
                profiles += list.map { (Target.profile(entry.browser, $0), $0.lastActive) }
                    .filter { !isHidden($0.target) }
            case .denied:
                guard !isHidden(.browser(entry.browser)) else { continue }
                denied.append(entry.browser)
                browsers.append(.browser(entry.browser))
            default:
                guard !isHidden(.browser(entry.browser)) else { continue }
                browsers.append(.browser(entry.browser))
            }
        }
        let recent = profiles.indices
            .filter { profiles[$0].lastActive != nil }
            .max { profiles[$0].lastActive! < profiles[$1].lastActive! }
        return Choices(targets: profiles.map(\.target) + browsers, preselected: recent ?? 0, denied: denied)
    }
}
