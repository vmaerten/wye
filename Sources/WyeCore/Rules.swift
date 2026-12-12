import Foundation

public struct Rule: Sendable, Equatable {
    public let line: Int
    public let pattern: String
    public let target: String
}

/// Global settings, written `@<name>` on their own line in the rules file.
public enum Setting: String, Sendable, CaseIterable {
    case stripTrackers = "strip-trackers"
    case unwrapRedirects = "unwrap-redirects"
    case forceHTTPS = "force-https"
}

/// The parsed rules file, `<glob> <target>` per line.
public struct RuleFile: Sendable, Equatable {
    public var rules: [Rule] = []
    public var settings: Set<Setting> = []
    public var shortcuts = Shortcuts()
    /// Lines that were ignored, and why; never fatal.
    public var problems: [String] = []
    /// The file that was read, if any.
    public var source: URL?

    public init(rules: [Rule] = [], settings: Set<Setting> = [], problems: [String] = [], source: URL? = nil) {
        self.rules = rules
        self.settings = settings
        self.problems = problems
        self.source = source
    }

    /// `~/.config/wye/rules.conf`, else the file the shell script used.
    public static func candidates(home: URL) -> [URL] {
        [home.appending(path: ".config/wye/rules.conf"),
         home.appending(path: ".config/chrome-profiles.conf")]
    }

    /// A missing or unreadable file means no rules: every link goes to the popup.
    public static func load(home: URL) -> RuleFile {
        guard let url = candidates(home: home).first(where: { FileManager.default.fileExists(atPath: $0.path) }) else {
            return RuleFile()
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            return RuleFile(problems: ["\(url.path) could not be read"], source: url)
        }
        var file = parse(text)
        file.source = url
        return file
    }

    public static func parse(_ text: String) -> RuleFile {
        var file = RuleFile()
        var modifierLines: [Int] = []
        for (index, raw) in text.components(separatedBy: .newlines).enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let number = index + 1
            if line.isEmpty || line.hasPrefix("#") { continue }
            if line.hasPrefix("@key ") || line == "@key" {
                if let problem = file.shortcuts.apply(String(line.dropFirst(4)), line: number) {
                    file.problems.append("line \(number): \(problem)")
                } else if let action = line.split(whereSeparator: \.isWhitespace).dropFirst().first,
                          action == "private" || action == "background" {
                    modifierLines.append(number)
                }
                continue
            }
            if line.hasPrefix("@") {
                if let setting = Setting(rawValue: String(line.dropFirst())) {
                    file.settings.insert(setting)
                } else {
                    file.problems.append("line \(number): unknown setting \(line)")
                }
                continue
            }
            guard let space = line.firstIndex(where: \.isWhitespace) else {
                file.problems.append("line \(number): no target after \(line)")
                continue
            }
            let target = line[space...].trimmingCharacters(in: .whitespaces)
            file.rules.append(Rule(line: number, pattern: String(line[..<space]), target: target))
        }
        // Checked at the end so that the two can be swapped in either order.
        if file.shortcuts.privateWindow == file.shortcuts.background {
            let symbol = file.shortcuts.privateWindow.symbols.joined()
            file.problems.append("line \(modifierLines.max() ?? 0): \(symbol) cannot both open a private window and in the background")
            file.shortcuts.privateWindow = Shortcuts().privateWindow
            file.shortcuts.background = Shortcuts().background
        }
        return file
    }

    /// The first rule whose glob matches, like `[[ $url == $glob ]]` in bash:
    /// `*` also matches `/`.
    public func firstMatch(for url: URL) -> Rule? {
        let text = Self.matchText(for: url)
        return rules.first { fnmatch($0.pattern, text, 0) == 0 }
    }

    /// The URL without its scheme, host in lowercase, the rest as written.
    static func matchText(for url: URL) -> String {
        var text = url.absoluteString
        if let separator = text.range(of: "://") {
            text = String(text[separator.upperBound...])
        }
        let hostEnd = text.firstIndex { "/?#".contains($0) } ?? text.endIndex
        return text[..<hostEnd].lowercased() + text[hostEnd...]
    }
}

/// What to do with a link once the rules have been applied.
public enum Decision: Sendable, Equatable {
    case open(Target, rule: Rule)
    case ask(unknownTarget: Rule?)
}

extension RuleFile {
    /// A rule whose target does not exist opens the popup; the next rule is
    /// not tried, so that a typo never sends a link to the wrong profile.
    public func decide(_ url: URL, catalog: Catalog) -> Decision {
        guard let rule = firstMatch(for: url) else { return .ask(unknownTarget: nil) }
        guard let target = catalog.resolve(rule.target) else { return .ask(unknownTarget: rule) }
        return .open(target, rule: rule)
    }
}
