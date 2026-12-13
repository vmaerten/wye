import AppKit
import WyeCore

/// `wye check [file]`: lists what keeps the rules file from working, without
/// starting the app. Exits 1 when something does.
enum Check {
    static func run(_ arguments: [String]) -> Int32 {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let rules: RuleFile
        if let path = arguments.first {
            guard let file = RuleFile.load(url: URL(fileURLWithPath: (path as NSString).expandingTildeInPath)) else {
                print("\(path) : fichier illisible")
                return 1
            }
            rules = file
            print(path)
        } else {
            rules = RuleFile.load(home: home)
            guard let source = rules.source else {
                print("Aucun fichier de règles (\(RuleFile.candidates(home: home)[0].path)) : le popup s'ouvrira pour chaque lien")
                return 0
            }
            print(source.path)
        }
        let catalog = Catalog.loadInstalled(home: home)
        let problems = rules.check(catalog: catalog)
        for problem in problems {
            print("  \(problem)")
        }
        if problems.isEmpty {
            print("OK : \(plural(rules.rules.count, "règle")), \(plural(rules.shortcuts.targetKeys.count, "touche de cible", "touches de cible"))")
            return 0
        }
        print(plural(problems.count, "ligne en erreur", "lignes en erreur"))
        return 1
    }
}
