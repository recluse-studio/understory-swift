// Gathers every break of the code standard in the repository, and the files worth splitting soon.
import Foundation

public struct StandardReport: Sendable {
    public private(set) var problems: [String] = []
    public private(set) var longFiles: [String] = []

    public init(root: URL) async throws {
        let files = try SourceFile.tracked(in: root)
        for file in files {
            for rule in StandardRule.all {
                problems += rule.check(file).map {
                    StandardRule.Problem(file: file.path, line: $0.line, rule: $0.rule).description
                }
            }
            if file.isSwift, file.lineCount > StandardRule.aim { longFiles.append("\(file.path): \(file.lineCount)") }
        }
        let swiftFiles = files.filter(\.isSwift).map(\.path)
        async let layout = Self.formatProblems(swiftFiles, root: root)
        async let poise = Self.poiseProblems(root: root)
        async let builds = Self.buildProblems(root: root)
        problems += try await layout + poise + builds
    }

    static func formatProblems(_ files: [String], root: URL) async throws -> [String] {
        let lint = ["swift", "format", "lint", "--strict", "--parallel", "--configuration", ".swift-format"]
        let result = try CommandOutput.run(lint + files, in: root)
        return result.status == 0 ? [] : result.text.split(separator: "\n").map(String.init)
    }

    /// PoiseKit must be exactly what `poise sync` wrote.
    static func poiseProblems(root: URL) async throws -> [String] {
        struct Lock: Decodable { let files: [String: String] }
        let packages = root.appending(path: "Packages")
        let lock = try JSONDecoder().decode(
            Lock.self, from: Data(contentsOf: packages.appending(path: ".poise-lock.json")))
        let names = lock.files.keys.sorted()
        let sums = try CommandOutput.run(["shasum", "-a", "256"] + names, in: packages)
        let found = Set(sums.text.split(separator: "\n").map(String.init))
        return names.compactMap { name in
            guard let sum = lock.files[name], !found.contains("\(sum)  \(name)") else { return nil }
            return "Packages/\(name): differs from what poise sync wrote"
        }
    }

    static func buildProblems(root: URL) async throws -> [String] {
        let packages = ["PoiseKit", "UnderstoryKit", "UnderstoryHost", "UnderstoryUI"]
        return try await withThrowingTaskGroup(of: String?.self) { group in
            for name in packages {
                group.addTask {
                    let folder = root.appending(path: "Packages/\(name)")
                    let build = try CommandOutput.run(["swift", "build", "-q"], in: folder)
                    return build.status == 0 ? nil : "Packages/\(name) does not build:\n\(build.text.suffix(2000))"
                }
            }
            return try await group.reduce(into: []) { found, problem in if let problem { found.append(problem) } }
        }
    }
}
