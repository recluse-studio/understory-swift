// Holds what a person sent an agent: words, and the names of any images.
import Foundation

public struct ThreadMessage: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var text: String
    public let images: [String]

    public init(id: UUID = UUID(), text: String, images: [String] = []) {
        self.id = id
        self.text = text
        self.images = images
    }
}
