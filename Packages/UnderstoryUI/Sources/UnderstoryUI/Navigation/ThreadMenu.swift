// Holds the six things that can be done to a whole thread.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadMenu: View {
    let thread: ThreadState
    let computer: ComputerModel
    let ref: ThreadRef
    let onDelete: () -> Void
    @State private var isRenaming = false
    @State private var isDeleting = false
    @State private var title = ""
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var supportsWindows

    enum Action: String, CaseIterable {
        case rename = "Rename", pin = "Pin", settle = "Settle", openWindow = "Open in New Window"
        case openTerminal = "Open in Terminal", delete = "Delete"
    }

    /// Only what works here: a thread on another computer has no folder to open.
    private var actions: [Action] {
        Action.allCases.filter {
            switch $0 {
            case .openWindow: supportsWindows
            case .openTerminal: !ThisDevice.isTouch && computer.isThisComputer
            default: true
            }
        }
    }

    var body: some View {
        PoiseMenu(
            "Thread",
            items: actions.map { action in
                PoiseMenuItem(title: words(action), isDestructive: action == .delete) { perform(action) }
            }
        )
        .fixedSize()
        .background { settleShortcut }
        .sheet(isPresented: $isRenaming) { renameSheet }
        .sheet(isPresented: $isDeleting) { deleteSheet.presentationBackground(.clear) }
    }

    private func words(_ action: Action) -> String {
        switch action {
        case .pin where thread.isPinned: "Unpin"
        case .settle where thread.isSettled: "Reopen"
        default: action.rawValue
        }
    }

    private var settleShortcut: some View {
        Button(words(.settle)) { perform(.settle) }
            .keyboardShortcut("k", modifiers: [.command, .shift])
            .opacity(0)
            .accessibilityHidden(true)
    }

    private func perform(_ action: Action) {
        switch action {
        case .rename:
            title = thread.title
            isRenaming = true
        case .pin: computer.tell(.pin(ref.thread, !thread.isPinned))
        case .settle: computer.tell(.settle(ref.thread, !thread.isSettled))
        case .openWindow: openWindow(value: ref)
        case .openTerminal: TerminalOpener.open(thread.folder)
        case .delete: isDeleting = true
        }
    }

    private var renameSheet: some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
            PoiseField("Thread name", text: $title)
            HStack {
                Spacer()
                Button("Keep Name") { isRenaming = false }.buttonStyle(.understory()).keyboardShortcut(.cancelAction)
                Button("Rename Thread") {
                    computer.tell(.rename(ref.thread, title))
                    isRenaming = false
                }
                .buttonStyle(.understory(.primary)).keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(PoiseSpacing.wideGutter)
        .frame(minWidth: 320, idealWidth: 420)
        .background(Color.poiseOverlay)
    }

    static func deletion(of title: String, usesWorktree: Bool) -> PoiseConfirmationContent {
        PoiseConfirmationContent(
            title: "Delete “\(title)”?",
            consequence: usesWorktree
                ? "Its messages are removed from this computer, along with its own copy of the files."
                : "Its messages are removed from this computer. Your project's files stay as they are.",
            recovery: usesWorktree
                ? "This cannot be undone. A copy with unsaved work is kept, and you are told where."
                : "This cannot be undone.",
            confirmTitle: "Delete Thread", cancelTitle: "Keep Thread")
    }

    private var deleteSheet: some View {
        PoiseConfirmation(Self.deletion(of: thread.title, usesWorktree: thread.folder != thread.project)) {
            isDeleting = false
        } onConfirm: {
            isDeleting = false
            computer.tell(.delete(ref.thread))
            onDelete()
        }
    }
}

enum TerminalOpener {
    static func open(_ folder: String) {
        #if os(macOS)
            guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
                return
            }
            NSWorkspace.shared.open(
                [URL(filePath: folder, directoryHint: .isDirectory)], withApplicationAt: terminal,
                configuration: NSWorkspace.OpenConfiguration())
        #endif
    }
}
