// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "browser-picker",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "browser-picker", targets: ["BrowserPicker"]),
    ],
    targets: [
        // Everything testable without a UI: profiles, rules, URL transforms, journal.
        .target(name: "BrowserPickerCore"),
        .executableTarget(name: "BrowserPicker", dependencies: ["BrowserPickerCore"]),
        .testTarget(name: "BrowserPickerCoreTests", dependencies: ["BrowserPickerCore"]),
    ]
)
