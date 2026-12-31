// Proves that every signed build finishes the same practice thread, on the device it is made for.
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

    @Test func everyBuildFinishesThePracticeThread() throws {
        for app in [Self.mac, Self.phone, Self.store, Self.download] { try checkSignature(app) }
        try checkStoreEdition()
        try Shell.run(["xcrun", "stapler", "validate", Self.download.path(percentEncoded: false)])
        try Shell.run(["spctl", "-a", "-vv", Self.download.path(percentEncoded: false)])

        let realHost = URL.homeDirectory.appending(path: ".understory/host.json").path(percentEncoded: false)
        let hadHost = FileManager.default.fileExists(atPath: realHost)
        let first = try CheckReport.mac(Self.mac)
        #expect(first.isFinished && first.entries.count > 5, "\(first)")
        var others = try [Self.store, Self.download].map(CheckReport.mac)
        #expect(FileManager.default.fileExists(atPath: realHost) == hadHost, "A check touched the real host")
        others += try LinuxBuild.kinds.map { try CheckReport.linux($0, in: Self.release) }
        for device in [DeviceInstall.iPhone, .iPad] {
            try device.install(Self.phone)
            others.append(try device.check())
        }
        others += try checkAgainstTheMac()
        for report in others {
            #expect(report.isFinished, "\(report.platform): \(report.problem ?? "no reason given")")
            #expect(report.entries == first.entries, "\(report.platform) played a different thread")
            #expect(report.keepsComputers != false, "\(report.platform) could not keep a paired computer")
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

    /// Apple's sandbox, and no program that runs agents.
    private func checkStoreEdition() throws {
        let path = Self.store.path(percentEncoded: false)
        let rights = try Shell.run(["codesign", "-d", "--entitlements", "-", "--xml", path])
        #expect(rights.contains("com.apple.security.app-sandbox</key><true/>"))
        #expect(!FileManager.default.fileExists(atPath: path + "/Contents/Helpers"))
        #expect(!FileManager.default.fileExists(atPath: path + "/Contents/Library/LaunchAgents"))
    }

    /// Runs the host inside the signed Mac app, connects each device to it and plays the thread there.
    private func checkAgainstTheMac() throws -> [CheckReport] {
        let program = Self.mac.appending(path: "Contents/Helpers/understory")
        let home = FileManager.default.temporaryDirectory.appending(path: "check-host-\(UUID())")
        defer { try? FileManager.default.removeItem(at: home) }
        let place = ["UNDERSTORY_HOME": home.path(percentEncoded: false)]
        let host = Process()
        host.executableURL = program
        host.arguments = ["practice", "--scene", "empty"]
        host.environment = ProcessInfo.processInfo.environment.merging(place) { $1 }
        host.standardOutput = FileHandle.nullDevice
        try host.run()
        defer {
            host.terminate()
            host.waitUntilExit()
        }
        let started = Date()
        while !FileManager.default.fileExists(atPath: home.appending(path: "host.json").path(percentEncoded: false)) {
            guard Date().timeIntervalSince(started) < 20 else {
                throw BuildProblem(description: "The host never started")
            }
            Thread.sleep(forTimeInterval: 0.1)
        }
        struct Address: Decodable { let port: Int }
        let port = try JSONDecoder().decode(Address.self, from: Data(contentsOf: home.appending(path: "host.json")))
            .port
        // Tailscale tells the host that both devices belong to the same person, so neither has to be allowed.
        let tailscale = "/Applications/Tailscale.app/Contents/MacOS/Tailscale"
        let address = try Shell.run([tailscale, "ip", "-4"])
        return try [DeviceInstall.iPhone, .iPad].map { device in
            let allowing = Process()
            allowing.executableURL = program
            allowing.arguments = ["allow"]
            allowing.environment = host.environment
            let said = Pipe()
            allowing.standardOutput = said
            try allowing.run()
            // It speaks once the host is open to other devices.
            _ = said.fileHandleForReading.availableData
            let report = try device.check(["--connect", "\(address):\(port)"])
            allowing.waitUntilExit()
            #expect(allowing.terminationStatus == 0, "\(device.name) was not let in")
            return report
        }
    }
}
