// Writes the messages Codex reads.
import UnderstoryKit

enum CodexWire {
    static let hello: JSONValue = [
        "clientInfo": ["name": "understory", "title": "Understory", "version": "1.0"],
        "capabilities": ["experimentalApi": true],
    ]

    static func thread(_ start: AgentStart) -> JSONValue {
        var fields = rules(start.choice.permission)
        fields["cwd"] = .string(start.folder)
        fields["sandbox"] = .string(
            ["readOnly": "read-only", "workspaceWrite": "workspace-write"][sandbox(start.choice.permission)]
                ?? "danger-full-access")
        if let model = start.choice.model { fields["model"] = .string(model) }
        if let session = start.session {
            fields["threadId"] = .string(session)
            fields["excludeTurns"] = true
        }
        return .object(fields)
    }

    static func turn(_ prompt: AgentPrompt, thread: String, choice: AgentChoice) -> JSONValue {
        var fields = rules(choice.permission)
        fields["threadId"] = .string(thread)
        fields["input"] = input(prompt)
        fields["sandboxPolicy"] = ["type": .string(sandbox(choice.permission))]
        if let model = choice.model { fields["model"] = .string(model) }
        if let effort = choice.effort { fields["effort"] = .string(effort) }
        return .object(fields)
    }

    static func input(_ prompt: AgentPrompt) -> JSONValue {
        .array(
            prompt.images.map { ["type": "localImage", "path": .string($0.path(percentEncoded: false))] }
                + [["type": "text", "text": .string(prompt.text)]])
    }

    /// Ask: nothing is written or run without a yes. Auto: Codex's own reviewer decides. Full: no limits.
    private static func rules(_ permission: PermissionChoice) -> [String: JSONValue] {
        switch permission {
        case .ask: ["approvalPolicy": "untrusted", "approvalsReviewer": "user"]
        case .auto: ["approvalPolicy": "on-request", "approvalsReviewer": "auto_review"]
        case .full: ["approvalPolicy": "never", "approvalsReviewer": "user"]
        }
    }

    private static func sandbox(_ permission: PermissionChoice) -> String {
        switch permission {
        case .ask: "readOnly"
        case .auto: "workspaceWrite"
        case .full: "dangerFullAccess"
        }
    }

    /// Codex wraps commands in a shell. People should see the command itself.
    static func plain(_ command: String) -> String {
        guard let start = command.range(of: "sh -lc '"), command.hasSuffix("'"),
            !command[..<start.lowerBound].contains(" ")
        else { return command }
        return String(command[start.upperBound...].dropLast()).replacing("'\\''", with: "'")
    }
}
