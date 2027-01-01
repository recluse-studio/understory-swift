// Proves that every signed build is signed as it should be and really runs, on the device it is made for.
import Foundation
import Testing

@testable import SignedBuild

@Suite(.serialized)
struct SignedBuildTests {
    private static let release = SignedBuild.release
    private static let mac = release.appending(path: "mac/Understory.app")
    private static let phone = release.appending(path: "phone/Understory.app")
    private static let store = release.appending(path: "store/Understory.app")
    private static let download = release.appending(path: "download/Understory.app")

    @Test func everyBuildRuns() throws {
        for app in [Self.mac, Self.phone, Self.store, Self.download] { try checkSignature(app) }
        try checkStoreEdition()
        try Shell.run(["xcrun", "stapler", "validate", Self.download.path(percentEncoded: false)])
        try Shell.run(["spctl", "-a", "-vv", Self.download.path(percentEncoded: false)])
        for app in [Self.mac, Self.download] { try checkRealThread(app) }
        try checkLinux()
    }

    /// Apart from the rest, since it takes over the person's own devices.
    @Test func phoneBuildRunsOnEveryDevice() throws {
        for device in [DeviceInstall.iPhone, .iPad] {
            try device.install(Self.phone)
            #expect(try device.staysOpen(), "The app closed on the \(device.name)")
        }
    }

    private func checkSignature(_ app: URL) throws {
        let path = app.path(percentEncoded: false)
        try Shell.run(["codesign", "--verify", "--deep", "--strict", path])
        let signature = try Shell.run(["codesign", "-dvv", path])
        #expect(signature.contains("TeamIdentifier=K6UNYT9332"), "\(path)")
        let authority = app == Self.download ? "Developer ID Application" : "Apple Development"
        #expect(signature.contains("Authority=\(authority)"), "\(path)")
        if app != Self.phone { #expect(signature.contains("(runtime)"), "\(path) has no hardened runtime") }
    }

    /// Runs the real host on a bare Linux system, which has no certificates of its own, and asks it for its threads.
    private func checkLinux() throws {
        for kind in LinuxBuild.kinds {
            let program = LinuxBuild.program(kind, in: Self.release).path(percentEncoded: false)
            let script = """
                export UNDERSTORY_HOME=/tmp/home
                understory serve --port 0 >/dev/null 2>&1 &
                for _ in $(seq 120); do [ -f /tmp/home/host.json ] && break; sleep 0.5; done
                timeout 30 understory threads
                """
            let said = try Shell.run(
                LinuxBuild.container([
                    "--platform", kind == "x86_64" ? "linux/amd64" : "linux/arm64", "-v",
                    "\(program):/usr/local/bin/understory:ro", "debian:stable-slim", "bash", "-c", script,
                ]))
            #expect(said.contains("No threads yet."), "Linux \(kind) said: \(said)")
        }
    }

    /// Apple's sandbox, and no program that runs agents.
    private func checkStoreEdition() throws {
        let path = Self.store.path(percentEncoded: false)
        let rights = try Shell.run(["codesign", "-d", "--entitlements", "-", "--xml", path])
        #expect(rights.contains("com.apple.security.app-sandbox</key><true/>"))
        #expect(!FileManager.default.fileExists(atPath: path + "/Contents/Helpers"))
    }

    /// Starts the host inside a signed Mac app, in a folder of its own, and has Claude answer one short message.
    private func checkRealThread(_ app: URL) throws {
        let place = FileManager.default.temporaryDirectory.appending(path: "check-\(UUID())")
        let (home, project) = (place.appending(path: "home"), place.appending(path: "project"))
        defer { try? FileManager.default.removeItem(at: place) }
        for folder in [home, project] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        // It keeps to this Mac, so a test is never announced to the network.
        let settings = #"""
            {"newThread":{"agent":"claude","permission":"ask"},"usesWorktree":false,"allowsOtherDevices":false,
            "keepsAwake":false}
            """#
        try Data(settings.utf8).write(to: home.appending(path: "settings.json"))
        let program = app.appending(path: "Contents/Helpers/understory").path(percentEncoded: false)
        let host = Process()
        host.executableURL = URL(filePath: program)
        host.arguments = ["serve", "--port", "0"]
        host.environment = ProcessInfo.processInfo.environment.merging(
            ["UNDERSTORY_HOME": home.path(percentEncoded: false)]) { $1 }
        host.standardOutput = FileHandle.nullDevice
        try host.run()
        defer {
            host.terminate()
            host.waitUntilExit()
        }
        let started = Date()
        while !FileManager.default.fileExists(atPath: home.appending(path: "host.json").path(percentEncoded: false)) {
            guard Date().timeIntervalSince(started) < 60 else {
                throw BuildProblem(description: "The host never started")
            }
            Thread.sleep(forTimeInterval: 0.1)
        }
        let said = try Shell.run([
            "env", "UNDERSTORY_HOME=\(home.path(percentEncoded: false))", program, "start",
            "Reply with one word, the opposite of low. Use no tools.", "--project",
            project.path(percentEncoded: false), "--agent", "claude", "--here", "--wait",
        ])
        #expect(said.lowercased().contains("high"), "\(said)")
    }
}
