// swift-tools-version: 6.2
// Builds UnderstoryHost and the understory command, which run agents and serve devices on Mac and Linux.
import PackageDescription

let network: [Target.Dependency] = [
    .product(name: "NIOConcurrencyHelpers", package: "swift-nio"),
    .product(name: "NIOCore", package: "swift-nio"),
    .product(name: "NIOPosix", package: "swift-nio"),
    .product(name: "NIOSSL", package: "swift-nio-ssl"),
    .product(name: "X509", package: "swift-certificates"),
    .product(name: "Crypto", package: "swift-crypto"),
]

let package = Package(
    name: "UnderstoryHost",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "UnderstoryHost", targets: ["UnderstoryHost"]),
        .executable(name: "understory", targets: ["understory"]),
    ],
    dependencies: [
        .package(path: "../UnderstoryKit"),
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.106.0"),
        .package(url: "https://github.com/apple/swift-nio-ssl.git", from: "2.39.0"),
        .package(url: "https://github.com/apple/swift-certificates.git", from: "1.23.0"),
        .package(url: "https://github.com/apple/swift-crypto.git", from: "5.4.0"),
    ],
    targets: [
        .target(name: "UnderstoryHost", dependencies: ["UnderstoryKit"] + network),
        .executableTarget(name: "understory", dependencies: ["UnderstoryHost", "UnderstoryKit"]),
        .executableTarget(name: "AgentReplay", path: "Tests/AgentReplay"),
        .testTarget(
            name: "UnderstoryHostTests",
            dependencies: [
                "UnderstoryHost", "AgentReplay", "understory",
                .product(name: "UnderstoryTesting", package: "UnderstoryKit"),
            ],
            resources: [.copy("Recordings")]),
    ]
)
