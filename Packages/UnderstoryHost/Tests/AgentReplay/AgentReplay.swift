// Stands in for an agent in tests: plays back a recorded session and checks what it is told.
import Foundation

/// A recording has one JSON message a line: `<` came from the agent, `>` was sent to it.
@main
struct AgentReplay {
    /// Recorded request IDs, and the IDs really used this time.
    private var ids: [String: Any] = [:]
    private let heard: FileHandle

    static func main() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let recording = environment["REPLAY_RECORDING"], let heard = environment["REPLAY_HEARD"] else { exit(2) }
        FileManager.default.createFile(atPath: heard, contents: nil)
        guard let file = FileHandle(forWritingAtPath: heard) else { exit(2) }
        var replay = AgentReplay(heard: file)
        if environment["REPLAY_HANGS"] != nil { try replay.startHelper() }
        try replay.play(
            String(contentsOfFile: recording, encoding: .utf8), hangsAtFirstRequest: environment["REPLAY_HANGS"] != nil)
    }

    private init(heard: FileHandle) { self.heard = heard }

    /// Starts something that would live on if only this program were stopped.
    private func startHelper() throws {
        let helper = Process()
        helper.executableURL = URL(filePath: "/bin/sleep")
        helper.arguments = ["600"]
        try helper.run()
        note(["helper": Int(helper.processIdentifier), "agent": Int(getpid())])
    }

    private mutating func play(_ recording: String, hangsAtFirstRequest: Bool) throws {
        for line in recording.split(separator: "\n") {
            let text = String(line.dropFirst(2))
            guard var message = Self.fields(text) else { continue }
            if line.first == "<" {
                if let id = Self.answeredID(message), let real = ids["\(id)"] { Self.setAnsweredID(&message, real) }
                print(String(decoding: try JSONSerialization.data(withJSONObject: message), as: UTF8.self))
                fflush(stdout)
                if hangsAtFirstRequest, Self.isRequest(message) { while true { sleep(1) } }
            } else {
                guard let said = readLine(), let real = Self.fields(said) else { exit(0) }
                note(real)
                guard Self.kind(real) == Self.kind(message) else {
                    note(["mismatch": "expected \(Self.kind(message)), heard \(Self.kind(real))"])
                    exit(3)
                }
                if let old = message["request_id"] ?? message["id"], let new = real["request_id"] ?? real["id"] {
                    ids["\(old)"] = new
                }
            }
        }
        while readLine() != nil {}
    }

    private func note(_ message: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: message, options: .sortedKeys) else { return }
        heard.write(data + Data("\n".utf8))
    }

    private static func fields(_ text: String) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
    }

    private static func kind(_ message: [String: Any]) -> String {
        let request = message["request"] as? [String: Any]
        return [message["type"], request?["subtype"], message["method"], message["result"].map { _ in "result" }]
            .compactMap { $0 as? String }.joined(separator: " ")
    }

    private static func isRequest(_ message: [String: Any]) -> Bool {
        message["type"] as? String == "control_request" || (message["method"] != nil && message["id"] != nil)
    }

    private static func answeredID(_ message: [String: Any]) -> Any? {
        if let response = message["response"] as? [String: Any] { return response["request_id"] }
        return message["method"] == nil ? message["id"] : nil
    }

    private static func setAnsweredID(_ message: inout [String: Any], _ id: Any) {
        if var response = message["response"] as? [String: Any] {
            response["request_id"] = id
            message["response"] = response
        } else {
            message["id"] = id
        }
    }
}
