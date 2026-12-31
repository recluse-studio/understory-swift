// Shows one thread: what was said and done, what it needs now, and where to answer.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadView: View {
    let ref: ThreadRef
    let computer: ComputerModel
    let model: HostModel
    let onDelete: () -> Void
    @State private var finder = ThreadFinder()
    /// How much a scroll bar takes from the thread's width, so the message box stays in line with it.
    @State private var widths = (window: CGFloat(0), content: CGFloat(0))
    /// A comfortable line of text.
    static let readingWidth: CGFloat = 760

    var body: some View {
        Group {
            if let thread = computer.states[ref.thread] {
                content(thread)
            } else {
                Text(computer.isConnected ? "Opening this thread…" : "\(computer.name) cannot be reached.")
                    .font(PoiseTypography.reading)
                    .foregroundStyle(Color.poiseMid)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                thread: thread, computer: computer, ref: ref, find: { finder.isOpen = true }, onDelete: onDelete)
            if finder.isOpen { FindBar(finder: $finder, matches: matches) }
            items(thread, found: finder.current(matches))
            VStack(spacing: PoiseSpacing.gutter) {
                QueuedMessages(thread: thread, computer: computer)
                MessageBox(
                    draft: .thread(ref), drafts: model.drafts, computer: computer, thread: thread,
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
            .padding(.trailing, max(0, widths.window - widths.content))
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { widths.window = $0 }
        .focusedSceneValue(
            \.threadActions,
            ThreadActions(isSettled: thread.isSettled, isWorking: thread.isWorking) {
                finder.isOpen = true
            } settle: {
                computer.tell(.settle(ref.thread, !thread.isSettled))
            } stop: {
                computer.tell(.stop(ref.thread))
            }
        )
        .environment(\.foundWords, finder.isOpen ? finder.words : "")
    }

    private func items(_ thread: ThreadState, found: Int?) -> some View {
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
                    ForEach(thread.items) { item in
                        ThreadItemView(
                            item: item, ref: ref, computer: computer, currentRequest: thread.requests.first?.id
                        )
                        .id(item.id)
                    }
                    if thread.status == .working { ThreadStatusMark(.working) }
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
