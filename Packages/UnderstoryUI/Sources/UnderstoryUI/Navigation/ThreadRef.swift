// Points at a thread on one computer, so a window can open it again later.
import Foundation
import UnderstoryKit

public struct ThreadRef: Codable, Hashable, Sendable {
    public let computer: UUID
    public let thread: ThreadID

    public init(computer: UUID, thread: ThreadID) {
        self.computer = computer
        self.thread = thread
    }
}
