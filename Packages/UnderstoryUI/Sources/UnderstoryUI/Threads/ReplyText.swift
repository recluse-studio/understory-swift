// Shows what an agent wrote, with headings, lists, tables, code and links. All of it can be selected.
import PoiseKit
import SwiftUI

struct ReplyText: View {
    let blocks: [ReplyBlock]
    @Environment(\.foundWords) private var foundWords

    init(_ reply: String) { blocks = ReplyBlock.blocks(in: reply) }

    var body: some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in view(of: block) }
        }
        .font(PoiseTypography.reading)
        .foregroundStyle(Color.poiseInk)
        .tint(Color.poiseBone)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func view(of block: ReplyBlock) -> some View {
        switch block {
        case .heading(let level, let words):
            text(words)
                .font(level <= 2 ? PoiseTypography.title : PoiseTypography.sectionTitle)
                .foregroundStyle(Color.poiseBone)
                .padding(.top, PoiseSpacing.step * 2)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let words): text(words)
        case .item(let depth, let marker, let words):
            HStack(alignment: .firstTextBaseline, spacing: PoiseSpacing.step * 2) {
                Text(marker).foregroundStyle(Color.poiseMid).frame(minWidth: 22, alignment: .trailing)
                text(words)
            }
            .padding(.leading, CGFloat(depth) * PoiseSpacing.wideGutter)
        case .quote(let words):
            text(words)
                .foregroundStyle(Color.poiseMid)
                .padding(.leading, PoiseSpacing.gutter)
                .overlay(alignment: .leading) { Rectangle().fill(Color.poiseDim).frame(width: 2) }
        case .code(let code, let language): CodeBlock(code: code, language: language)
        case .table(let rows, let alignments): ReplyTable(rows: rows, alignments: alignments)
        case .rule: Rectangle().fill(Color.poiseRise).frame(height: 1).accessibilityHidden(true)
        }
    }

    private func text(_ words: AttributedString) -> some View {
        Text(words.linkingFiles().marking(foundWords)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
    }
}

extension EnvironmentValues {
    /// What a person is looking for in this thread.
    @Entry var foundWords = ""
}

extension AttributedString {
    /// Makes each path written as code open its file.
    func linkingFiles() -> AttributedString {
        var linked = self
        for run in runs where run.link == nil && run.inlinePresentationIntent?.contains(.code) == true {
            let text = String(characters[run.range])
            if FileLink.isPath(text) { linked[run.range].link = FileLink.url(for: text) }
        }
        return linked
    }

    /// Marks every place the words appear, in reverse so it can be told apart in grey.
    func marking(_ words: String) -> AttributedString {
        guard !words.isEmpty else { return self }
        var marked = self
        var place = marked.startIndex
        while let found = marked[place...].range(of: words, options: [.caseInsensitive, .diacriticInsensitive]) {
            marked[found].backgroundColor = Color.poiseBone
            marked[found].foregroundColor = Color.poiseGround
            place = found.upperBound
        }
        return marked
    }
}
