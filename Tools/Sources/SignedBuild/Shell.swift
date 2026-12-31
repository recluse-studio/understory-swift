// Runs the tools a build needs. A tool that fails stops the build and says why.
import Foundation

enum Shell {
    /// Returns what the tool printed. Long output is kept in a log beside the build.
    @discardableResult
    static func run(
        _ arguments: [String], in folder: URL = SignedBuild.root, log: URL? = nil,
        environment: [String: String] = [:]
    ) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/env")
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { $1 }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        if let log { try Data(text.utf8).write(to: log) }
        guard process.terminationStatus == 0 else {
            let errors = text.split(separator: "\n").filter { $0.contains("error:") }
            let words = (errors.isEmpty ? text.split(separator: "\n").suffix(12) : errors.prefix(12)[...])
                .joined(separator: "\n")
            throw BuildProblem(description: "\(arguments.prefix(3).joined(separator: " ")) failed:\n\(words)")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func replace(_ place: URL, with item: URL) throws {
        try FileManager.default.createDirectory(
            at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: place)
        try run(["ditto", item.path(percentEncoded: false), place.path(percentEncoded: false)])
    }
}
