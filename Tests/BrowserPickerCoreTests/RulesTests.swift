import Foundation
import Testing
@testable import BrowserPickerCore

struct RulesTests {
    static func profile(_ directory: String, _ name: String) -> Profile {
        Profile(directory: directory, name: name, email: "", color: nil, lastActive: nil)
    }

    let chrome = Browser.known.first { $0.name == "Chrome" }!
    let brave = Browser.known.first { $0.name == "Brave" }!
    let safari = Browser.known.first { $0.name == "Safari" }!

    var catalog: Catalog {
        Catalog(entries: [
            .init(browser: chrome, profiles: .loaded([
                Self.profile("Default", "Valentin"),
                Self.profile("Profile 1", "touraine.tech"),
                Self.profile("Profile 2", "Ondorse"),
                Self.profile("Profile 3", "Side Project"),
            ])),
            .init(browser: brave, profiles: .loaded([Self.profile("Default", "Perso")])),
            .init(browser: safari, profiles: .none),
        ])
    }

    func decide(_ rules: String, _ url: String) -> Decision {
        RuleFile.parse(rules).decide(URL(string: url)!, catalog: catalog)
    }

    func opened(_ rules: String, _ url: String) -> String? {
        guard case .open(let target, _) = decide(rules, url) else { return nil }
        switch target {
        case .profile(let browser, let profile): return "\(browser.name):\(profile.directory)"
        case .browser(let browser): return browser.name
        }
    }

    @Test func globStarCrossesSlashes() {
        #expect(opened("github.com/ondorse/*  Ondorse", "https://github.com/ondorse/api/pull/1") == "Chrome:Profile 2")
        #expect(opened("*.ondorse.co*  Ondorse", "https://app.ondorse.co/a/b?c=d") == "Chrome:Profile 2")
        #expect(opened("ondorse.co  Ondorse", "https://ondorse.co") == "Chrome:Profile 2")
        #expect(opened("ondorse.co  Ondorse", "https://ondorse.co/pricing") == nil)
    }

    @Test func firstMatchingRuleWins() {
        let rules = """
            github.com/ondorse/*  Ondorse
            github.com/*          Valentin
            """
        #expect(opened(rules, "https://github.com/ondorse/x") == "Chrome:Profile 2")
        #expect(opened(rules, "https://github.com/go-task/task") == "Chrome:Default")
    }

    @Test func unknownTargetAsksInsteadOfTryingTheNextRule() {
        let rules = """
            github.com/touraine/*  Touraine
            github.com/*           Valentin
            """
        #expect(decide(rules, "https://github.com/touraine/x") == .ask(unknownTarget: Rule(line: 1, pattern: "github.com/touraine/*", target: "Touraine")))
        #expect(decide(rules, "https://example.com") == .ask(unknownTarget: nil))
    }

    @Test func skipsCommentsAndBlankLinesAndReadsSettings() {
        let file = RuleFile.parse("""
            # Ondorse
              # indented comment

            @strip-trackers
            @no-such-setting
            github.com/ondorse/*  Ondorse
            lonely-pattern
            """)
        #expect(file.rules == [Rule(line: 6, pattern: "github.com/ondorse/*", target: "Ondorse")])
        #expect(file.settings == [.stripTrackers])
        #expect(file.problems.count == 2)
    }

    @Test func targetIsTheRestOfTheLine() {
        #expect(opened("side.dev/*\t  Side Project  ", "https://side.dev/x") == "Chrome:Profile 3")
    }

    @Test func resolvesBrowserProfileAndBareNames() {
        #expect(opened("a.com*  Brave:Perso", "https://a.com") == "Brave:Default")
        #expect(opened("a.com*  Safari", "https://a.com") == "Safari")
        #expect(opened("a.com*  Brave:Nope", "https://a.com") == nil)
        #expect(opened("a.com*  Safari:Work", "https://a.com") == nil)
    }

    @Test func hostIsCaseInsensitiveButPathIsNot() {
        #expect(opened("github.com/ondorse/*  Ondorse", "https://GitHub.com/ondorse/x") == "Chrome:Profile 2")
        #expect(opened("github.com/ondorse/*  Ondorse", "https://github.com/Ondorse/x") == nil)
    }
}
