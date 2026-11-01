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
    public var choices: Choices {
        var profiles: [(target: Target, lastActive: Date?)] = []
        var browsers: [Target] = []
        var denied: [Browser] = []
        for entry in entries {
            switch entry.profiles {
            case .loaded(let list) where !list.isEmpty:
                profiles += list.map { (.profile(entry.browser, $0), $0.lastActive) }
            case .denied:
                denied.append(entry.browser)
                browsers.append(.browser(entry.browser))
            default:
                browsers.append(.browser(entry.browser))
            }
        }
        let recent = profiles.indices
            .filter { profiles[$0].lastActive != nil }
            .max { profiles[$0].lastActive! < profiles[$1].lastActive! }
        return Choices(targets: profiles.map(\.target) + browsers, preselected: recent ?? 0, denied: denied)
    }
}
