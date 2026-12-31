// Writes a file that only its owner can read, from its first byte.
import Foundation

enum PrivateFile {
    static func write(_ data: Data, to file: URL) throws {
        let draft = file.appendingPathExtension("new")
        let path = draft.path(percentEncoded: false)
        try? FileManager.default.removeItem(at: draft)
        guard FileManager.default.createFile(atPath: path, contents: data, attributes: [.posixPermissions: 0o600])
        else { throw CocoaError(.fileWriteUnknown) }
        guard rename(path, file.path(percentEncoded: false)) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }
}
