// Runs a finished build's own check, and reads what it says.
import Foundation

struct CheckReport: Decodable {
    let platform: String
    let system: String
    let isFinished: Bool
    let entries: [String]
    let problem: String?
    let keepsComputers: Bool?

    /// Opens the Mac app as a person would run it, apart from its window coming to the front.
    static func mac(_ app: URL) throws -> CheckReport {
        let file = FileManager.default.temporaryDirectory.appending(path: "check-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Shell.run(
            ["open", "-g", "-n", "-W", "--stdout", file.path(percentEncoded: false), app.path(percentEncoded: false)]
                + ["--args", "--practice-check"])
        return try JSONDecoder().decode(CheckReport.self, from: Data(contentsOf: file))
    }

    /// Runs the Linux program on a plain system that has no Swift.
    static func linux(_ kind: String, in release: URL) throws -> CheckReport {
        let program = LinuxBuild.program(kind, in: release).path(percentEncoded: false)
        let platform = kind == "x86_64" ? "linux/amd64" : "linux/arm64"
        let text = try Shell.run(
            LinuxBuild.container([
                "--platform", platform, "-v", "\(program):/understory:ro", "debian:stable-slim", "/understory",
                "practice", "--check",
            ]))
        guard let line = text.split(separator: "\n").last(where: { $0.hasPrefix("{") }) else {
            throw BuildProblem(description: "Linux \(kind) reported nothing: \(text.suffix(300))")
        }
        return try JSONDecoder().decode(CheckReport.self, from: Data(line.utf8))
    }
}
