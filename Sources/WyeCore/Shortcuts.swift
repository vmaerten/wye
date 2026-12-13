import Foundation

/// Modifier keys, without AppKit so the rules file can name them.
public struct Modifiers: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let shift = Modifiers(rawValue: 1 << 0)
    public static let control = Modifiers(rawValue: 1 << 1)
    public static let option = Modifiers(rawValue: 1 << 2)
    public static let command = Modifiers(rawValue: 1 << 3)
    public static let function = Modifiers(rawValue: 1 << 4)

    static let names: [String: Modifiers] = [
        "shift": .shift, "ctrl": .control, "control": .control, "option": .option, "alt": .option,
        "cmd": .command, "command": .command, "fn": .function,
    ]

    /// `cmd+option`; nil when a part is not a modifier.
    static func parse(_ text: String) -> Modifiers? {
        var modifiers: Modifiers = []
        for part in text.lowercased().split(separator: "+", omittingEmptySubsequences: false) {
            guard let modifier = names[String(part)] else { return nil }
            modifiers.insert(modifier)
        }
        return modifiers
    }

    /// `⌘⌥`, in the order macOS menus write them.
    public var symbols: [String] {
        [(Modifiers.function, "fn"), (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
            .filter { contains($0.0) }.map(\.1)
    }
}

/// A letter typed with modifiers, such as ⌘C.
public struct KeyCombo: Sendable, Hashable {
    public let modifiers: Modifiers
    /// Lowercase letter, as the key types it on the current layout.
    public let key: Character

    public init(modifiers: Modifiers, key: Character) {
        self.modifiers = modifiers
        self.key = key
    }

    /// `⌘`, `C`.
    public var symbols: [String] {
        modifiers.symbols + [key.uppercased()]
    }
}

/// A letter that picks a target in the popup, from `@key <target> <letter>`.
public struct TargetKey: Sendable, Equatable {
    public let line: Int
    public let target: String
    public let key: Character
}

/// The popup's keys and the click that forces it, from `@key` lines.
public struct Shortcuts: Sendable, Equatable {
    public var privateWindow: Modifiers = .shift
    public var background: Modifiers = .option
    public var copy = KeyCombo(modifiers: .command, key: "c")
    /// Any of these held while clicking a link skips the rules. fn as in
    /// Velja; terminals open links with ⌘-click and Rex keeps ⌘⇧-click for
    /// its preview, hence ⌘⌥; ⌥ alone would clash with Slack's ⌥-click.
    public var forcePopup: [Modifiers] = [.function, .shift, [.command, .option]]
    public var targetKeys: [TargetKey] = []

    public init() {}

    public func forcesPopup(_ held: Modifiers) -> Bool {
        forcePopup.contains { held.isSuperset(of: $0) }
    }

    /// The letter of each target the popup lists, by index. A target the
    /// catalog does not know keeps only its digit.
    public func letters(for targets: [Target], catalog: Catalog) -> [Int: Character] {
        var letters: [Int: Character] = [:]
        for targetKey in targetKeys {
            guard let target = catalog.resolve(targetKey.target),
                  let index = targets.firstIndex(of: target) else { continue }
            letters[index] = targetKey.key
        }
        return letters
    }
}

extension Shortcuts {
    /// Reads `@key <action> <keys>`; returns why the line was ignored, if it was.
    mutating func apply(_ arguments: String, line: Int) -> String? {
        let words = arguments.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count >= 2 else { return "@key attend une action ou une cible, puis une touche" }
        // Only force-popup takes several keys; a target's name may hold spaces.
        let name = words[0] == "force-popup" ? words[0] : words.dropLast().joined(separator: " ")
        let value = words.last!
        switch name {
        case "private", "background":
            guard let modifiers = Modifiers.parse(value), modifiers.rawValue.nonzeroBitCount == 1,
                  modifiers != .function else {
                return "\(name) attend une touche parmi shift, ctrl, option, cmd, pas \(value)"
            }
            if name == "private" { privateWindow = modifiers } else { background = modifiers }
        case "copy":
            guard let combo = Self.combo(value) else { return "copy attend des modificateurs et une lettre, comme cmd+c, pas \(value)" }
            if let taken = targetKeys.first(where: { $0.key == combo.key }), combo.modifiers.isEmpty {
                return "\(combo.key) choisit déjà « \(taken.target) »"
            }
            copy = combo
        case "force-popup":
            let combos = words.dropFirst().map { Modifiers.parse($0) }
            guard !combos.contains(where: { $0 == nil || $0!.isEmpty }) else {
                return "force-popup attend des modificateurs, comme fn shift cmd+option"
            }
            forcePopup = combos.map { $0! }
        default:
            guard value.count == 1, let key = value.lowercased().first, key.isLetter, key.isASCII else {
                return "la touche de « \(name) » doit être une lettre, pas \(value)"
            }
            if let taken = targetKeys.first(where: { $0.key == key }) {
                return "\(key) choisit déjà « \(taken.target) » (ligne \(taken.line))"
            }
            if copy.modifiers.isEmpty && copy.key == key {
                return "\(key) copie déjà le lien"
            }
            targetKeys.append(TargetKey(line: line, target: name, key: key))
        }
        return nil
    }

    private static func combo(_ text: String) -> KeyCombo? {
        let parts = text.lowercased().split(separator: "+").map(String.init)
        guard let last = parts.last, last.count == 1, let key = last.first, key.isLetter, key.isASCII,
              let modifiers = Modifiers.parse(parts.dropLast().joined(separator: "+")) ?? (parts.count == 1 ? [] : nil)
        else { return nil }
        return KeyCombo(modifiers: modifiers, key: key)
    }
}
