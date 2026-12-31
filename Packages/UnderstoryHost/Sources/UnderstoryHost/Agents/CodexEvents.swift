// Turns what Codex reports into events every agent shares.
import UnderstoryKit

struct CodexEvents {
    static let agentName = "Codex"
    static let signIn = "codex login"
    private var lastReply: String?
    private var streamed: Set<String> = []
    private var resets: Int?
    /// The files each edit touches, for when Codex asks about it.
    private(set) var edits: [String: String] = [:]

    mutating func read(_ method: String, _ notice: JSONValue) -> [AgentEvent] {
        let item = notice["item"]
        switch method {
        case "item/agentMessage/delta":
            guard let id = notice["itemId"].string, let text = notice["delta"].string else { return [] }
            streamed.insert(id)
            return reply(text, id)
        case "item/started", "item/completed":
            // A question asked without waiting arrives whole, with nothing streamed before it.
            if item["type"].string == "agentMessage" {
                guard method == "item/completed", let id = item["id"].string, !streamed.contains(id),
                    let text = item["text"].string, !text.isEmpty
                else { return [] }
                return reply(text, id)
            }
            guard let step = step(item) else { return [] }
            lastReply = nil
            return [.activity(step)]
        case "account/rateLimits/updated":
            let windows = [notice["rateLimits"]["primary"], notice["rateLimits"]["secondary"]]
            resets = windows.first { ($0["usedPercent"].int ?? 0) >= 100 }?["resetsAt"].int
        case "turn/completed":
            lastReply = nil
            return [.ended(ending(notice["turn"]))]
        default: break
        }
        return []
    }

    private mutating func reply(_ text: String, _ id: String) -> [AgentEvent] {
        let isNew = lastReply != nil && lastReply != id
        lastReply = id
        return [.reply(isNew ? "\n\n" + text : text)]
    }

    private mutating func step(_ item: JSONValue) -> Activity? {
        guard let id = item["id"].string else { return nil }
        let isFailure = ["failed", "declined"].contains(item["status"].string)
        switch item["type"].string {
        case "commandExecution":
            return Activity(
                id: id, title: "Ran \(CodexWire.plain(item["command"].string ?? ""))",
                detail: String((item["aggregatedOutput"].string ?? "").prefix(4000)), isFailure: isFailure)
        case "fileChange":
            let files = item["changes"].list.compactMap(\.["path"].string).joined(separator: ", ")
            edits[id] = files
            return Activity(id: id, title: "Edited \(files)", isFailure: isFailure)
        case "mcpToolCall", "dynamicToolCall":
            return Activity(id: id, title: "Used \(item["tool"].string ?? "a tool")", isFailure: isFailure)
        case "webSearch": return Activity(id: id, title: "Searched the web for \(item["query"].string ?? "")")
        default: return nil
        }
    }

    private func ending(_ turn: JSONValue) -> TurnEnding {
        switch turn["status"].string {
        case "completed": return .finished
        case "interrupted": return .stopped
        default:
            let error = turn["error"]
            switch error["codexErrorInfo"].string {
            case "usageLimitExceeded":
                return .failed(
                    "\(AgentProblem.limitReached(agent: Self.agentName, resets: resets.map(ResetTime.words)))")
            case "unauthorized":
                return .failed("\(AgentProblem.signedOut(agent: Self.agentName, command: Self.signIn))")
            default:
                return .failed(error["message"].string ?? "Codex could not finish this turn. Send the message again.")
            }
        }
    }
}
