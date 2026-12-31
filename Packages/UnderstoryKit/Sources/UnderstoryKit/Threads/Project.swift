// Names a folder of work that threads belong to.
import Foundation

public struct Project: Codable, Sendable, Equatable, Identifiable {
    public let folder: String
    public var name: String
    public var id: String { folder }

    public init(folder: String, name: String? = nil) {
        self.folder = folder
        self.name = name ?? URL(filePath: folder).lastPathComponent
    }
}
