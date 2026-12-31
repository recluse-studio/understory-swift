// Writes and reads the parts of the Agent Client Protocol that are not events.
import Foundation
import UnderstoryKit

enum ProtocolWire {
    static let hello: JSONValue = [
        "protocolVersion": 1, "clientInfo": ["name": "understory", "version": "1.0"],
        "clientCapabilities": [
            "fs": ["readTextFile": false, "writeTextFile": false], "terminal": false, "elicitation": ["form": [:]],
        ],
    ]

    static func prompt(_ prompt: AgentPrompt) throws -> JSONValue {
        let images = try prompt.images.map { file -> JSONValue in
            let kind = ["jpg": "jpeg"][file.pathExtension.lowercased()] ?? file.pathExtension.lowercased()
            let data = try Data(contentsOf: file).base64EncodedString()
            return ["type": "image", "mimeType": .string("image/\(kind)"), "data": .string(data)]
        }
        return .array(images + [["type": "text", "text": .string(prompt.text)]])
    }

    /// The option an agent offers for yes or no, once and not for ever.
    static func option(_ request: JSONValue, allows: Bool) -> JSONValue {
        let kinds = allows ? ["allow_once", "allow_always"] : ["reject_once", "reject_always"]
        let options = request["options"].list
        let found = kinds.lazy.compactMap { kind in options.first { $0["kind"].string == kind } }.first
        guard let found else { return ["outcome": ["outcome": "cancelled"]] }
        return ["outcome": ["outcome": "selected", "optionId": found["optionId"]]]
    }

    /// A form's fields as questions. A second field for free text belongs to the question before it.
    static func questions(_ form: JSONValue) -> [QuestionRound.Question] {
        let fields = form["requestedSchema"]["properties"].fields
        return fields.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.compactMap { key in
            guard freeTextOwner(key, fields) == nil, let field = fields[key] else { return nil }
            let options = [field["oneOf"], field["items"]["anyOf"], field["items"]["oneOf"]].flatMap(\.list)
            let plain = (field["enum"].list + field["items"]["enum"].list).compactMap(\.string)
            let choices =
                options.compactMap { option in
                    option["const"].string.map { .init(id: $0, title: option["title"].string ?? $0) }
                } + plain.map { PendingRequest.Choice(id: $0, title: $0) }
            let text = field["description"].string ?? field["title"].string ?? form["message"].string ?? ""
            let hasFreeText = fields.keys.contains { freeTextOwner($0, fields) == key }
            return .init(key: key, text: text, choices: choices, acceptsText: hasFreeText)
        }
    }

    static func answers(_ round: QuestionRound, _ form: JSONValue) -> JSONValue {
        let fields = form["requestedSchema"]["properties"].fields
        var content: [String: JSONValue] = [:]
        for (key, answer) in round.answers {
            let isList = fields[key]?["type"].string == "array"
            switch answer {
            case .choice(let value): content[key] = isList ? [.string(value)] : .string(value)
            case .text(let text):
                let place = fields.keys.first { freeTextOwner($0, fields) == key } ?? key
                content[place] = .string(text)
            }
        }
        return ["action": "accept", "content": .object(content)]
    }

    private static func freeTextOwner(_ key: String, _ fields: [String: JSONValue]) -> String? {
        ["_custom", "_other"].filter(key.hasSuffix).map { String(key.dropLast($0.count)) }.first { fields[$0] != nil }
    }
}
