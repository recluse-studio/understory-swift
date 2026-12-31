// Keeps a host's settings in one small file.
import Foundation

public actor SettingsStore {
    private let file: URL
    public private(set) var settings: HostSettings
    private let changed: @Sendable (HostSettings) async -> Void

    public init(file: URL, changed: @escaping @Sendable (HostSettings) async -> Void = { _ in }) throws {
        self.file = file
        self.changed = changed
        let exists = FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        settings =
            exists ? try JSONDecoder.history.decode(HostSettings.self, from: Data(contentsOf: file)) : HostSettings()
    }

    public func save(_ new: HostSettings) async throws {
        guard new != settings else { return }
        try JSONEncoder.history.encode(new).write(to: file, options: .atomic)
        settings = new
        await changed(new)
    }
}
