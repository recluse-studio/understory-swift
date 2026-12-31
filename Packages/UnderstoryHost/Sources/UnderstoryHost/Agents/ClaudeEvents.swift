// Turns what Claude Code writes into events every agent shares.
import Foundation
import UnderstoryKit

struct ClaudeEvents {
    static let agentName = "Claude Code"
    static let signIn = "claude auth login"
    private var lastWasReply = false
    private var problem: AgentProblem?
    /// Titles of the steps under way, kept for when each one ends.
    private var titles: [String: String] = [:]

    /// Questions and approvals are handled by the session, which has to remember them.
    mutating func read(_ message: JSONValue) -> [AgentEvent] {
        let events = events(from: message)
        if let last = events.last { lastWasReply = if case .reply = last { true } else { false } }
        return events
    }

    private mutating func events(from message: JSONValue) -> [AgentEvent] {
        // A subagent's own words stay out of the thread. Its step and its requests are shown.
        guard message["parent_tool_use_id"].string == nil else { return [] }
        switch message["type"].string {
        case "system": return begun(message)
        case "stream_event": return words(message["event"])
        case "assistant": return steps(message)
        case "user": return message["message"]["content"].list.compactMap { outcome($0) }
        case "rate_limit_event": noteLimit(message["rate_limit_info"])
        case "result": return [.ended(ending(message))]
        default: break
        }
        return []
    }

    private func begun(_ message: JSONValue) -> [AgentEvent] {
        guard message["subtype"].string == "init" else { return [] }
        let commands = message["slash_commands"].list.compactMap(\.string)
        return [
            commands.isEmpty ? nil : .commands(commands), message["session_id"].string.map { .session($0) },
            message["permissionMode"].string.flatMap(ClaudeWire.permission).map { .permission($0) },
        ].compactMap(\.self)
    }

    private func words(_ event: JSONValue) -> [AgentEvent] {
        if event["type"].string == "content_block_start", event["content_block"]["type"].string == "text", lastWasReply
        {
            return [.reply("\n\n")]
        }
        guard event["delta"]["type"].string == "text_delta", let text = event["delta"]["text"].string else { return [] }
        return [.reply(text)]
    }

    private mutating func steps(_ message: JSONValue) -> [AgentEvent] {
        if let error = message["error"].string { note(error) }
        return message["message"]["content"].list.compactMap { block in
            guard block["type"].string == "tool_use", let id = block["id"].string, let tool = block["name"].string,
                tool != "AskUserQuestion"
            else { return nil }
            let title = Self.title(tool, block["input"])
            titles[id] = title
            return .activity(Activity(id: id, title: title))
        }
    }

    private mutating func outcome(_ block: JSONValue) -> AgentEvent? {
        guard block["type"].string == "tool_result", let id = block["tool_use_id"].string,
            let title = titles.removeValue(forKey: id)
        else { return nil }
        let text =
            block["content"].string ?? block["content"].list.compactMap { $0["text"].string }.joined(separator: "\n")
        return .activity(
            Activity(id: id, title: title, detail: String(text.prefix(4000)), isFailure: block["is_error"].isTrue))
    }

    private mutating func note(_ error: String) {
        switch error {
        case "authentication_failed", "oauth_org_not_allowed":
            problem = .signedOut(agent: Self.agentName, command: Self.signIn)
        case "rate_limit" where problem == nil: problem = .limitReached(agent: Self.agentName, resets: nil)
        default: break
        }
    }

    private mutating func noteLimit(_ limit: JSONValue) {
        guard limit["status"].string == "rejected", !limit["isUsingOverage"].isTrue else { return }
        problem = .limitReached(agent: Self.agentName, resets: limit["resetsAt"].int.map(ResetTime.words))
    }

    private mutating func ending(_ message: JSONValue) -> TurnEnding {
        defer { problem = nil }
        guard message["is_error"].isTrue else { return .finished }
        if let problem { return .failed(problem.description) }
        let errors = message["errors"].list.compactMap(\.string).joined(separator: "\n")
        let reason = message["result"].string ?? errors
        return .failed(
            reason.isEmpty ? "\(Self.agentName) could not finish this turn. Send the message again." : reason)
    }

    /// What a step did, in the fewest words: the command, the file or the search.
    static func title(_ tool: String, _ input: JSONValue) -> String {
        let subject = ["command", "file_path", "pattern", "query", "url", "description", "skill"]
            .lazy.compactMap { input[$0].string }.first
        let verb = [
            "Bash": "Ran", "Read": "Read", "Edit": "Edited", "Write": "Wrote", "Grep": "Searched for",
            "Glob": "Looked for", "WebFetch": "Opened", "WebSearch": "Searched the web for",
            "Task": "Asked a helper to",
        ]
        guard let subject else { return tool }
        return "\(verb[tool] ?? tool) \(subject)"
    }
}
