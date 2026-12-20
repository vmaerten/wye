import AppKit
import WyeCore
import SwiftUI

/// Everything Wye sees, top to bottom: state, URL tester, rules, profiles,
/// shortcuts and journal. Read only: actions open a setting or a file.
struct WindowView: View {
    /// State lives in an ObservableObject rather than `@State`: the macOS 26
    /// SDK implements `@State` as a macro whose plugin ships with Xcode only,
    /// and the app builds with the Command Line Tools.
    final class Model: ObservableObject {
        @Published var testURL = "https://github.com/acme/x?utm_source=slack"
    }

    let snapshot: Snapshot
    @ObservedObject var model: Model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Wye.Space.s6) {
                header
                InsetGroup(title: "État") { StatusList(snapshot: snapshot) }
                InsetGroup(title: "Tester une URL") { Tester(snapshot: snapshot, model: model, route: route) }
                RulesSection(snapshot: snapshot, matchedLine: matchedLine)
                InsetGroup(title: "Profils détectés") { ProfileList(snapshot: snapshot) }
                InsetGroup(title: "Raccourcis") { ShortcutList(shortcuts: snapshot.rules.shortcuts, catalog: snapshot.catalog) }
                JournalSection(lines: snapshot.journalLines)
            }
            .padding(Wye.Space.s6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(wye: Wye.Palette.window))
        .foregroundStyle(Color(wye: Wye.Palette.ink))
        .font(.wye(Wye.TypeStyle.body))
    }

    private var header: some View {
        HStack(spacing: Wye.Space.s3) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: Wye.Window.iconSize, height: Wye.Window.iconSize)
            VStack(alignment: .leading, spacing: 1) {
                Text("Wye").font(.wye(Wye.TypeStyle.title))
                Text("Version \(snapshot.version)").font(.wye(Wye.TypeStyle.secondary)).foregroundStyle(Color(wye: Wye.Palette.inkMuted))
            }
        }
    }

    /// Without the modifiers: nobody holds one while typing.
    private var route: Route? {
        let text = model.testURL.trimmingCharacters(in: .whitespaces)
        guard let url = URL(string: text), url.isWebLink, url.host != nil else { return nil }
        return snapshot.rules.route(url, catalog: snapshot.catalog)
    }

    private var matchedLine: Int? {
        route?.rule?.line
    }
}

// MARK: - État

private struct StatusList: View {
    let snapshot: Snapshot

    var body: some View {
        Separated(items) { item in StatusRow(item: item) }
    }

    /// Fixed order: default browser, profile access, rules, transformations.
    private var items: [StatusItem] {
        [defaultBrowser, profileAccess, rules] + Setting.allCases.map { setting in
            let on = snapshot.rules.settings.contains(setting)
            return StatusItem(state: on ? .ok : .off, label: "@\(setting.rawValue)", detail: on ? "Actif" : "Inactif")
        }
    }

    private var defaultBrowser: StatusItem {
        snapshot.isDefaultBrowser
            ? StatusItem(state: .ok, label: "Navigateur par défaut", detail: "Wye reçoit les liens http et https")
            : StatusItem(state: .error, label: "Navigateur par défaut", detail: "Les liens partent encore dans un autre navigateur",
                         action: .init(title: "Ouvrir les Réglages", primary: true, run: SystemSettings.openDefaultBrowser))
    }

    private var profileAccess: StatusItem {
        let label = "Accès aux profils"
        let denied = snapshot.catalog.deniedBrowsers
        if !denied.isEmpty {
            let names = denied.map(\.name).joined(separator: ", ")
            return StatusItem(state: .warn, label: label, detail: "\(names) : lecture refusée (EPERM)",
                              action: .init(title: "Ouvrir les Réglages", primary: false, run: SystemSettings.openFullDiskAccess))
        }
        let read = snapshot.catalog.entries.compactMap { entry -> String? in
            guard case .loaded(let profiles) = entry.profiles, !profiles.isEmpty else { return nil }
            return "\(entry.browser.name) : \(plural(profiles.count, "profil lu", "profils lus"))"
        }
        return read.isEmpty
            ? StatusItem(state: .off, label: label, detail: "Aucun navigateur à profils")
            : StatusItem(state: .ok, label: label, detail: read.joined(separator: " · "))
    }

    private var rules: StatusItem {
        guard snapshot.rules.source != nil else {
            return StatusItem(state: .off, label: "Règles", detail: "Aucun fichier : le popup s'ouvrira pour chaque lien")
        }
        let broken = snapshot.rules.check(catalog: snapshot.catalog).count
        let total = snapshot.rules.rules.count + snapshot.rules.problems.count
        if broken > 0 {
            return StatusItem(state: .error, label: "Règles",
                              detail: plural(broken, "ligne en erreur", "lignes en erreur"))
        }
        return StatusItem(state: .ok, label: "Règles",
                          detail: total == 1 ? "1 règle valide" : "\(total) règles, toutes valides")
    }
}

