// Talks JSON-RPC with an agent's program: asks, tells, and hears questions coming back.
import Foundation

actor JSONRPCChannel {
    enum Incoming: Sendable {
        case notice(method: String, JSONValue)
        case request(id: JSONValue, method: String, JSONValue)
        /// The answer to something posted, in its place among the notices.
        case answer(id: Int, Result<JSONValue, Failure>)
    }

    struct Failure: Error, Equatable {
        let code: Int
        let message: String
    }

    nonisolated let incoming: AsyncStream<Incoming>
    private let hear: AsyncStream<Incoming>.Continuation
    private let process: ChildProcess
    /// Codex leaves the version out. The Agent Client Protocol needs it.
    private let sendsVersion: Bool
    private var waiting: [Int: CheckedContinuation<JSONValue, any Error>] = [:]
    private var lastID = 0
    private var isOver = false

    init(_ process: ChildProcess, sendsVersion: Bool) {
        self.process = process
        self.sendsVersion = sendsVersion
        (incoming, hear) = AsyncStream.makeStream()
        Task { await listen() }
    }

    /// Asks and waits for the answer.
    func ask(_ method: String, _ parameters: JSONValue) async throws -> JSONValue {
        lastID += 1
        let id = lastID
        return try await withCheckedThrowingContinuation { answer in
            guard !isOver else { return answer.resume(throwing: Failure(code: 0, message: "The program ended.")) }
            waiting[id] = answer
            Task {
                do { try await write(["id": .int(id), "method": .string(method), "params": parameters]) } catch {
                    waiting.removeValue(forKey: id)?.resume(throwing: error)
                }
            }
        }
    }

    /// Asks without waiting. The answer arrives in `incoming`, after everything said before it.
    func post(_ method: String, _ parameters: JSONValue) async throws -> Int {
        lastID += 1
        let id = lastID
        try await write(["id": .int(id), "method": .string(method), "params": parameters])
        return id
    }

    func tell(_ method: String, _ parameters: JSONValue? = nil) async throws {
        var message: [String: JSONValue] = ["method": .string(method)]
        if let parameters { message["params"] = parameters }
        try await write(message)
    }

    func reply(to id: JSONValue, _ result: JSONValue) async throws { try await write(["id": id, "result": result]) }

    func refuse(_ id: JSONValue) async throws {
        try await write(["id": id, "error": ["code": -32601, "message": "Understory cannot do this."]])
    }

    func end() async { await process.end() }

    func result() async -> (code: Int32, errors: String) { await process.result() }

    private func write(_ message: [String: JSONValue]) async throws {
        let whole = sendsVersion ? message.merging(["jsonrpc": "2.0"]) { $1 } : message
        try await process.write(JSONValue.object(whole).line)
    }

    private func listen() async {
        while let line = await process.nextLine() {
            guard let message = JSONValue(line: line) else { continue }
            if let method = message["method"].string {
                let isRequest = message["id"] != .null
                hear.yield(
                    isRequest
                        ? .request(id: message["id"], method: method, message["params"])
                        : .notice(method: method, message["params"]))
            } else if let id = message["id"].int {
                take(id, message)
            }
        }
        isOver = true
        for answer in waiting.values { answer.resume(throwing: Failure(code: 0, message: "The program ended.")) }
        waiting = [:]
        hear.finish()
    }

    private func take(_ id: Int, _ message: JSONValue) {
        let error = message["error"]
        let failure = Failure(code: error["code"].int ?? 0, message: error["message"].string ?? error.line)
        let result: Result<JSONValue, Failure> = error == .null ? .success(message["result"]) : .failure(failure)
        if let answer = waiting.removeValue(forKey: id) {
            answer.resume(with: result.mapError { $0 })
        } else {
            hear.yield(.answer(id: id, result))
        }
    }
}
