import Foundation
import Testing
@testable import WyeCore

struct ShortcutsTests {
    func parse(_ text: String) -> RuleFile { RuleFile.parse(text) }

    @Test func keyLinesChangeTheShortcuts() {
        let file = parse("""
            @key private      ctrl
            @key background   cmd
            @key copy         cmd+shift+c
            @key force-popup  fn cmd+option
            @key Side Project s
            github.com/*  Pro
            """)
        #expect(file.problems.isEmpty)
        #expect(file.rules.count == 1)
        #expect(file.shortcuts.privateWindow == .control)
        #expect(file.shortcuts.background == .command)
        #expect(file.shortcuts.copy == KeyCombo(modifiers: [.command, .shift], key: "c"))
        #expect(file.shortcuts.forcePopup == [.function, [.command, .option]])
        #expect(file.shortcuts.targetKeys == [TargetKey(line: 5, target: "Side Project", key: "s")])
    }

    @Test func privateAndBackgroundCanBeSwappedInEitherOrder() {
        let swapped = parse("@key private option\n@key background shift").shortcuts
        #expect(swapped.privateWindow == .option && swapped.background == .shift)
        let reversed = parse("@key background shift\n@key private option").shortcuts
        #expect(reversed.privateWindow == .option && reversed.background == .shift)
    }

    @Test func oneModifierForBothFallsBackToTheDefaults() {
        let file = parse("# keys\n@key private option")
        #expect(file.shortcuts.privateWindow == .shift && file.shortcuts.background == .option)
        #expect(file.problems == [Problem(line: 2, "⌥ ne peut pas ouvrir à la fois en navigation privée et en arrière-plan")])
    }

    @Test func badOrClashingKeysAreReportedAndIgnored() {
        let file = parse("""
            @key Pro o
            @key Perso o
            @key Perso 7
            @key private fn
            @key copy cmd+
            @key force-popup fn hyper
            @key copy c
            """)
        #expect(file.shortcuts == {
            var expected = Shortcuts()
            expected.targetKeys = [TargetKey(line: 1, target: "Pro", key: "o")]
            expected.copy = KeyCombo(modifiers: [], key: "c")
            return expected
        }())
        #expect(file.problems.count == 5)
        #expect(file.problems.first == Problem(line: 2, "o choisit déjà « Pro » (ligne 1)"))
    }

    @Test func lettersFollowTheTargetsThePopupLists() {
        let chrome = Browser.known.first { $0.name == "Chrome" }!
        let safari = Browser.known.first { $0.name == "Safari" }!
        let pro = Profile(directory: "Profile 2", name: "Pro", email: "", color: nil, lastActive: nil)
        let catalog = Catalog(entries: [
            .init(browser: chrome, profiles: .loaded([pro])),
            .init(browser: safari, profiles: .none),
        ])
        let shortcuts = parse("@key Pro o\n@key Safari s\n@key Gone g").shortcuts
        let letters = shortcuts.letters(for: [.browser(safari), .profile(chrome, pro)], catalog: catalog)
        #expect(letters == [0: "s", 1: "o"])
    }

    @Test func anyListedComboHeldForcesThePopup() {
        let shortcuts = Shortcuts()
        #expect(shortcuts.forcesPopup([.command, .option, .shift]))
        #expect(shortcuts.forcesPopup(.function))
        #expect(!shortcuts.forcesPopup(.command))
        #expect(!shortcuts.forcesPopup(.option))
    }
}
