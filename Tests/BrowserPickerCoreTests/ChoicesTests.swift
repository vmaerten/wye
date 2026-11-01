import Foundation
import Testing
@testable import BrowserPickerCore

struct ChoicesTests {
    func browser(_ name: String) -> Browser { Browser.known.first { $0.name == name }! }

    func profile(_ name: String, activeAt seconds: Double?) -> Profile {
        Profile(directory: name, name: name, email: "", color: nil, lastActive: seconds.map(Date.init(timeIntervalSince1970:)))
    }

    @Test func listsProfilesInOrderThenBrowsersAndPreselectsTheMostRecent() {
        let catalog = Catalog(entries: [
            .init(browser: browser("Chrome"), profiles: .loaded([profile("Valentin", activeAt: 10), profile("Ondorse", activeAt: 30)])),
            .init(browser: browser("Brave"), profiles: .loaded([profile("Perso", activeAt: 20)])),
            .init(browser: browser("Edge"), profiles: .none),
            .init(browser: browser("Safari"), profiles: .none),
        ])
        let choices = catalog.choices

        #expect(choices.targets.map(\.description) == [
            "Chrome:Valentin (Valentin)", "Chrome:Ondorse (Ondorse)", "Brave:Perso (Perso)", "Edge", "Safari",
        ])
        #expect(choices.preselected == 1)
        #expect(choices.denied.isEmpty)
    }

    @Test func offersADeniedBrowserWithoutItsProfiles() {
        let catalog = Catalog(entries: [
            .init(browser: browser("Chrome"), profiles: .denied),
            .init(browser: browser("Safari"), profiles: .none),
        ])
        let choices = catalog.choices

        #expect(choices.targets.map(\.description) == ["Chrome", "Safari"])
        #expect(choices.preselected == 0)
        #expect(choices.denied.map(\.name) == ["Chrome"])
    }
}