private struct StatusItem {
    enum State { case ok, warn, error, off }

    struct Action {
        let title: String
        /// Only for what unblocks a broken state, once per window.
        let primary: Bool
        let run: () -> Void
    }

    let state: State
    let label: String
    let detail: String
    var action: Action?
}

private struct StatusRow: View {
    let item: StatusItem

    var body: some View {
        HStack(spacing: Wye.Space.s3) {
            // The symbol changes shape with the state: colour never carries it alone.
            Image(systemName: symbol).foregroundStyle(color).frame(width: Wye.Window.symbolWidth)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.label)
                Text(item.detail).font(.wye(Wye.TypeStyle.secondary))
                    .foregroundStyle(item.state == .ok || item.state == .off ? Color(wye: Wye.Palette.inkMuted) : color)
            }
            Spacer()
            if let action = item.action {
                if action.primary {
                    Button(action.title, action: action.run)
                        .buttonStyle(.borderedProminent)
                        .tint(Color(wye: Wye.Palette.signal))
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button(action.title, action: action.run)
                }
            }
        }
        .padding(.vertical, Wye.Space.s2)
        .padding(.horizontal, Wye.Space.s3)
    }

    private var symbol: String {
        switch item.state {
        case .ok: "checkmark.circle.fill"
        case .warn: "exclamationmark.triangle.fill"
        case .error: "xmark.circle.fill"
        case .off: "minus.circle"
        }
    }

    private var color: Color {
        switch item.state {
        case .ok: Color(wye: Wye.Palette.signal)
        case .warn: Color(wye: Wye.Palette.warn)
        case .error: Color(wye: Wye.Palette.danger)
        case .off: Color(wye: Wye.Palette.inkMuted)
        }
    }
}

// MARK: - Tester une URL

private struct Tester: View {
    let snapshot: Snapshot
    @ObservedObject var model: WindowView.Model
    let route: Route?

    var body: some View {
        VStack(alignment: .leading, spacing: Wye.Space.s2) {
            TextField("https://…", text: $model.testURL)
                .textFieldStyle(.roundedBorder)
                .font(.wye(Wye.TypeStyle.url))
            if let route {
                // In processing order: rewrite, rule, target.
                Grid(alignment: .leading, horizontalSpacing: Wye.Space.s2, verticalSpacing: 2) {
                    step("Réécrite") {
                        if route.url.absoluteString == model.testURL.trimmingCharacters(in: .whitespaces) {
                            Text("inchangée").foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                        } else {
                            Text(route.url.absoluteString).font(.wye(Wye.TypeStyle.url))
                        }
                    }
                    step("Règle") { rule(route.rule) }
                    step("Ouvre") { action(route) }
                }
            } else {
                Text("Saisir une URL http ou https").foregroundStyle(Color(wye: Wye.Palette.inkFaint))
            }
        }
        .padding(Wye.Space.s3)
    }

    private func step(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        GridRow {
            Text(title).font(.wye(Wye.TypeStyle.section)).foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                .frame(minWidth: Wye.Window.labelWidth, alignment: .leading)
            value().textSelection(.enabled).lineLimit(1).truncationMode(.middle)
        }
    }

    @ViewBuilder private func rule(_ rule: Rule?) -> some View {
        if let rule {
            Text("ligne \(rule.line) · \(rule.pattern)").font(.wye(Wye.TypeStyle.url))
        } else {
            Text("aucune").foregroundStyle(Color(wye: Wye.Palette.inkMuted))
        }
    }

    private func action(_ route: Route) -> some View {
        var unknown = ""
        if case .unknownTarget(let rule) = route.reason {
            unknown = " (cible \(rule.target) introuvable)"
        }
        let (text, color): (String, NSColor) = switch (route.action, route.reason) {
        case (.open(let target), .rule): (TargetStyle.label(target), Wye.Palette.signal)
        case (.open(let target), _): ("\(TargetStyle.label(target)), seul choix du popup\(unknown)", Wye.Palette.inkMuted)
        case (.ask, _): ("le popup\(unknown)", Wye.Palette.inkMuted)
        case (.fallback, _): ("Chrome ou Safari (repli), aucune cible à proposer", Wye.Palette.warn)
        }
        return Text(text).foregroundStyle(Color(wye: unknown.isEmpty ? color : Wye.Palette.warn))
    }
}

// MARK: - Règles

