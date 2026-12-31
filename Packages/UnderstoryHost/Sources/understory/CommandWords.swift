// Splits what a person typed into plain words and options.

struct CommandWords {
    private(set) var words: [String] = []
    private var options: [String: String] = [:]
    private var switches: Set<String> = []
    private static let plainSwitches: Set<String> = ["json", "wait", "now", "here", "help", "check"]

    init(_ arguments: [String]) throws {
        var rest = arguments[...]
        while let word = rest.popFirst() {
            guard word.hasPrefix("--"), word != "--" else {
                words.append(word)
                continue
            }
            let name = String(word.dropFirst(2))
            if Self.plainSwitches.contains(name) {
                switches.insert(name)
            } else {
                guard let value = rest.popFirst() else { throw CommandProblem("--\(name) needs a value.") }
                options[name] = value
            }
        }
    }

    func has(_ name: String) -> Bool { switches.contains(name) }
    func option(_ name: String) -> String? { options[name] }

    func number(_ name: String) throws -> Int? {
        try options[name].map { text in
            guard let number = Int(text) else { throw CommandProblem("--\(name) needs a number, not \(text).") }
            return number
        }
    }

    /// Stops a mistyped option from being ignored.
    func check(allows names: Set<String>) throws {
        guard let wrong = Set(options.keys).union(switches).subtracting(names).sorted().first else { return }
        throw CommandProblem("There is no --\(wrong) option here. See: understory help")
    }

    mutating func next(_ what: String) throws -> String {
        guard !words.isEmpty else { throw CommandProblem("Add \(what). See: understory help") }
        return words.removeFirst()
    }

    mutating func rest(_ what: String) throws -> String {
        guard !words.isEmpty else { throw CommandProblem("Add \(what). See: understory help") }
        defer { words = [] }
        return words.joined(separator: " ")
    }
}

struct CommandProblem: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
