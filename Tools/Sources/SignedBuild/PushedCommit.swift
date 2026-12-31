// Finds the commit to build, refuses unless GitHub has it, and copies it fresh from there.
import Foundation

struct PushedCommit {
    let hash: String
    /// How many commits came before it, which only ever grows.
    let number: Int
    let source: URL
    var short: String { String(hash.prefix(7)) }

    static func fetch(_ root: URL, into source: URL) throws -> PushedCommit {
        guard try Shell.run(["git", "status", "--porcelain"], in: root).isEmpty else {
            throw BuildProblem(description: "Commit first. A build is made only from what is on GitHub.")
        }
        try Shell.run(["git", "fetch", "-q", "origin"], in: root)
        let hash = try Shell.run(["git", "rev-parse", "HEAD"], in: root)
        guard try hash == Shell.run(["git", "rev-parse", "origin/main"], in: root) else {
            throw BuildProblem(description: "Push first. A build is made only from what is on GitHub.")
        }
        let address = try Shell.run(["git", "remote", "get-url", "origin"], in: root)
        let path = source.path(percentEncoded: false)
        if !FileManager.default.fileExists(atPath: path + "/.git") {
            try Shell.run(["git", "clone", "-q", address, path], in: root)
        }
        try Shell.run(["git", "fetch", "-q", "origin"], in: source)
        try Shell.run(["git", "checkout", "-q", "--detach", hash], in: source)
        let number = try Shell.run(["git", "rev-list", "--count", hash], in: source)
        return PushedCommit(hash: hash, number: Int(number) ?? 1, source: source)
    }
}
