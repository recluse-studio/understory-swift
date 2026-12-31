// swift-tools-version: 6.2
// Builds UnderstoryKit: what a thread is and how it behaves, on every platform.
import PackageDescription

let package = Package(
    name: "UnderstoryKit",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [.library(name: "UnderstoryKit", targets: ["UnderstoryKit"])],
    targets: [
        .target(name: "UnderstoryKit"),
        .testTarget(name: "UnderstoryKitTests", dependencies: ["UnderstoryKit"]),
    ]
)
