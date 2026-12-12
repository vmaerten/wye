// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "wye",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "wye", targets: ["WyeApp"]),
    ],
    targets: [
        // Everything testable without a UI: profiles, rules, URL transforms, journal.
        .target(name: "WyeCore"),
        .executableTarget(name: "WyeApp", dependencies: ["WyeCore"]),
        .testTarget(name: "WyeCoreTests", dependencies: ["WyeCore"]),
    ]
)
