// swift-tools-version: 6.2
// Builds the repository's own checks: the code standard, the signed builds and the visual record.
import PackageDescription

let package = Package(
    name: "Tools",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "RepositoryStandard"),
        .executableTarget(name: "SignedBuild"),
        .testTarget(name: "ToolsTests", dependencies: ["RepositoryStandard", "SignedBuild"]),
    ]
)
