import Foundation
import Testing
@testable import BrowserPickerCore

struct URLCleanerTests {
    func clean(_ url: String, _ settings: Set<Setting> = Set(Setting.allCases)) -> String {
        URLCleaner.clean(URL(string: url)!, settings: settings).absoluteString
    }

    @Test func leavesTheURLAloneWithoutSettings() {
        let url = "http://l.example.com/?utm_source=x&a=%20b"
        #expect(clean(url, []) == url)
    }

    @Test func stripsTrackersAndKeepsTheRestAsEncoded() {
        #expect(clean("https://a.com/p?utm_source=slack&id=1&fbclid=X&q=a%20b#top", [.stripTrackers])
            == "https://a.com/p?id=1&q=a%20b#top")
        #expect(clean("https://a.com/p?utm_medium=mail", [.stripTrackers]) == "https://a.com/p")
    }

    @Test func unwrapsSafeLinksAndGoogleRedirects() {
        let safelink = "https://eur02.safelinks.protection.outlook.com/?url=https%3A%2F%2Fgithub.com%2Fondorse%2Fx&data=05"
        #expect(clean(safelink, [.unwrapRedirects]) == "https://github.com/ondorse/x")
        #expect(clean("https://www.google.fr/url?q=https://ondorse.co/&sa=D", [.unwrapRedirects]) == "https://ondorse.co/")
        #expect(clean("https://www.google.com/search?q=https://ondorse.co/", [.unwrapRedirects])
            == "https://www.google.com/search?q=https://ondorse.co/")
        #expect(clean("https://www.google.com/url?q=javascript:alert(1)", [.unwrapRedirects])
            == "https://www.google.com/url?q=javascript:alert(1)")
    }

    @Test func forcesHTTPSExceptForLocalHostsAndPorts() {
        #expect(clean("http://ondorse.co/blog", [.forceHTTPS]) == "https://ondorse.co/blog")
        #expect(clean("http://localhost/x", [.forceHTTPS]) == "http://localhost/x")
        #expect(clean("http://192.168.1.10/", [.forceHTTPS]) == "http://192.168.1.10/")
        #expect(clean("http://printer.local/", [.forceHTTPS]) == "http://printer.local/")
        #expect(clean("http://example.com:8080/", [.forceHTTPS]) == "http://example.com:8080/")
    }

    @Test func unwrapsBeforeStrippingAndForcingHTTPS() {
        let wrapped = "https://www.google.com/url?q=http%3A%2F%2Fondorse.co%2F%3Futm_source%3Dnews%26id%3D2"
        #expect(clean(wrapped) == "https://ondorse.co/?id=2")
    }
}
