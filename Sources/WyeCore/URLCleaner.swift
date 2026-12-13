import Foundation

extension URL {
    /// An http or https link: what the rules route.
    public var isWebLink: Bool {
        ["http", "https"].contains(scheme?.lowercased())
    }
}

/// Rewrites a link before the rules see it, as enabled by the rules file's
/// settings: unwrap redirect links, then strip trackers, then force HTTPS.
public enum URLCleaner {
    public static func clean(_ url: URL, settings: Set<Setting>) -> URL {
        var url = url
        if settings.contains(.unwrapRedirects), let inner = unwrapped(url) { url = inner }
        if settings.contains(.stripTrackers) { url = strippingTrackers(url) }
        if settings.contains(.forceHTTPS) { url = forcingHTTPS(url) }
        return url
    }

    /// Only wrappers that carry their destination in the URL: no network.
    static func unwrapped(_ url: URL) -> URL? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased() else { return nil }
        let parameter: String
        if host.hasSuffix(".safelinks.protection.outlook.com") {
            parameter = "url"
        } else if host.wholeMatch(of: /(www\.)?google\.[a-z.]+/) != nil, components.path == "/url" {
            parameter = components.queryItems?.contains { $0.name == "q" } == true ? "q" : "url"
        } else {
            return nil
        }
        guard let value = components.queryItems?.first(where: { $0.name == parameter })?.value,
              let inner = URL(string: value), inner.isWebLink else { return nil }
        return inner
    }

    private static let trackers: Set<String> = [
        "fbclid", "gclid", "dclid", "msclkid", "mc_cid", "mc_eid", "igshid", "_hsenc", "_hsmi", "ref_src",
    ]

    static func strippingTrackers(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.percentEncodedQueryItems else { return url }
        let kept = items.filter { !$0.name.hasPrefix("utm_") && !trackers.contains($0.name) }
        guard kept.count != items.count else { return url }
        components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return components.url ?? url
    }

    /// Leaves local hosts and explicit ports alone: those are dev servers.
    static func forcingHTTPS(_ url: URL) -> URL {
        guard url.scheme?.lowercased() == "http",
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased(),
              components.port == nil, !isLocal(host) else { return url }
        components.scheme = "https"
        return components.url ?? url
    }

    private static func isLocal(_ host: String) -> Bool {
        host == "localhost" || host.hasSuffix(".localhost") || host.hasSuffix(".local") || host == "::1"
            || host.wholeMatch(of: /(127|10)\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+/) != nil
    }
}
