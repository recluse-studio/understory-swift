// Rebuilds a thread from its history file, setting aside a last line cut short by a crash.
import Foundation

public struct ThreadReplay: Sendable {
    public private(set) var state: ThreadState?
    public private(set) var events: [ThreadEvent] = []
    /// Bytes at the end that never became a whole event.
    public private(set) var torn = Data()

    public init(_ data: Data) throws {
        let decoder = JSONDecoder.history
        var start = data.startIndex
        while let end = data[start...].firstIndex(of: UInt8(ascii: "\n")) {
            if end > start { try add(decoder.decode(ThreadEvent.self, from: data[start..<end])) }
            start = data.index(after: end)
        }
        torn = Data(data[start...])
    }

    private mutating func add(_ event: ThreadEvent) {
        events.append(event)
        if state == nil { state = ThreadState(event) } else { state?.apply(event) }
    }
}

extension JSONDecoder {
    /// Times are whole and fractional seconds since 1970, which survive a round trip exactly.
    public static var history: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}

extension JSONEncoder {
    public static var history: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}
