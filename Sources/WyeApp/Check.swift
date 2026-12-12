import AppKit
import WyeCore

/// `wye check [file]`: lists what keeps the rules file from working, without
/// starting the app. Exits 1 when something does.
enum Check {
    static func run(_ arguments: [String]) -> Int32 {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let rules: RuleFile
        if let path = arguments.first {
            let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                print("\(path) : fichier illisible")
                return 1
            }
            rules = RuleFile.parse(text)
            print(path)
        } else {
            rules = RuleFile.load(home: home)
            guard let source = rules.source else {
                print("Aucun fichier de règles (\(RuleFile.candidates(home: home)[0].path)) : le popup s'ouvrira pour chaque lien")
                return 0
            }
            print(source.path)
        }
        let catalog = Catalog.load(home: home) { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
        let problems = rules.check(catalog: catalog)
        for problem in problems {
            print("  \(problem)")
        }
        if problems.isEmpty {
            print("OK : \(count(rules.rules.count, "règle")), \(count(rules.shortcuts.targetKeys.count, "touche de cible", "touches de cible"))")
            return 0
        }
        print(count(problems.count, "ligne en erreur", "lignes en erreur"))
        return 1
    }

    private static func count(_ number: Int, _ one: String, _ many: String? = nil) -> String {
        "\(number) \(number <= 1 ? one : many ?? one + "s")"
    }
}
