import Foundation
import Testing
@testable import BrowserPickerCore

struct ProfileTests {
    let chrome = Browser.known.first { $0.name == "Chrome" }!

    @Test func readsProfilesInChromeOrderWithMissingFields() throws {
        let localState = """
            {"profile": {
              "profiles_order": ["Default", "Profile 2", "Gone"],
              "info_cache": {
                "Profile 9": {"name": "Unlisted"},
                "Profile 2": {"name": "Ondorse", "user_name": "valentin@ondorse.co",
                              "profile_highlight_color": -14476241, "active_time": 1793479368.5},
                "Default": {"name": "Valentin", "profile_highlight_color": 0, "active_time": 1793480699.2}
              }
            }}
            """
        let profiles = try Browser.parseLocalState(Data(localState.utf8))

        #expect(profiles.map(\.directory) == ["Default", "Profile 2", "Profile 9"])
        #expect(profiles.map(\.name) == ["Valentin", "Ondorse", "Unlisted"])
        #expect(profiles[0].email == "")
        #expect(profiles[0].color == nil)
        #expect(profiles[1].color == 0xFF23_1C2F)
        #expect(profiles[2].lastActive == nil)
        #expect(profiles.mostRecent?.directory == "Default")
    }

    @Test func tellsAMissingLocalStateFromADeniedOne() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        #expect(chrome.profiles(home: home) == .none)

        let folder = home.appending(path: "Library/Application Support/Google/Chrome")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let localState = folder.appending(path: "Local State")
        try Data(#"{"profile": {"info_cache": {}}}"#.utf8).write(to: localState)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: localState.path)

        #expect(chrome.profiles(home: home) == .denied)
    }
}
