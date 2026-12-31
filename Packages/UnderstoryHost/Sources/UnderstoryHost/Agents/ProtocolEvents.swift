// Turns Agent Client Protocol updates into events every agent shares.
import UnderstoryKit

struct ProtocolEvents {
    let questionTool: String
    private var lastReply: String?
    private var hidden: Set<String> = []
    private var steps: [String: Activity] = [:]

    init(questionTool: String) { self.questionTool = questionTool }

    mutating func read(_ update: JSONValue) -> [AgentEvent] {
        switch update["sessionUpdate"].string {
        case "agent_message_chunk":
            guard let text = update["content"]["text"].string, !text.isEmpty else { return [] }
            let id = update["messageId"].string ?? lastReply ?? ""
            let isNew = lastReply != nil && lastReply != id && !text.hasPrefix("\n")
            lastReply = id
            return [.reply(isNew ? "\n\n" + text : text)]
        case "tool_call", "tool_call_update": return step(update)
        case "available_commands_update":
            return [.commands(update["availableCommands"].list.compactMap(\.["name"].string))]
        default: return []
        }
    }

    private mutating func step(_ update: JSONValue) -> [AgentEvent] {
        guard let id = update["toolCallId"].string else { return [] }
        if update["name"].string == questionTool { hidden.insert(id) }
        let status = update["status"].string
        guard !hidden.contains(id), status != "pending" else { return [] }
        let title = update["title"].string.map { Self.title($0, update["kind"].string) }
        let text = update["content"].list.compactMap { $0["content"]["text"].string }.joined(separator: "\n")
        let step = Activity(
            id: id, title: title ?? steps[id]?.title ?? "Used a tool", detail: String(text.prefix(4000)),
            isFailure: status == "failed")
        guard steps[id] != step else { return [] }
        steps[id] = step
        lastReply = nil
        return [.activity(step)]
    }

    private static func title(_ title: String, _ kind: String?) -> String {
        let verb = [
            "execute": "Ran", "edit": "Edited", "delete": "Deleted", "read": "Read", "search": "Searched for",
            "fetch": "Opened",
        ][kind ?? ""]
        guard let verb, !title.hasPrefix(verb) else { return title }
        return "\(verb) \(title)"
    }
}
