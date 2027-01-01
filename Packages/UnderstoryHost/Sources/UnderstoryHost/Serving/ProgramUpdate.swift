// Notices that the program this process runs was replaced on disk, and carries on as the new one.
import Foundation

public struct ProgramUpdate: Sendable {
    private struct Version: Equatable {
        let number: UInt64
        let changed: Date
        let size: UInt64
    }

    private let path: String
    private let first: Version?

    /// Made when the program starts, while the file is still the one that runs.
    public init(path: String) {
        self.path = path
        first = Self.version(of: path)
    }

    /// Returns once a whole new program is in place and nothing would be cut short.
    public func wait(every pause: Duration = .seconds(2), until isIdle: @Sendable () async -> Bool) async {
        var last = first
        while !Task.isCancelled {
            try? await Task.sleep(for: pause)
            let now = Self.version(of: path)
            // Seen twice the same, so it is not still being copied.
            let isWhole = now != nil && now == last && FileManager.default.isExecutableFile(atPath: path)
            last = now
            if isWhole, now != first, await isIdle(), !Task.isCancelled { return }
        }
    }

    /// Becomes the new program, with the same process number. Comes back only if that failed.
    public func begin() {
        var words: [UnsafeMutablePointer<CChar>?] = ([path] + CommandLine.arguments.dropFirst()).map { strdup($0) }
        words.append(nil)
        execv(path, &words)
    }

    private static func version(of path: String) -> Version? {
        guard let facts = try? FileManager.default.attributesOfItem(atPath: path),
            let number = (facts[.systemFileNumber] as? NSNumber)?.uint64Value,
            let changed = facts[.modificationDate] as? Date,
            let size = (facts[.size] as? NSNumber)?.uint64Value
        else { return nil }
        return Version(number: number, changed: changed, size: size)
    }
}
