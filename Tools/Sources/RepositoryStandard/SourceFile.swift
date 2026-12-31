// Reads one tracked file and knows which parts of the standard apply to it.
import Foundation

public struct SourceFile: Sendable {
    public let path: String
    public let lines: [Substring]

    public init(path: String, text: String) {
        self.path = path
        lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    }

    public var fileName: String { path.split(separator: "/").last.map(String.init) ?? path }
    public var stem: String { fileName.split(separator: ".").first.map(String.init) ?? fileName }
    public var isSwift: Bool { path.hasSuffix(".swift") }
    public var isManifest: Bool { fileName == "Package.swift" }
    public var isTest: Bool { path.contains("/Tests/") }
    public var lineCount: Int { lines.last?.isEmpty == true ? lines.count - 1 : lines.count }

    /// Everything git tracks or is about to, apart from what `poise sync` owns.
    public static func tracked(in root: URL) throws -> [SourceFile] {
        let listing = try CommandOutput.run(["git", "ls-files", "-co", "--exclude-standard", "-z"], in: root)
        return listing.text.split(separator: "\0").map(String.init).compactMap { path in
            let owned = ["Packages/PoiseKit/", "Packages/poise/", "Packages/.agents/", "Packages/.poise-lock.json"]
            guard !owned.contains(where: path.hasPrefix) else { return nil }
            let file = root.appending(path: path)
            guard FileManager.default.fileExists(atPath: file.path()) else { return nil }
            return SourceFile(path: path, text: (try? String(contentsOf: file, encoding: .utf8)) ?? "")
        }
    }
}
