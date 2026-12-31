// Runs a command line tool to its end and returns what it printed.
import Foundation

public struct CommandOutput: Sendable {
    public let status: Int32
    public let text: String

    public static func run(_ arguments: [String], in folder: URL) throws -> CommandOutput {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/env")
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        return CommandOutput(status: process.terminationStatus, text: String(decoding: data, as: UTF8.self))
    }
}
