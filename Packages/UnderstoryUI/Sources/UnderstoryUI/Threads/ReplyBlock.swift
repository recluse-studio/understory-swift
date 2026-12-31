// Splits a reply written in Markdown into the headings, lists, tables and code it is made of.
import Foundation

enum ReplyBlock: Equatable {
    case heading(Int, AttributedString)
    case paragraph(AttributedString)
    /// The marker is empty for the second paragraph of the same item.
    case item(depth: Int, marker: String, AttributedString)
    case quote(AttributedString)
    case code(String, language: String?)
    /// The first row holds the column names.
    case table([[AttributedString]], alignments: [PresentationIntent.TableColumn.Alignment])
    case rule

    static func blocks(in reply: String) -> [ReplyBlock] {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible)
        guard let text = try? AttributedString(markdown: reply, options: options) else {
            return [.paragraph(AttributedString(reply))]
        }
        var blocks: [ReplyBlock] = []
        var lastItem: Int?
        var table: Int?
        for (intent, range) in text.runs[\.presentationIntent] {
            let words = AttributedString(text[range])
            let parts = intent?.components ?? []
            if let found = parts.first(where: { if case .table = $0.kind { true } else { false } }) {
                if table != found.identity { blocks.append(.table([], alignments: Self.alignments(found.kind))) }
                table = found.identity
                blocks.append(cell: words, in: parts)
                continue
            }
            table = nil
            let item = parts.first { if case .listItem = $0.kind { true } else { false } }
            if let item {
                let isNew = item.identity != lastItem
                lastItem = item.identity
                if case .codeBlock(let language)? = parts.first?.kind {
                    blocks.append(.code(String(words.characters).trimmingSuffix("\n"), language: language))
                } else {
                    blocks.append(.item(depth: Self.depth(parts), marker: isNew ? Self.marker(parts) : "", words))
                }
                continue
            }
            lastItem = nil
            blocks.append(plain(words, parts))
        }
        return blocks
    }

    private static func plain(_ words: AttributedString, _ parts: [PresentationIntent.IntentType]) -> ReplyBlock {
        for part in parts {
            switch part.kind {
            case .header(let level): return .heading(level, words)
            case .codeBlock(let language):
                return .code(String(words.characters).trimmingSuffix("\n"), language: language)
            case .blockQuote: return .quote(words)
            case .thematicBreak: return .rule
            default: continue
            }
        }
        return .paragraph(words)
    }

    private static func alignments(_ kind: PresentationIntent.Kind) -> [PresentationIntent.TableColumn.Alignment] {
        if case .table(let columns) = kind { columns.map(\.alignment) } else { [] }
    }

    private static func depth(_ parts: [PresentationIntent.IntentType]) -> Int {
        parts.count { if case .listItem = $0.kind { true } else { false } } - 1
    }

    private static func marker(_ parts: [PresentationIntent.IntentType]) -> String {
        for (index, part) in parts.enumerated() {
            guard case .listItem(let number) = part.kind else { continue }
            let list = parts.dropFirst(index + 1).first
            return list?.kind == .orderedList ? "\(number)." : "•"
        }
        return "•"
    }
}

extension [ReplyBlock] {
    /// Adds a cell to the table being read, starting a row when its first cell arrives.
    fileprivate mutating func append(cell: AttributedString, in parts: [PresentationIntent.IntentType]) {
        guard case .table(var rows, let alignments)? = last else { return }
        var row = 0
        for part in parts { if case .tableRow(let index) = part.kind { row = index } }
        while rows.count <= row { rows.append([]) }
        rows[row].append(cell)
        self[count - 1] = .table(rows, alignments: alignments)
    }
}

extension String {
    fileprivate func trimmingSuffix(_ ending: String) -> String {
        hasSuffix(ending) ? String(dropLast(ending.count)) : self
    }
}
