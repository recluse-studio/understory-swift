// Writes the messages Claude Code reads.
import Foundation
import UnderstoryKit

enum ClaudeWire {
    static func arguments(_ start: AgentStart) -> [String] {
        var arguments = [
            "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
            "--include-partial-messages", "--permission-prompt-tool", "stdio", "--permission-mode",
            mode(start.choice.permission),
        ]
        // Lets a person switch to Full access later. Claude Code refuses it for root.
        if getuid() != 0 { arguments.append("--allow-dangerously-skip-permissions") }
        if let model = start.choice.model { arguments += ["--model", model] }
        if let effort = start.choice.effort { arguments += ["--effort", effort] }
        if let session = start.session { arguments += ["--resume", session] }
        return arguments
    }

    static func mode(_ permission: PermissionChoice) -> String {
        switch permission {
        case .ask: "manual"
        case .auto: "auto"
        case .full: "bypassPermissions"
        }
    }

    /// Claude Code still reports "manual" by its older name.
    static func permission(_ mode: String) -> PermissionChoice? {
        ["manual": .ask, "default": .ask, "auto": .auto, "bypassPermissions": .full][mode]
    }

    static func request(_ id: String, _ subtype: String, _ fields: [String: JSONValue] = [:]) -> JSONValue {
        [
            "type": "control_request", "request_id": .string(id),
            "request": .object(fields.merging(["subtype": .string(subtype)]) { $1 }),
        ]
    }

    static func message(_ prompt: AgentPrompt) throws -> JSONValue {
        let images = try prompt.images.map { file -> JSONValue in
            let kind = ["jpg": "jpeg"][file.pathExtension.lowercased()] ?? file.pathExtension.lowercased()
            let source: JSONValue = [
                "type": "base64", "media_type": .string("image/\(kind)"),
                "data": .string(try Data(contentsOf: file).base64EncodedString()),
            ]
            return ["type": "image", "source": source]
        }
        let content = images + [["type": "text", "text": .string(prompt.text)]]
        return ["type": "user", "message": ["role": "user", "content": .array(content)], "parent_tool_use_id": nil]
    }

    static func allow(_ id: String, input: JSONValue) -> JSONValue {
        response(id, ["behavior": "allow", "updatedInput": input])
    }

    static func deny(_ id: String, because reason: String?) -> JSONValue {
        response(id, ["behavior": "deny", "message": .string(reason ?? "The person said no to this.")])
    }

    private static func response(_ id: String, _ answer: JSONValue) -> JSONValue {
        [
            "type": "control_response",
            "response": ["subtype": "success", "request_id": .string(id), "response": answer],
        ]
    }
}
