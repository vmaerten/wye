import Foundation

/// Why a line of the rules file is ignored or cannot work.
public struct Problem: Sendable, Equatable, CustomStringConvertible {
    /// Nil when the whole file is at fault.
    public let line: Int?
    public let message: String

    public init(line: Int?, _ message: String) {
        self.line = line
        self.message = message
    }

    public var description: String {
        line.map { "ligne \($0) : \(message)" } ?? message
    }
}

/// A target left out of the popup, from `@hide <target>`.
public struct HiddenTarget: Sendable, Equatable {
    public let line: Int
    public let target: String
}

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
    public var hidden: [HiddenTarget] = []
    /// Lines that were ignored, and why; never fatal.
    public var problems: [Problem] = []
    /// The file that was read, if any.
    public var source: URL?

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
        guard let file = load(url: url) else {
            var file = RuleFile()
            file.problems = [Problem(line: nil, "fichier illisible")]
            file.source = url
            return file
        }
        return file
    }

    /// Nil when the file cannot be read.
    public static func load(url: URL) -> RuleFile? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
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
            if line.hasPrefix("@") {
                let directive = line.prefix { !$0.isWhitespace }
                let arguments = line.dropFirst(directive.count).trimmingCharacters(in: .whitespaces)
                switch directive {
                case "@hide":
                    if arguments.isEmpty {
                        file.problems.append(Problem(line: number, "@hide attend une cible"))
                    } else {
                        file.hidden.append(HiddenTarget(line: number, target: arguments))
                    }
                case "@key":
                    if let problem = file.shortcuts.apply(arguments, line: number) {
                        file.problems.append(Problem(line: number, problem))
                    } else if let action = arguments.split(whereSeparator: \.isWhitespace).first,
                              action == "private" || action == "background" {
                        modifierLines.append(number)
                    }
                default:
                    if let setting = Setting(rawValue: String(line.dropFirst())) {
                        file.settings.insert(setting)
                    } else {
                        file.problems.append(Problem(line: number, "réglage inconnu \(line)"))
                    }
                }
                continue
            }
            guard let space = line.firstIndex(where: \.isWhitespace) else {
                file.problems.append(Problem(line: number, "pas de cible après \(line)"))
                continue
            }
            let target = line[space...].trimmingCharacters(in: .whitespaces)
            file.rules.append(Rule(line: number, pattern: String(line[..<space]), target: target))
        }
        // Checked at the end so that the two can be swapped in either order.
        if file.shortcuts.privateWindow == file.shortcuts.background {
            let symbol = file.shortcuts.privateWindow.symbols.joined()
            file.problems.append(Problem(
                line: modifierLines.max(), "\(symbol) ne peut pas ouvrir à la fois en navigation privée et en arrière-plan"))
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

    /// The rule that matched, if any.
    public var rule: Rule? {
        switch self {
        case .open(_, let rule): rule
        case .ask(let rule): rule
        }
    }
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

extension RuleFile {
    /// Everything that keeps a line from working: the reading problems, then
    /// targets the catalog does not know, by line.
    public func check(catalog: Catalog) -> [Problem] {
        // Unreadable profiles make every profile name look unknown.
        let denied = catalog.deniedBrowsers.map(\.name)
        let hint = denied.isEmpty ? "" : " (profils de \(denied.joined(separator: ", ")) illisibles)"
        let references = rules.map { (line: $0.line, target: $0.target, prefix: "") }
            + shortcuts.targetKeys.map { (line: $0.line, target: $0.target, prefix: "@key : ") }
            + hidden.map { (line: $0.line, target: $0.target, prefix: "@hide : ") }
        let unknown = references.filter { catalog.resolve($0.target) == nil }
            .map { Problem(line: $0.line, "\($0.prefix)cible « \($0.target) » introuvable\(hint)") }
        return (problems + unknown).sorted { ($0.line ?? 0) < ($1.line ?? 0) }
    }
}

extension RuleFile {
    /// What the popup offers, without the `@hide` targets.
    public func choices(catalog: Catalog) -> Choices {
        catalog.choices(hiding: hidden.compactMap { catalog.resolve($0.target) })
    }
}
