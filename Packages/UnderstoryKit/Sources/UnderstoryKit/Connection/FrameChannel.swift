// Describes a private line to a host that carries whole messages.
import Foundation

public protocol FrameChannel: Sendable {
    func send(_ frame: Data) async throws
    /// Nil once the other side has closed.
    func receive() async throws -> Data?
    func close() async
    /// Marks the certificate the other side showed. Empty where there is none.
    var certificateMark: Data { get }
}

public enum FrameLimit {
    /// A 20 MB file and its message around it, in JSON.
    public static let bytes = 28 * 1024 * 1024
    /// All a device may send before it is welcome.
    public static let beforeWelcome = 4096
}

public enum ConnectionError: Error, Equatable {
    case unreachable
    case wrongCertificate
    case closed
    case tooLarge
}