private struct RulesSection: View {
    let snapshot: Snapshot
    let matchedLine: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: Wye.Space.s1) {
            HStack(alignment: .lastTextBaseline) {
                SectionTitle("Règles")
                Text(snapshot.rulesPath).font(.wye(Wye.TypeStyle.url)).foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                Spacer()
                if let source = snapshot.rules.source {
                    Button("Ouvrir rules.conf") { NSWorkspace.shared.open(source) }
                }
            }
            InsetGroupBox {
                if rows.isEmpty {
                    EmptyNote("Aucune règle : chaque lien ouvre le popup")
                } else {
                    Separated(rows) { row in
                        switch row {
                        case .rule(let rule):
                            RuleRow(rule: rule, matched: rule.line == matchedLine,
                                    broken: snapshot.catalog.resolve(rule.target) == nil)
                        case .problem(let problem):
                            Text(problem.description).font(.wye(Wye.TypeStyle.url)).foregroundStyle(Color(wye: Wye.Palette.danger))
                                .padding(.vertical, Wye.Row.verticalPadding).padding(.horizontal, Wye.Space.s3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(wye: Wye.Palette.dangerSoft))
                        }
                    }
                }
            }
        }
    }

    private enum Row {
        case rule(Rule)
        case problem(Problem)
    }

    private var rows: [Row] {
        snapshot.rules.rules.map(Row.rule) + snapshot.rules.problems.map(Row.problem)
    }
}

private struct RuleRow: View {
    let rule: Rule
    /// The first rule the tester's URL hits: the one that wins.
    let matched: Bool
    let broken: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Wye.Space.s3) {
                Text("\(rule.line)").font(.wye(Wye.TypeStyle.meta))
                    .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                    .frame(width: Wye.Window.lineNumberWidth, alignment: .trailing)
                Text(rule.pattern).lineLimit(1).truncationMode(.tail)
                    .foregroundStyle(matched ? Color(wye: Wye.Palette.signal) : Color(wye: Wye.Palette.ink))
                Spacer()
                Text("→").foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                Text(rule.target).foregroundStyle(targetColor)
            }
            .font(.wye(Wye.TypeStyle.url))
            .fontWeight(matched ? .semibold : .regular)
            if broken {
                Text("cible \(rule.target) introuvable : le popup s'ouvrira")
                    .font(.wye(Wye.TypeStyle.secondary))
                    .foregroundStyle(Color(wye: Wye.Palette.danger))
                    .padding(.leading, Wye.Window.lineNumberWidth + Wye.Space.s3)
            }
        }
        .padding(.vertical, Wye.Row.verticalPadding)
        .padding(.horizontal, Wye.Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background)
    }

    private var targetColor: Color {
        broken ? Color(wye: Wye.Palette.danger) : matched ? Color(wye: Wye.Palette.signal) : Color(wye: Wye.Palette.ink)
    }

    private var background: Color {
        broken ? Color(wye: Wye.Palette.dangerSoft) : matched ? Color(wye: Wye.Palette.signalSoft) : .clear
    }
}

// MARK: - Profils détectés

private struct ProfileList: View {
    let snapshot: Snapshot

    var body: some View {
        let shown = snapshot.rules.choices(catalog: snapshot.catalog).targets
        Separated(snapshot.catalog.choices.targets) { target in
            HStack(spacing: Wye.Space.s2) {
                Image(nsImage: TargetStyle.avatar(target, size: Wye.Window.avatarSize, home: snapshot.home))
                    .resizable().frame(width: Wye.Window.avatarSize, height: Wye.Window.avatarSize)
                VStack(alignment: .leading, spacing: 1) {
                    Text(TargetStyle.name(target)).font(.wye(Wye.TypeStyle.headline))
                    Text(TargetStyle.detail(target)).font(.wye(Wye.TypeStyle.secondary))
                        .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                }
                Spacer()
                if !shown.contains(target) {
                    Text("masqué du popup").font(.wye(Wye.TypeStyle.secondary))
                        .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                }
            }
            .padding(.vertical, Wye.Row.verticalPadding)
            .padding(.horizontal, Wye.Space.s3)
        }
    }
}

// MARK: - Raccourcis

/// The keys in effect, `@key` lines included.
private struct ShortcutList: View {
    let shortcuts: Shortcuts
    let catalog: Catalog

    private typealias Entry = (keys: [String], label: String, broken: Bool)

