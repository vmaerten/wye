import AppKit
import BrowserPickerCore

/// How a target is shown wherever it is listed: the popup and the window.
enum TargetStyle {
    static func name(_ target: Target) -> String {
        switch target {
        case .profile(_, let profile): profile.name
        case .browser(let browser): browser.name
        }
    }

    /// "valentin@ondorse.co · Chrome" for a profile, "Navigateur" otherwise.
    static func detail(_ target: Target) -> String {
        switch target {
        case .profile(let browser, let profile):
            [profile.email, browser.name].filter { !$0.isEmpty }.joined(separator: " · ")
        case .browser:
            "Navigateur"
        }
    }

    /// "Chrome · Ondorse", as the window writes where a link goes.
    static func label(_ target: Target) -> String {
        switch target {
        case .profile(let browser, let profile): "\(browser.name) · \(profile.name)"
        case .browser(let browser): browser.name
        }
    }

    /// Profiles are discs, browsers keep their app icon's squircle.
    static func avatar(_ target: Target, size: CGFloat, home: URL) -> NSImage {
        switch target {
        case .profile(let browser, let profile):
            if let url = browser.pictureURL(of: profile, home: home), let picture = NSImage(contentsOf: url) {
                return image(size) { rect in
                    NSBezierPath(ovalIn: rect).addClip()
                    picture.draw(in: rect)
                }
            }
            let fill = profile.color.map { Wye.rgb($0 & 0xFF_FFFF) } ?? NSColor.systemGray
            return initial(of: profile.name, size: size, fill: fill, ink: Wye.initialInk(on: fill)) {
                NSBezierPath(ovalIn: $0)
            }
        case .browser(let browser):
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleID) {
                return NSWorkspace.shared.icon(forFile: app.path)
            }
            return initial(of: browser.name, size: size, fill: Wye.Palette.surfaceSunken, ink: Wye.Palette.inkMuted) {
                NSBezierPath(roundedRect: $0, xRadius: $0.width * 0.22, yRadius: $0.height * 0.22)
            }
        }
    }

    private static func initial(
        of name: String, size: CGFloat, fill: NSColor, ink: NSColor, shape: @escaping (NSRect) -> NSBezierPath
    ) -> NSImage {
        image(size) { rect in
            fill.setFill()
            shape(rect).fill()
            let letter = String(name.prefix(1)).uppercased() as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: size * 0.45, weight: .semibold),
                .foregroundColor: ink,
            ]
            let text = letter.size(withAttributes: attributes)
            letter.draw(at: NSPoint(x: rect.midX - text.width / 2, y: rect.midY - text.height / 2), withAttributes: attributes)
        }
    }

    private static func image(_ size: CGFloat, draw: @escaping (NSRect) -> Void) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            draw(rect)
            return true
        }
    }
}
