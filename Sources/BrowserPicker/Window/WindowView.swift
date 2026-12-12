import AppKit
import BrowserPickerCore
import SwiftUI

struct WindowView: View {
    enum Section: String, CaseIterable, Identifiable {
        case overview = "Vue d'ensemble"
        case rules = "Règles"
        case profiles = "Profils"
        case shortcuts = "Raccourcis"
        case journal = "Journal"

        var id: Self { self }

        var icon: String {
            switch self {
            case .overview: "checkmark.circle"
            case .rules: "list.bullet"
            case .profiles: "person.crop.circle"
            case .shortcuts: "keyboard"
            case .journal: "clock"
            }
        }
    }

    /// State lives in an ObservableObject rather than `@State`: the macOS 26
    /// SDK implements `@State` as a macro whose plugin ships with Xcode only,
    /// and the app builds with the Command Line Tools.
    final class Model: ObservableObject {
        @Published var section: Section = .overview
        @Published var testURL = "https://github.com/ondorse/x?utm_source=slack"
    }

    let snapshot: Snapshot
    @ObservedObject var model: Model

    var body: some View {
        NavigationSplitView {
            List(Section.allCases, selection: $model.section) { section in
                Label(section.rawValue, systemImage: section.icon).tag(section)
            }
            .navigationSplitViewColumnWidth(190)
            .safeAreaInset(edge: .bottom) {
                Text("browser-picker \(snapshot.version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(10)
            }
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch model.section {
                    case .overview: OverviewSection(snapshot: snapshot)
                    case .rules: RulesSection(snapshot: snapshot, model: model)
                    case .profiles: ProfilesSection(snapshot: snapshot)
                    case .shortcuts: ShortcutsSection()
                    case .journal: JournalSection(lines: snapshot.journalLines)
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(model.section.rawValue)
        }
    }
}

// MARK: - Overview

private struct OverviewSection: View {
    let snapshot: Snapshot

    var body: some View {
        Card {
            defaultBrowserCheck
            Divider()
            ForEach(chromiumEntries, id: \.browser.name) { entry in
                ProfilesCheck(entry: entry)
                Divider()
            }
            Check(ok: rulesAreClean, warning: true, title: rulesTitle, detail: rulesDetail)
        }
        Card {
            Text("Transformations").font(.headline)
            ForEach(Setting.allCases, id: \.self) { setting in
                let on = snapshot.rules.settings.contains(setting)
                HStack {
                    Circle().fill(on ? Color.green : Color.secondary.opacity(0.4)).frame(width: 8, height: 8)
                    Text("@\(setting.rawValue)").font(.system(.body, design: .monospaced))
                    Text(on ? "activé" : "désactivé").foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var defaultBrowserCheck: some View {
        if snapshot.isDefaultBrowser {
            Check(ok: true, title: "Navigateur par défaut", detail: "browser-picker reçoit les liens http et https.")
        } else {
            Check(ok: false, title: "Pas navigateur par défaut",
                  detail: "Les liens partent encore directement dans un autre navigateur.",
                  action: ("Ouvrir Bureau et Dock…", SystemSettings.openDefaultBrowser))
        }
    }

    private var chromiumEntries: [Catalog.Entry] {
        snapshot.catalog.entries.filter { entry in
            if case .chromium = entry.browser.family { return true }
            return false
        }
    }

    private var rulesAreClean: Bool {
        snapshot.unknownTargetRules.isEmpty && snapshot.rules.problems.isEmpty
    }

    private var rulesTitle: String {
        snapshot.rules.source == nil ? "Aucun fichier de règles" : "\(snapshot.rules.rules.count) règles"
    }

    private var rulesDetail: String {
        let unknown = snapshot.unknownTargetRules.map { "Ligne \($0.line) : « \($0.target) » introuvable" }
        return ([snapshot.rulesPath] + unknown + snapshot.rules.problems).joined(separator: "\n")
    }
}

private struct ProfilesCheck: View {
    let entry: Catalog.Entry

    var body: some View {
        switch entry.profiles {
        case .loaded(let profiles):
            Check(ok: true, title: "Profils \(entry.browser.name) lus", detail: "\(profiles.count) profils dans Local State.")
        case .denied:
            Check(ok: false, title: "Lecture des profils \(entry.browser.name) refusée",
                  detail: "macOS bloque son dossier de données : le popup ne propose que le navigateur.",
                  action: ("Ouvrir Accès complet au disque…", SystemSettings.openFullDiskAccess))
        case .none:
            Check(ok: true, title: "\(entry.browser.name) sans profil", detail: "Pas de Local State lisible : ouvert sans profil.")
        }
    }
}

// MARK: - Rules

private struct RulesSection: View {
    let snapshot: Snapshot
    @ObservedObject var model: WindowView.Model

    private var testURL: String { model.testURL }

    var body: some View {
        HStack {
            Text(snapshot.rulesPath).font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
            Spacer()
            if let source = snapshot.rules.source {
                Button("Ouvrir dans l'éditeur") { NSWorkspace.shared.open(source) }
            }
        }
        Card {
            Text("Tester une URL").font(.headline)
            TextField("https://…", text: $model.testURL)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
            tester
        }
        Card {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("Ligne"); Text("Motif"); Text("Cible"); Text("État")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                ForEach(snapshot.rules.rules, id: \.line) { rule in
                    let known = snapshot.catalog.resolve(rule.target) != nil
                    GridRow {
                        Text("\(rule.line)").monospacedDigit().foregroundStyle(.secondary)
                        Text(rule.pattern).font(.system(.body, design: .monospaced))
                        Text(rule.target)
                        Text(known ? (rule.line == matchedLine ? "correspond" : "ok") : "cible introuvable")
                            .foregroundStyle(known ? (rule.line == matchedLine ? Color.accentColor : .secondary) : .orange)
                            .fontWeight(rule.line == matchedLine || !known ? .semibold : .regular)
                    }
                }
                GridRow {
                    Text("")
                    Text("aucune règle ne correspond").foregroundStyle(.secondary)
                    Text("popup").foregroundStyle(.secondary)
                    Text("")
                }
            }
        }
    }

    private var explanation: Explanation? {
        guard let url = URL(string: testURL.trimmingCharacters(in: .whitespaces)),
              url.scheme == "http" || url.scheme == "https", url.host != nil else { return nil }
        return snapshot.rules.explain(url, catalog: snapshot.catalog)
    }

    private var matchedLine: Int? {
        switch explanation?.decision {
        case .open(_, let rule): rule.line
        case .ask(let rule?): rule.line
        default: nil
        }
    }

    @ViewBuilder private var tester: some View {
        if let explanation {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                if explanation.cleaned.absoluteString != testURL.trimmingCharacters(in: .whitespaces) {
                    GridRow { Text("Transformée").foregroundStyle(.secondary); Mono(explanation.cleaned.absoluteString) }
                }
                GridRow { Text("Comparée à").foregroundStyle(.secondary); Mono(explanation.matchText) }
                GridRow {
                    Text("Résultat").foregroundStyle(.secondary)
                    switch explanation.decision {
                    case .open(let target, let rule):
                        Text("Ligne \(rule.line) → \(target.description)").fontWeight(.semibold).foregroundStyle(.green)
                    case .ask(let rule?):
                        Text("Ligne \(rule.line) → « \(rule.target) » introuvable : popup").fontWeight(.semibold).foregroundStyle(.orange)
                    case .ask(nil):
                        Text("Aucune règle : popup").fontWeight(.semibold)
                    }
                }
            }
        } else {
            Text("Saisir une URL http ou https.").foregroundStyle(.secondary)
        }
    }
}

// MARK: - Profiles

private struct ProfilesSection: View {
    let snapshot: Snapshot

    var body: some View {
        let choices = snapshot.catalog.choices
        Card {
            ForEach(Array(choices.targets.enumerated()), id: \.offset) { index, target in
                HStack(spacing: 12) {
                    Text(index < 9 ? "\(index + 1)" : "").monospacedDigit().foregroundStyle(.secondary).frame(width: 16)
                    VStack(alignment: .leading, spacing: 1) {
                        switch target {
                        case .profile(let browser, let profile):
                            Text(profile.name).fontWeight(.medium)
                            Text([profile.email, browser.name, profile.directory].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                        case .browser(let browser):
                            Text(browser.name).fontWeight(.medium)
                            Text(snapshot.deniedBrowsers.contains(browser) ? "profils illisibles" : "sans profil")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if index == choices.preselected {
                        Text("présélectionné").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if index < choices.targets.count - 1 { Divider() }
            }
        }
        Text("L'ordre est celui du navigateur : les touches 1 à 9 ne bougent pas. Dans une règle, écrire le nom affiché (Ondorse) ou Navigateur:Nom (Chrome:Ondorse).")
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}

// MARK: - Shortcuts

private struct ShortcutsSection: View {
    private let popup: [(String, String, String)] = [
        ("1 … 9", "Ouvrir dans la cible n", "Ordre fixe, celui du navigateur"),
        ("↩", "Ouvrir la sélection", "Le profil le plus récent est présélectionné"),
        ("↑ ↓ ⇥", "Changer la sélection", "⇧⇥ remonte"),
        ("⇧ + choix", "Fenêtre de navigation privée", "Sauf Safari et Arc"),
        ("⌥ + choix", "Ouvrir en arrière-plan", "L'app d'origine reste devant"),
        ("⌘C", "Copier le lien", "Ferme le popup sans rien ouvrir"),
        ("esc", "Annuler", "Un clic à côté aussi : rien ne s'ouvre"),
    ]

    var body: some View {
        Text("Dans le popup").font(.headline)
        Card {
            ForEach(popup, id: \.0) { keys, title, detail in
                ShortcutRow(keys: keys, title: title, detail: detail)
            }
        }
        Text("Au clic sur un lien").font(.headline)
        Card {
            ShortcutRow(keys: "fn, ⇧ ou ⌘⌥ + clic", title: "Forcer le popup", detail: "Ignore les règles pour ce lien")
        }
    }
}

private struct ShortcutRow: View {
    let keys: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            Text(keys)
                .font(.system(.body, design: .rounded).weight(.medium))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                .frame(width: 110, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Journal

private struct JournalSection: View {
    let lines: [String]

    var body: some View {
        HStack {
            Text("~/Library/Logs/browser-picker.log").font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
            Spacer()
            Button("Ouvrir le journal") { NSWorkspace.shared.open(Journal.defaultURL) }
        }
        Card {
            if lines.isEmpty {
                Text("Aucun lien reçu pour l'instant.").foregroundStyle(.secondary)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Mono(line).lineLimit(1).truncationMode(.middle)
            }
        }
    }
}

// MARK: - Building blocks

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.separator))
    }
}

private struct Check: View {
    let ok: Bool
    var warning = false
    let title: String
    let detail: String
    var action: (String, () -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : warning ? "exclamationmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(ok ? .green : warning ? .orange : .red)
                .font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold)
                Text(detail).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            }
            Spacer()
            if let action {
                Button(action.0, action: action.1)
            }
        }
    }
}

private struct Mono: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
    }
}
