// Makes every build of Understory from what is on GitHub. Leaves them in Release, and publishes nothing.
import Foundation

@main
struct SignedBuild {
    static let bundleID = "studio.recluse.understory"
    static let root = URL(filePath: #filePath).appending(path: "../../../..").standardizedFileURL
    static let release = root.appending(path: "Release", directoryHint: .isDirectory)

    /// With names, makes only those: mac, phone, store, download, linux.
    static func main() async {
        do {
            let wanted = Set(CommandLine.arguments.dropFirst())
            func wants(_ name: String) -> Bool { wanted.isEmpty || wanted.contains(name) }
            let commit = try PushedCommit.fetch(root, into: release.appending(path: "work/source"))
            print("Building \(commit.short), build \(commit.number).")
            let apple = AppleBuild(commit: commit, release: release)
            if wants("mac") { try apple.mac() }
            if wants("phone") { try apple.phone() }
            if wants("store") { try apple.store() }
            if wants("download") { try apple.download() }
            if wants("linux") { try LinuxBuild(commit: commit, release: release).build() }
            print("Every build asked for is in \(release.path(percentEncoded: false)).")
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }
}

struct BuildProblem: Error, CustomStringConvertible { let description: String }
