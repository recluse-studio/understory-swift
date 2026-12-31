// Saves every thread as a file of events in order, so a crash never loses finished work.
import Foundation

public actor ThreadLog {
    private let folder: URL
    private var states: [ThreadID: ThreadState] = [:]
    /// Told of each saved event in order, before anything else can be saved.
    private let announce: @Sendable (ThreadEvent, ThreadState) -> Void
    /// Files that could not be read, by name. They are left exactly as they were.
    public private(set) var unreadable: [String: String] = [:]

    public init(folder: URL, announce: @escaping @Sendable (ThreadEvent, ThreadState) -> Void = { _, _ in }) throws {
        self.folder = folder
        self.announce = announce
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "jsonl" {
            do {
                if let state = try Self.recover(file), !state.isDeleted { states[state.id] = state }
            } catch {
                unreadable[file.lastPathComponent] = String(describing: error)
            }
        }
    }

    public var threads: [ThreadState] { states.values.sorted { $0.changedAt > $1.changedAt } }

    public func thread(_ id: ThreadID) -> ThreadState? { states[id] }

    /// Saves an event, then returns it. Nothing is announced that is not already in the file.
    @discardableResult
    public func append(_ kind: ThreadEvent.Kind, to id: ThreadID, at time: Date = Date()) throws -> ThreadEvent {
        let event = ThreadEvent(sequence: (states[id]?.lastSequence ?? 0) + 1, time: time, thread: id, kind: kind)
        guard states[id] != nil || ThreadState(event) != nil else { throw ThreadLogError.unknownThread(id) }
        try write(event)
        if states[id] == nil { states[id] = ThreadState(event) } else { states[id]?.apply(event) }
        if let state = states[id] { announce(event, state) }
        if kind == .deleted { states[id] = nil }
        return event
    }

    public func events(of id: ThreadID, after sequence: Int = 0) throws -> [ThreadEvent] {
        try ThreadReplay(Data(contentsOf: file(id))).events.filter { $0.sequence > sequence }
    }

    private func file(_ id: ThreadID) -> URL { folder.appending(path: "\(id).jsonl") }

    private func write(_ event: ThreadEvent) throws {
        let file = file(event.thread)
        if !FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
            try Data().write(to: file, options: .withoutOverwriting)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o600], ofItemAtPath: file.path(percentEncoded: false))
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: JSONEncoder.history.encode(event) + [UInt8(ascii: "\n")])
        if event.mustReachDisk { try handle.synchronize() }
    }

    /// Moves a torn last line into `<thread>.torn` and cuts it from the history.
    private static func recover(_ file: URL) throws -> ThreadState? {
        let data = try Data(contentsOf: file)
        let replay = try ThreadReplay(data)
        guard !replay.torn.isEmpty else { return replay.state }
        try replay.torn.write(to: file.deletingPathExtension().appendingPathExtension("torn"))
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.truncate(atOffset: UInt64(data.count - replay.torn.count))
        try handle.synchronize()
        return replay.state
    }
}

public enum ThreadLogError: Error, Equatable { case unknownThread(ThreadID) }
