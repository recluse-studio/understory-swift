// swift-tools-version: 6.2
// Builds UnderstoryUI: every screen of the Mac, iPhone and iPad app.
import PackageDescription

/// Views and what they read stay on the main thread.
let main: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "UnderstoryUI",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [.library(name: "UnderstoryUI", targets: ["UnderstoryUI"])],
    dependencies: [.package(path: "../UnderstoryKit"), .package(path: "../PoiseKit")],
    targets: [
        .target(name: "UnderstoryUI", dependencies: ["UnderstoryKit", "PoiseKit"], swiftSettings: main),
        .testTarget(
            name: "UnderstoryUITests",
            dependencies: [
                "UnderstoryUI", "UnderstoryKit", .product(name: "UnderstoryTesting", package: "UnderstoryKit"),
            ],
            swiftSettings: main),
    ]
)
