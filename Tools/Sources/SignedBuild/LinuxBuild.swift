// Builds the Linux program in a container: one file for each kind of computer, needing nothing else installed.
import Foundation

struct LinuxBuild {
    /// A machine started with Rosetta. The other emulator, QEMU, sometimes crashes the Intel program as it starts.
    static let context = "colima-understory-swift"
    static let kinds = ["aarch64", "x86_64"]
    let commit: PushedCommit
    let release: URL

    static func program(_ kind: String, in release: URL) -> URL {
        release.appending(path: "linux/understory-\(kind)")
    }

    func build() throws {
        try FileManager.default.createDirectory(
            at: release.appending(path: "linux"), withIntermediateDirectories: true)
        for kind in Self.kinds {
            let build =
                "swift build -c release --product understory --swift-sdk \(kind)-swift-linux-musl --scratch-path /static/\(kind) -Xlinker -s"
            let script = "\(build) && install -m 755 $(\(build) --show-bin-path)/understory /out/understory-\(kind)"
            try Shell.run(
                Self.container([
                    "-v", "\(commit.source.path(percentEncoded: false)):/src",
                    "-v", "\(release.appending(path: "linux").path(percentEncoded: false)):/out",
                    "-v", "us-static:/static", "-v", "us-cache:/root/.cache", "-v", "us-sdk:/root/.swiftpm",
                    "-w", "/src/Packages/UnderstoryHost", "swift:6.4", "bash", "-c", script,
                ]), log: release.appending(path: "work/linux-\(kind).log"))
            print("Built: \(Self.program(kind, in: release).path(percentEncoded: false))")
        }
    }

    static func container(_ arguments: [String]) -> [String] {
        ["docker", "--context", context, "run", "--rm", "--init"] + arguments
    }
}
