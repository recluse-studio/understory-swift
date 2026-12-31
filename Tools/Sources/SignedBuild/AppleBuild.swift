// Builds and signs the Mac, iPhone and iPad apps: one for testing, one for the App Store and one to download.
import Foundation

struct AppleBuild {
    let commit: PushedCommit
    let release: URL
    private static let team = "K6UNYT9332"
    private static let keychain = URL.homeDirectory.appending(path: "Library/Keychains/login.keychain-db")

    private var work: URL { release.appending(path: "work", directoryHint: .isDirectory) }
    var macApp: URL { release.appending(path: "mac/Understory.app") }
    var phoneApp: URL { release.appending(path: "phone/Understory.app") }
    var storeApp: URL { release.appending(path: "store/Understory.app") }
    var downloadApp: URL { release.appending(path: "download/Understory.app") }

    func mac() throws {
        try Shell.replace(macApp, with: build("mac", for: "platform=macOS,arch=arm64", products: "Release"))
        try addHelper(to: macApp)
        // Inside first, then the app that seals it.
        let identity =
            ["codesign", "--force", "--timestamp=none", "--options", "runtime"]
            + ["--keychain", Self.keychain.path(percentEncoded: false), "--sign", "Apple Development"]
        try Shell.run(
            identity + ["--identifier", "\(SignedBuild.bundleID).host", helper(in: macApp).path(percentEncoded: false)])
        try Shell.run(
            identity + ["--preserve-metadata=entitlements,identifier", macApp.path(percentEncoded: false)])
        try verify(macApp)
    }

    func phone() throws {
        try Shell.replace(
            phoneApp, with: build("phone", for: "generic/platform=iOS", products: "Release-iphoneos"))
        try verify(phoneApp)
    }

    /// The same app in Apple's sandbox. It holds no helper, so it connects to other computers only.
    func store() throws {
        let sandbox = [
            "ENABLE_APP_SANDBOX=YES", "ENABLE_OUTGOING_NETWORK_CONNECTIONS=YES", "ENABLE_USER_SELECTED_FILES=readonly",
        ]
        try Shell.replace(
            storeApp, with: build("store", for: "platform=macOS,arch=arm64", products: "Release", settings: sandbox))
        try verify(storeApp)
    }

    /// Signed with Developer ID and approved by Apple, by the packaging every Recluse app uses.
    func download() throws {
        try Shell.replace(downloadApp, with: macApp)
        // A development profile belongs to this Mac's own devices, not to a download.
        try? FileManager.default.removeItem(at: downloadApp.appending(path: "Contents/embedded.provisionprofile"))
        // Signing again keeps old permissions, and Apple refuses the one that lets a debugger in.
        try Shell.run(["codesign", "--remove-signature", downloadApp.path(percentEncoded: false)])
        let packaging = SignedBuild.root.appending(path: "../recluse-members/packaging/lib.sh").standardizedFileURL
        let script = """
            . "$LIB"
            OUT="$DOWNLOADS"
            sign "$APP" --code-signature-flags runtime --code-signature-flags Contents/Helpers/understory:runtime \
              --binary-identifier "Contents/Helpers/understory:\(SignedBuild.bundleID).host"
            release understory-swift Understory "$APP"
            """
        let places = [
            "LIB": packaging, "APP": downloadApp, "DOWNLOADS": downloadApp.deletingLastPathComponent(),
        ].mapValues { $0.path(percentEncoded: false) }
        try Shell.run(["bash", "-c", script], log: work.appending(path: "download.log"), environment: places)
        try verify(downloadApp)
    }

    private func helper(in app: URL) -> URL { app.appending(path: "Contents/Helpers/understory") }

    private func addHelper(to app: URL) throws {
        let package = commit.source.appending(path: "Packages/UnderstoryHost")
        let scratch = work.appending(path: "host").path(percentEncoded: false)
        let build = ["swift", "build", "-c", "release", "--product", "understory", "--scratch-path", scratch]
        try Shell.run(build, in: package, log: work.appending(path: "host.log"))
        let products = try Shell.run(build + ["--show-bin-path"], in: package)
        try Shell.replace(helper(in: app), with: URL(filePath: products).appending(path: "understory"))
        try Shell.run(["strip", "-S", "-x", helper(in: app).path(percentEncoded: false)])
        let plist = "\(SignedBuild.bundleID).host.plist"
        try Shell.replace(
            app.appending(path: "Contents/Library/LaunchAgents/\(plist)"),
            with: commit.source.appending(path: "Configuration/\(plist)"))
    }

    /// Builds with the development identity already on this Mac. It creates and unlocks no keychain.
    private func build(_ name: String, for destination: String, products: String, settings: [String] = []) throws
        -> URL
    {
        let derived = work.appending(path: "derived-\(name)")
        let command =
            [
                "xcodebuild", "-project", "Understory.xcodeproj", "-scheme", "Understory", "-configuration", "Release",
                "-destination", destination, "-derivedDataPath", derived.path(percentEncoded: false),
                "-allowProvisioningUpdates",
            ] + (try account()) + [
                "CODE_SIGN_STYLE=Automatic", "DEVELOPMENT_TEAM=\(Self.team)", "CODE_SIGN_IDENTITY=Apple Development",
                "CURRENT_PROJECT_VERSION=\(commit.number)",
            ] + settings + ["build"]
        try Shell.run(command, in: commit.source, log: work.appending(path: "\(name).log"))
        return derived.appending(path: "Build/Products/\(products)/Understory.app")
    }

    /// The App Store Connect key this Mac already uses, by its place. Its contents are never read here.
    private func account() throws -> [String] {
        let words = try Shell.run([
            "bash", "-c", "source ~/.appstoreconnect/env; echo \"$ASC_KEY_PATH\n$ASC_KEY_ID\n$ASC_ISSUER_ID\"",
        ]).components(separatedBy: "\n")
        guard words.count == 3 else { throw BuildProblem(description: "~/.appstoreconnect/env is not complete.") }
        return ["-authenticationKeyPath", words[0], "-authenticationKeyID", words[1]]
            + ["-authenticationKeyIssuerID", words[2]]
    }

    private func verify(_ app: URL) throws {
        try Shell.run(["codesign", "--verify", "--deep", "--strict", app.path(percentEncoded: false)])
        print("Signed: \(app.path(percentEncoded: false))")
    }
}
