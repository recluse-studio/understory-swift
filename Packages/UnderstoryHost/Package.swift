// swift-tools-version: 6.2
// Builds UnderstoryHost and the understory command, which run agents and serve devices on Mac and Linux.
import PackageDescription

let package = Package(
    name: "UnderstoryHost",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "UnderstoryHost", targets: ["UnderstoryHost"]),
        .executable(name: "understory", targets: ["understory"]),
    ],
    dependencies: [.package(path: "../UnderstoryKit")],
    targets: [
        .target(name: "UnderstoryHost", dependencies: ["UnderstoryKit"]),
        .executableTarget(name: "understory", dependencies: ["UnderstoryHost"]),
        .testTarget(name: "UnderstoryHostTests", dependencies: ["UnderstoryHost"]),
    ]
)
