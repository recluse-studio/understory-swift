// Shows one changed file: how much changed, then its lines, with signs as well as tone.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ChangedFileView: View {
    let file: ChangeList.File
    let range: ChangeRange
    let ignoresSpace: Bool
    let ref: ThreadRef
    let computer: ComputerModel
    let drafts: DraftStore
    let folder: String
    /// Nil until a person opens or folds it. Large files start folded.
    @State private var wasOpened: Bool?
    @State private var lines: [ChangedLines.Line] = []
    @Environment(\.filePreview) private var preview

    private var isOpen: Bool { file.isText && (wasOpened ?? !file.isLarge) }
    private var amount: String {
        guard let added = file.added, let removed = file.removed else { return "Not text" }
        return "+\(added) −\(removed)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                wasOpened = !isOpen
            } label: {
                header.frame(minHeight: ThisDevice.target).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!file.isText)
            .accessibilityLabel("\(file.path), \(file.kind.rawValue), \(spokenAmount)")
            .accessibilityValue(isOpen ? "Open" : "Folded")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { actions }
                VStack(alignment: .leading, spacing: 0) { actions }
            }
            if isOpen { code }
        }
        .padding(PoiseSpacing.gutter)
        .background(Color.poiseShade, in: RoundedRectangle(cornerRadius: PoiseRadius.panel))
        .task(id: "\(isOpen) \(range) \(ignoresSpace) \(amount)") {
            guard isOpen else { return }
            let request = HostRequest.readLines(ref.thread, range, path: file.path, ignoringSpace: ignoresSpace)
            if case .lines(let changed)? = await computer.ask(request) { lines = changed.lines }
        }
    }

    private var spokenAmount: String {
        file.isText ? "\(file.added ?? 0) lines added, \(file.removed ?? 0) removed" : "not text"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(file.path).font(PoiseTypography.control).foregroundStyle(Color.poiseBone)
                .multilineTextAlignment(.leading)
            Text("\(file.earlierPath.map { "renamed from \($0)" } ?? file.kind.rawValue) · \(amount)")
                .font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var actions: some View {
        Button("Quote") { quote("`\(file.path)`") }.buttonStyle(.understory(.quiet))
            .accessibilityLabel("Quote \(file.path) in your message")
        if file.kind != .deleted {
            Button("View") { Task { await preview?.open(file.path, in: ref.thread, on: computer) } }
                .buttonStyle(.understory(.quiet)).accessibilityLabel("View \(file.path)")
            if computer.isThisComputer, !ThisDevice.isTouch {
                Button("Open in Editor") { FileOpener.open(file.path, in: folder) }.buttonStyle(.understory(.quiet))
                    .accessibilityLabel("Open \(file.path) in its editor")
            }
        }
    }

    private var code: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in row(line) }
        }
    }

    private func row(_ line: ChangedLines.Line) -> some View {
        let isChange = line.kind == .added || line.kind == .removed
        let sign = [.added: "+", .removed: "−", .gap: "⋯"][line.kind] ?? " "
        let number = (line.after ?? line.before).map(String.init) ?? ""
        return HStack(alignment: .firstTextBaseline, spacing: PoiseSpacing.step * 2) {
            Text(number).foregroundStyle(Color.poiseMid).frame(minWidth: 34, alignment: .trailing)
            Text(sign)
            // Long lines wrap, so a change can be read without moving sideways.
            Text(line.text.isEmpty ? " " : line.text).fixedSize(horizontal: false, vertical: true)
        }
        .font(PoiseTypography.control)
        .foregroundStyle(isChange ? Color.poiseBone : Color.poiseMid)
        .padding(.vertical, 1)
        .padding(.trailing, PoiseSpacing.gutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(line.kind == .added ? Color.poiseRise : .clear)
        .contextMenu { if line.kind != .gap { Button("Quote Line") { quote(line) } } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(line))
        .accessibilityAction(named: "Quote line") { quote(line) }
    }

    private func spoken(_ line: ChangedLines.Line) -> String {
        switch line.kind {
        case .added: "Added: \(line.text)"
        case .removed: "Removed: \(line.text)"
        case .same: line.text
        case .gap: "Lines not shown"
        }
    }

    private func quote(_ line: ChangedLines.Line) {
        quote("> \(file.path):\(line.after ?? line.before ?? 1)\n> \(line.text)")
    }

    /// Adds to the message being written, and never replaces it.
    private func quote(_ words: String) {
        let key = DraftKey.thread(ref)
        let draft = drafts[key]
        drafts[key] = draft.isEmpty ? words + "\n" : draft + "\n" + words + "\n"
    }
}

enum FileOpener {
    static func open(_ path: String, in folder: String) {
        #if os(macOS)
            NSWorkspace.shared.open(URL(filePath: folder).appending(path: path))
        #endif
    }
}
