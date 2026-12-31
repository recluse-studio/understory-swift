// Offers files after an at sign, and the agent's own commands after a slash.
import PoiseKit
import SwiftUI
import UnderstoryKit

/// What a person has begun to type at the end of a message.
struct Mention: Equatable {
    enum Kind: Equatable { case file, command }
    let kind: Kind
    let letters: String

    /// Nil unless the last word begins with an at sign, or the message is one word that begins with a slash.
    init?(_ text: String) {
        guard let word = text.split(whereSeparator: \.isWhitespace).last, text.last?.isWhitespace == false else {
            return nil
        }
        if word.first == "@" {
            kind = .file
        } else if word.first == "/", word.count == text.count {
            kind = .command
        } else {
            return nil
        }
        letters = String(word.dropFirst())
    }

    func complete(_ text: String, with name: String) -> String { text.dropLast(letters.count) + name + " " }
}

struct MentionList: View {
    let mention: Mention
    let thread: ThreadID
    let computer: ComputerModel
    let choose: (String) -> Void
    @State private var names: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(names.prefix(6), id: \.self) { name in
                Button(name) { choose(name) }
                    .buttonStyle(.plain)
                    .font(PoiseTypography.control)
                    .foregroundStyle(Color.poiseInk)
                    .lineLimit(1)
                    .truncationMode(.head)
                    .frame(maxWidth: .infinity, minHeight: ThisDevice.target, alignment: .leading)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, PoiseSpacing.gutter)
        .task(id: mention) { await find() }
    }

    private func find() async {
        switch mention.kind {
        case .file:
            if case .names(let found)? = await computer.ask(.findFiles(thread, letters: mention.letters)) {
                names = found
            }
        case .command:
            guard case .names(let commands)? = await computer.ask(.readCommands(thread)) else { return }
            names = commands.filter { mention.letters.isEmpty || $0.localizedCaseInsensitiveContains(mention.letters) }
        }
    }
}
