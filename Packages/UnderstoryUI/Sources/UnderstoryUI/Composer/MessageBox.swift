// Writes and sends a message, with pictures, file names, commands and the agent it goes to.
import PoiseKit
import SwiftUI
import UniformTypeIdentifiers
import UnderstoryKit

struct MessageBox: View {
    let draft: DraftKey
    let drafts: DraftStore
    let computer: ComputerModel
    var thread: ThreadState?
    /// Leaves out the agent while there is little room. It is back when the keyboard goes.
    var isShort = false
    @Binding var choice: AgentChoice
    /// Sends the message, now or after the current turn. False keeps what was typed.
    let send: (ThreadMessage, Bool) async -> Bool
    @State private var images: [AttachedImage] = []
    @State private var isSending = false
    @State private var isChoosingImage = false
    @FocusState private var isFocused: Bool

    private var text: Binding<String> {
        Binding {
            drafts[draft]
        } set: {
            drafts[draft] = $0
        }
    }
    private var isEmpty: Bool {
        drafts[draft].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && images.isEmpty
    }
    private var isWorking: Bool { thread?.isWorking ?? false }
    private var takesImages: Bool { computer.agents.first { $0.id == choice.agent }?.abilities.takesImages ?? true }

    var body: some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.step * 2) {
            if let thread, let mention = Mention(drafts[draft]) {
                MentionList(mention: mention, thread: thread.id, computer: computer) { name in
                    drafts[draft] = mention.complete(drafts[draft], with: name)
                    isFocused = true
                }
            }
            if !images.isEmpty { AttachmentStrip(images: $images) }
            field
            // One row where it fits, otherwise the agent's own row above the buttons.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PoiseSpacing.step) {
                    attachButton
                    if !isShort { AgentPicker(choice: $choice, agents: computer.agents) }
                    Spacer(minLength: 0)
                    sendButtons
                }
                VStack(alignment: .leading, spacing: 0) {
                    if !isShort { AgentPicker(choice: $choice, agents: computer.agents) }
                    HStack(spacing: PoiseSpacing.step) {
                        attachButton
                        Spacer(minLength: 0)
                        sendButtons
                    }
                }
            }
        }
        .padding(PoiseSpacing.gutter)
        .background(Color.poiseLift, in: RoundedRectangle(cornerRadius: PoiseRadius.composer))
        .dropDestination(for: URL.self) { files, _ in attach(files.compactMap(AttachedImage.init(file:))) }
        .fileImporter(isPresented: $isChoosingImage, allowedContentTypes: [.image], allowsMultipleSelection: true) {
            result in
            attach(((try? result.get()) ?? []).compactMap(AttachedImage.init(file:)))
        }
        .onAppear { isFocused = !ThisDevice.isTouch }
    }

    @ViewBuilder
    private var attachButton: some View {
        if takesImages {
            Button("Attach") { isChoosingImage = true }.buttonStyle(.understory(.quiet))
                .accessibilityLabel("Attach a picture")
        }
    }

    @ViewBuilder
    private var sendButtons: some View {
        if isWorking, let thread {
            Button("Stop") { computer.tell(.stop(thread.id)) }.buttonStyle(.understory())
                .keyboardShortcut(".").accessibilityLabel("Stop this turn")
        }
        Button(isWorking ? "Queue" : "Send") { submit() }
            .buttonStyle(.understory(thread?.requests.isEmpty == false ? .secondary : .primary))
            .disabled(isEmpty || isSending || !computer.isConnected)
            .accessibilityLabel(isWorking ? "Queue this message" : "Send this message")
    }

    private var field: some View {
        TextField(isWorking ? "Write what comes next" : "Write a message", text: text, axis: .vertical)
            .textFieldStyle(.plain)
            .font(PoiseTypography.reading)
            .foregroundStyle(Color.poiseBone)
            .lineLimit(1...10)
            .padding(.horizontal, PoiseSpacing.step)
            .frame(minHeight: ThisDevice.target)
            .focused($isFocused)
            .accessibilityLabel("Message")
            .onKeyPress(keys: [.return], phases: .down) { press in
                // Shift and Return starts a new line. Command and Return sends at once.
                guard !press.modifiers.contains(.shift), !press.modifiers.contains(.option) else { return .ignored }
                submit(isNow: press.modifiers.contains(.command))
                return .handled
            }
            .pastesImages { attach([$0]) }
    }

    @discardableResult
    private func attach(_ new: [AttachedImage]) -> Bool {
        guard takesImages, !new.isEmpty else { return false }
        images += new
        return true
    }

    private func submit(isNow: Bool = false) {
        guard !isEmpty, !isSending, computer.isConnected else { return }
        isSending = true
        let words = drafts[draft].trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            defer { isSending = false }
            var names: [String] = []
            for image in images {
                guard case .names(let saved)? = await computer.ask(.addImage(image.data, ending: image.ending)) else {
                    return
                }
                names += saved
            }
            guard await send(ThreadMessage(text: words, images: names), isNow) else { return }
            images = []
            drafts[draft] = ""
        }
    }
}

extension View {
    /// Takes a pasted picture. Pasted words still go to the field.
    func pastesImages(_ take: @escaping (AttachedImage) -> Void) -> some View {
        #if os(macOS)
            onKeyPress(keys: ["v"], phases: .down) { press in
                guard press.modifiers == .command, NSPasteboard.general.string(forType: .string) == nil,
                    let data = NSPasteboard.general.data(forType: .png) ?? NSPasteboard.general.data(forType: .tiff),
                    let image = AttachedImage(
                        data, ending: NSPasteboard.general.data(forType: .png) == nil ? "tiff" : "png")
                else { return .ignored }
                take(image)
                return .handled
            }
        #else
            self
        #endif
    }
}
