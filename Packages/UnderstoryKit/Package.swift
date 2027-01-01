// swift-tools-version: 6.2
// Builds UnderstoryKit: what a thread is and how it behaves, on every platform.
import PackageDescription

let package = Package(
    name: "UnderstoryKit",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [
        .library(name: "UnderstoryKit", targets: ["UnderstoryKit"]),
        // A scripted agent for automatic tests. Nothing that ships may use it.
        .library(name: "UnderstoryTesting", targets: ["UnderstoryTesting"]),
    ],
    targets: [
        .target(name: "UnderstoryKit"),
        .target(name: "UnderstoryTesting", dependencies: ["UnderstoryKit"], path: "Tests/UnderstoryTesting"),
        .testTarget(name: "UnderstoryKitTests", dependencies: ["UnderstoryKit", "UnderstoryTesting"]),
    ]
)