    private var entries: [Entry] {
        let forcing = shortcuts.forcePopup.map { $0.symbols.joined() }
        var list: [Entry] = [(["1", "…", "9"], "ouvrir dans la cible", false)]
        for key in shortcuts.targetKeys {
            let found = catalog.resolve(key.target) != nil
            list.append(([key.key.uppercased()], found ? "ouvrir dans \(key.target)" : "\(key.target) introuvable", !found))
        }
        list.append((["↑", "↓", "↩"], "choisir et valider", false))
        list.append((shortcuts.privateWindow.symbols, "navigation privée", false))
        list.append((shortcuts.background.symbols, "ouvrir en arrière-plan", false))
        list.append((shortcuts.copy.symbols, "copier le lien", false))
        list.append((["esc"], "annuler, comme un clic à côté", false))
        let others = forcing.dropFirst().map { "ou \($0) " }.joined()
        list.append((Array(forcing.prefix(1)), others + "+ clic sur un lien : forcer le popup", false))
        return list
    }

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: Wye.Space.s3, verticalSpacing: Wye.Space.s2) {
            ForEach(entries, id: \.label) { entry in
                GridRow {
                    HStack(spacing: Wye.Space.s1) {
                        ForEach(entry.keys, id: \.self) { key in
                            if key == "…" {
                                Text(key).foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                            } else {
                                KeyCap(key)
                            }
                        }
                    }
                    Text(entry.label)
                        .foregroundStyle(Color(wye: entry.broken ? Wye.Palette.danger : Wye.Palette.ink))
                }
            }
        }
        .padding(Wye.Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Journal

private struct JournalSection: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Wye.Space.s1) {
            HStack(alignment: .lastTextBaseline) {
                SectionTitle("Journal")
                Text("~/Library/Logs/wye.log").font(.wye(Wye.TypeStyle.url))
                    .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                Spacer()
                Button("Ouvrir le journal") { NSWorkspace.shared.open(Journal.defaultURL) }
            }
            InsetGroupBox {
                if lines.isEmpty {
                    EmptyNote("Aucun lien reçu pour l'instant")
                } else {
                    Separated(lines) { LogRow(line: $0) }
                }
            }
        }
    }
}

/// A journal line, most recent first: local time, then what happened.
private struct LogRow: View {
    let line: String

    var body: some View {
        let (time, message) = Self.split(line)
        HStack(alignment: .firstTextBaseline, spacing: Wye.Space.s3) {
            Text(time).font(.wye(Wye.TypeStyle.meta))
                .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
                .frame(width: Wye.Window.timeWidth, alignment: .leading)
            Text(message).font(.wye(Wye.TypeStyle.url))
                .foregroundStyle(color(message))
                .lineLimit(1).truncationMode(.tail)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(.vertical, Wye.Row.verticalPadding)
        .padding(.horizontal, Wye.Space.s3)
    }

    private func color(_ message: String) -> Color {
        if message.hasPrefix("error") { return Color(wye: Wye.Palette.danger) }
        if message.hasPrefix("warning") { return Color(wye: Wye.Palette.warn) }
        return Color(wye: Wye.Palette.ink)
    }

    private static func split(_ line: String) -> (String, String) {
        guard let space = line.firstIndex(of: " "),
              let date = try? Date(String(line[..<space]), strategy: .iso8601) else { return ("", line) }
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).second(.twoDigits))
        return (time, String(line[line.index(after: space)...]))
    }
}

// MARK: - Building blocks

private struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.wye(Wye.TypeStyle.section)).foregroundStyle(Color(wye: Wye.Palette.inkMuted))
            .padding(.leading, Wye.Space.s3)
    }
}

private struct EmptyNote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
            .padding(Wye.Space.s3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A titled inset list on the window background, like a grouped Form section.
private struct InsetGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Wye.Space.s1) {
            SectionTitle(title)
            InsetGroupBox { content }
        }
    }
}

private struct InsetGroupBox<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(wye: Wye.Palette.surface))
            .clipShape(RoundedRectangle(cornerRadius: Wye.Radius.lg))
            .overlay(RoundedRectangle(cornerRadius: Wye.Radius.lg).strokeBorder(Color(wye: Wye.Palette.line)))
    }
}

/// Rows separated by a `line` rule.
private struct Separated<Item, Row: View>: View {
    let items: [Item]
    let row: (Item) -> Row

    init(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.row = row
    }

    var body: some View {
        ForEach(items.indices, id: \.self) { index in
            if index > 0 { Rectangle().fill(Color(wye: Wye.Palette.line)).frame(height: 1) }
            row(items[index])
        }
    }
}

private struct KeyCap: View {
    let key: String

    init(_ key: String) { self.key = key }

    var body: some View {
        Text(key)
            .font(.wye(Wye.TypeStyle.key))
            .foregroundStyle(Color(wye: Wye.Palette.inkMuted))
            .padding(.horizontal, Wye.Space.s1)
            .frame(minWidth: Wye.KeyCap.size, minHeight: Wye.KeyCap.size)
            .overlay(RoundedRectangle(cornerRadius: Wye.Radius.sm).strokeBorder(Color(wye: Wye.Palette.lineStrong)))
    }
}

extension Font {
    static func wye(_ font: NSFont) -> Font { Font(font as CTFont) }
}
