// Chooses where paired computers and their tokens are kept on this device.
import Foundation
import UnderstoryKit

struct ComputerStore {
    var read: () throws -> [PairedComputer]
    var write: ([PairedComputer]) throws -> Void

    /// Practice and tests keep nothing.
    static var memory: ComputerStore { ComputerStore(read: { [] }, write: { _ in }) }

    /// The app's own keychain on iPhone and iPad. A Mac app downloaded from the web has none, so it uses a file only
    /// its owner can read, as the host does for its own tokens.
    static var standard: ComputerStore {
        #if os(macOS)
            file(URL.applicationSupportDirectory.appending(path: "Understory/computers.json"))
        #else
            ComputerStore(read: ComputerKeychain.read, write: ComputerKeychain.write)
        #endif
    }

    static func file(_ file: URL) -> ComputerStore {
        ComputerStore {
            guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { return [] }
            return try JSONDecoder().decode([PairedComputer].self, from: Data(contentsOf: file))
        } write: { computers in
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let new = file.appendingPathExtension("new")
            // Made private before it holds anything.
            guard
                FileManager.default.createFile(
                    atPath: new.path(percentEncoded: false), contents: nil, attributes: [.posixPermissions: 0o600])
            else { throw CocoaError(.fileWriteUnknown) }
            try JSONEncoder().encode(computers).write(to: new)
            _ = try FileManager.default.replaceItemAt(file, withItemAt: new)
        }
    }

    /// Proves the store works on this device, and leaves it as it was.
    func canKeep() -> Bool {
        do {
            let before = try read()
            let trial = PairedComputer(
                name: "Trial", addresses: [], port: 0, certificateMark: Data(), credential: .token("trial"))
            try write(before + [trial])
            let isKept = try read().last == trial
            try write(before)
            return isKept
        } catch { return false }
    }
}
