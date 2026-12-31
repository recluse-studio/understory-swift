// Reads which files changed between two saved moments, and the lines in each, from git's own comparison.
import Foundation
import UnderstoryKit

struct ChangeReader: Sendable {
    let git: GitCommand

    func files(from old: String, to new: String) async throws -> ChangeList {
        let counts = try await git("diff-tree", "-r", "-z", "-M", "--numstat", old, new).split(
            separator: "\0", omittingEmptySubsequences: false)
        let kinds = try await kinds(from: old, to: new)
        var files: [ChangeList.File] = []
        var place = 0
        while place < counts.count {
            let fields = counts[place].split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 3 else { break }
            // A renamed file has no path here. The old and new paths follow.
            let isRenamed = fields[2].isEmpty && place + 2 < counts.count
            let path = String(isRenamed ? counts[place + 2] : fields[2])
            files.append(
                .init(
                    path: path, earlierPath: isRenamed ? String(counts[place + 1]) : nil,
                    kind: isRenamed ? .renamed : kinds[path] ?? .edited, added: Int(fields[0]), removed: Int(fields[1]))
            )
            place += isRenamed ? 3 : 1
        }
        return ChangeList(files: files)
    }

    func lines(of path: String, from old: String, to new: String, ignoringSpace: Bool = false) async throws
        -> ChangedLines
    {
        let file = try await files(from: old, to: new).files.first { $0.path == path }
        let paths = [file?.earlierPath, path].compactMap(\.self).map { ":(top,literal)\($0)" }
        let space = ignoringSpace ? ["--ignore-all-space"] : []
        let patch = try await git.run(
            ["diff-tree", "-r", "-p", "-M", "--no-color", "--no-ext-diff"] + space + [old, new, "--"] + paths)
        return ChangedLines(patch: patch)
    }

    private func kinds(from old: String, to new: String) async throws -> [String: ChangeList.File.Kind] {
        let parts = try await git("diff-tree", "-r", "-z", "--no-renames", "--name-status", old, new).split(
            separator: "\0")
        return stride(from: 0, to: parts.count - 1, by: 2).reduce(into: [:]) { kinds, place in
            kinds[String(parts[place + 1])] = parts[place] == "A" ? .added : parts[place] == "D" ? .deleted : .edited
        }
    }
}
