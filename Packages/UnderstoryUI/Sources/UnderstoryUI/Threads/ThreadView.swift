// Shows one thread: what was said and done, what it needs now, and where to answer.
import PoiseKit
import QuickLook
import SwiftUI
import UnderstoryKit

struct ThreadView: View {
    let ref: ThreadRef
    let computer: ComputerModel
    let model: HostModel
    let onDelete: () -> Void
    @State private var finder = ThreadFinder()
    @State private var preview = FilePreview()
    @State private var showsChanges = false
    @State private var isShort = false
    @State private var widths = (window: CGFloat(0), content: CGFloat(0))
    /// How much a scroll bar takes from the thread's width, so the message box stays in line with it.
    /// It has a limit, and waits for both widths: space added here widens the thread it is measured from.
    private var scrollBar: CGFloat {
        widths.content > 0 ? min(max(0, widths.window - widths.content), Self.widestScrollBar) : 0
    }
    private static let widestScrollBar: CGFloat = 20
    /// A comfortable line of text.
    static let readingWidth: CGFloat = 760
    private static let narrowWidth: CGFloat = 560
    /// Less than this is left when a keyboard is up, so the conversation needs all the room there is.
    private static let shortHeight: CGFloat = 480

    var body: some View {
        Group {
            if let thread = computer.states[ref.thread] {
                content(thread)
            } else {
                if computer.isConnected {
                    Text("Opening this thread…").font(PoiseTypography.reading).foregroundStyle(Color.poiseMid)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    OfflineState(computer: computer).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .background(Color.poiseGround)
        .onAppear { computer.follow(ref.thread) }
        .onDisappear { computer.unfollow(ref.thread) }
    }

    private func content(_ thread: ThreadState) -> some View {
        let matches = finder.matches(thread.items)
        return VStack(spacing: 0) {
            ThreadHeader(
                thread: thread, computer: computer, ref: ref, isNarrow: widths.window < Self.narrowWidth,
                showsComputer: model.computers.count > 1,
                find: { finder.isOpen = true },
                showChanges: { showsChanges.toggle() }, onDelete: onDelete)
            if !computer.isConnected { OfflineLine(computer: computer) }
            if finder.isOpen { FindBar(finder: $finder, matches: matches) }
            items(thread, found: finder.current(matches))
            VStack(spacing: PoiseSpacing.gutter) {
                if !isShort { QueuedMessages(thread: thread, computer: computer) }
                MessageBox(
                    draft: .thread(ref), drafts: model.drafts, computer: computer, thread: thread, isShort: isShort,
                    choice: Binding {
                        thread.choice
                    } set: {
                        computer.tell(.choose(ref.thread, $0))
                    }
                ) { message, isNow in
                    await computer.ask(.send(ref.thread, message, now: isNow)) != nil
                }
            }
            .frame(maxWidth: Self.readingWidth)
            .padding(.horizontal, PoiseSpacing.wideGutter)
            .padding(.bottom, PoiseSpacing.gutter)
            .padding(.trailing, scrollBar)
        }
        .onGeometryChange(for: CGSize.self, of: \.size) {
            widths.window = $0.width
            isShort = $0.height < Self.shortHeight
        }
        .focusedSceneValue(
            \.threadActions,
            ThreadActions(isSettled: thread.isSettled, isWorking: thread.isWorking) {
                finder.isOpen = true
            } settle: {
                computer.toggleSettled(ref.thread)
            } stop: {
                computer.tell(.stop(ref.thread))
            }
        )
        .environment(\.foundWords, finder.isOpen ? finder.words : "")
        .environment(\.filePreview, preview)
        .environment(
            \.openURL,
            OpenURLAction { url in
                guard let path = FileLink.path(in: url) else { return .systemAction }
                Task { await preview.open(path, in: ref.thread, on: computer) }
                return .handled
            }
        )
        .quickLookPreview($preview.shown, in: preview.files)
        .inspector(isPresented: $showsChanges) {
            ChangesPanel(thread: thread, ref: ref, computer: computer, drafts: model.drafts) { showsChanges = false }
                .environment(\.filePreview, preview)
                .inspectorColumnWidth(min: 320, ideal: 440, max: 720)
        }
    }

    private func items(_ thread: ThreadState, found: Int?) -> some View {
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
                    ForEach(thread.shownItems) { item in
                        ThreadItemView(
                            item: item, ref: ref, computer: computer, currentRequest: thread.requests.first?.id,
                            folder: thread.folder
                        )
                        .id(item.id)
                    }
                    if thread.status == .working { ThreadStatusMark(.working) }
                    if isShort { QueuedMessages(thread: thread, computer: computer) }
                }
                .frame(maxWidth: Self.readingWidth)
                .padding(PoiseSpacing.wideGutter)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { widths.content = $0 }
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .onChange(of: found) { if let found { scroller.scrollTo(found, anchor: .center) } }
        }
    }
}
