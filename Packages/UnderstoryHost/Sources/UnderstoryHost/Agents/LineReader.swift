// Reads a program's output one line at a time. Unread output waits in the pipe, so memory stays small.
import Foundation

final class LineReader: @unchecked Sendable {
    private static let maxLine = 32 * 1024 * 1024
    private let file: Int32
    private let queue: DispatchQueue
    /// Touched only on the queue.
    private var held = Data()
    private var searched = 0
    private let lock = NSLock()
    private var isClosed = false

    init(_ file: Int32, name: String) {
        self.file = file
        queue = DispatchQueue(label: "studio.recluse.understory.\(name)")
    }

    deinit { close(file) }

    /// Nil at the end of the output, or once stopped.
    func next() async -> String? {
        await withCheckedContinuation { line in queue.async { line.resume(returning: self.read()) } }
    }

    /// Ends a read that is waiting, even if something still holds the other end.
    func stop() { lock.withLock { isClosed = true } }

    private func read() -> String? {
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while true {
            if let end = held[(held.startIndex + searched)...].firstIndex(of: UInt8(ascii: "\n")) {
                let line = String(decoding: held[..<end], as: UTF8.self)
                held = Data(held[held.index(after: end)...])
                searched = 0
                return line
            }
            searched = held.count
            var ready = pollfd(fd: file, events: Int16(POLLIN), revents: 0)
            let found = poll(&ready, 1, 200)
            if found == 0 || (found < 0 && errno == EINTR) {
                if lock.withLock({ isClosed }) { return nil }
                continue
            }
            let count = Foundation.read(file, &chunk, chunk.count)
            guard count > 0, held.count < Self.maxLine else {
                defer { (held, searched) = (Data(), 0) }
                return held.isEmpty || count > 0 ? nil : String(decoding: held, as: UTF8.self)
            }
            held.append(contentsOf: chunk[..<count])
        }
    }
}
