// Runs a built program for a test and keeps what it printed.
import Foundation

@testable import UnderstoryHost

struct BuiltProgram {
    struct Result: Equatable {
        let code: Int32
        let printed: String
        let complaint: String
    }

    private let path: String
    private let variables: [String: String]

    init(_ name: String, home: URL) throws {
        path = try Self.find(name)
        var variables = ProcessInfo.processInfo.environment
        variables["UNDERSTORY_HOME"] = home.path(percentEncoded: false)
        self.variables = variables
    }

    /// Programs are built beside the tests, a few folders up from their resources.
    static func find(_ name: String) throws -> String {
        var place = Bundle.module.bundleURL
        for _ in 0..<6 {
            place.deleteLastPathComponent()
            let path = place.appending(path: name).path(percentEncoded: false)
            if FileManager.default.isExecutableFile(atPath: path) { return path }
        }
        throw CocoaError(.fileNoSuchFile)
    }

    /// The same program at another place, where a test may replace it.
    init(copiedTo place: URL, of name: String, home: URL) throws {
        try FileManager.default.copyItem(atPath: Self.find(name), toPath: place.path(percentEncoded: false))
        var variables = ProcessInfo.processInfo.environment
        variables["UNDERSTORY_HOME"] = home.path(percentEncoded: false)
        (path, self.variables) = (place.path(percentEncoded: false), variables)
    }

    func start(_ arguments: [String]) throws -> ChildProcess {
        try ChildProcess(path, arguments, folder: "/", environment: variables)
    }

    func run(_ arguments: String...) async throws -> Result {
        let process = try start(arguments)
        await process.closeInput()
        var lines: [String] = []
        while let line = await process.nextLine() { lines.append(line) }
        let (code, errors) = await process.result()
        return Result(code: code, printed: lines.joined(separator: "\n"), complaint: errors)
    }
}
