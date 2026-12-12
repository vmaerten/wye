import Foundation

public struct Profile: Sendable, Equatable {
    /// Folder name, passed as `--profile-directory`, e.g. `Profile 2`.
    public let directory: String
    /// Name shown by the browser, used in rules.
    public let name: String
    public let email: String
    /// ARGB highlight color; nil when the browser has none.
    public let color: UInt32?
    public let lastActive: Date?
}

/// What could be learned about a browser's profiles.
public enum ProfileList: Sendable, Equatable {
    case loaded([Profile])
    /// Profileless browser, or no readable `Local State`.
    case none
    /// macOS refused to let the app read the browser's data.
    case denied
}

extension Browser {
    /// Profiles in the browser's own order, which stays stable so that the
    /// popup's number keys do not move from one link to the next.
    public func profiles(home: URL) -> ProfileList {
        guard case .chromium(let dataDirectory) = family else { return .none }
        let localState = home.appending(path: "Library/Application Support/\(dataDirectory)/Local State")
        let data: Data
        do {
            data = try Data(contentsOf: localState)
        } catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError {
            return .denied
        } catch {
            return .none
        }
        guard let profiles = try? Self.parseLocalState(data) else { return .none }
        return .loaded(profiles)
    }

    public func pictureURL(of profile: Profile, home: URL) -> URL? {
        guard case .chromium(let dataDirectory) = family else { return nil }
        return home.appending(path: "Library/Application Support/\(dataDirectory)/\(profile.directory)/Google Profile Picture.png")
    }

    static func parseLocalState(_ data: Data) throws -> [Profile] {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let state = try decoder.decode(LocalState.self, from: data)
        let cache = state.profile.infoCache
        let listed = (state.profile.profilesOrder ?? []).filter { cache[$0] != nil }
        let unlisted = cache.keys.filter { !listed.contains($0) }.sorted()
        return (listed + unlisted).compactMap { directory in
            guard let info = cache[directory] else { return nil }
            return Profile(
                directory: directory,
                name: info.name ?? directory,
                email: info.userName ?? "",
                // Chrome stores the color as a signed 32-bit integer.
                color: info.profileHighlightColor.flatMap { $0 == 0 ? nil : UInt32(truncatingIfNeeded: $0) },
                lastActive: info.activeTime.map { Date(timeIntervalSince1970: $0) })
        }
    }
}

extension [Profile] {
    /// The profile to preselect in the popup.
    public var mostRecent: Profile? {
        filter { $0.lastActive != nil }.max { $0.lastActive! < $1.lastActive! }
    }
}

// Mirrors the part of Chrome's `Local State` the app reads.
private struct LocalState: Decodable {
    struct ProfileSection: Decodable {
        let infoCache: [String: Info]
        let profilesOrder: [String]?
    }

    struct Info: Decodable {
        let name: String?
        let userName: String?
        let profileHighlightColor: Int64?
        let activeTime: Double?
    }

    let profile: ProfileSection
}
