// Lists every thread on every computer, with a way to search them and start another.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadSidebar: View {
    let model: HostModel
    @Binding var selection: ThreadRef?
    let startThread: () -> Void
    let connect: () -> Void
    @State private var search = ""
    @State private var showsSettled = false
    @FocusState private var isSearching: Bool

    var body: some View {
        let groups = ThreadGroups(model.computers, search: search)
        VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
            VStack(spacing: PoiseSpacing.step * 2) {
                Button("New Thread", action: startThread)
                    .buttonStyle(SidebarButtonStyle())
                    .keyboardShortcut("n")
                searchField
            }
            .padding(.horizontal, PoiseSpacing.step * 2)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PoiseSpacing.step) {
                    group("Needs you", groups.waiting, groups)
                    group("Pinned", groups.pinned, groups)
                    group("Recent", groups.recent, groups)
                    if !groups.settled.isEmpty { settled(groups) }
                    if groups.isEmpty { emptyWords }
                }
                .padding(.horizontal, PoiseSpacing.step * 2)
            }
            SidebarFooter(model: model, connect: connect)
        }
        .padding(.vertical, PoiseSpacing.gutter)
        .background(Color.poiseShade)
        .background { shortcuts }
    }

    private var searchField: some View {
        HStack(spacing: PoiseSpacing.step) {
            TextField("Search threads", text: $search)
                .textFieldStyle(.plain)
                .font(PoiseTypography.reading)
                .foregroundStyle(Color.poiseBone)
                .focused($isSearching)
                .accessibilityLabel("Search threads")
            if !search.isEmpty {
                Button("Clear") { search = "" }.buttonStyle(.plain).font(PoiseTypography.control)
                    .foregroundStyle(Color.poiseInk).frame(minHeight: ThisDevice.target).contentShape(Rectangle())
                    .accessibilityLabel("Clear the search")
            }
        }
        .padding(.horizontal, PoiseSpacing.gutter)
        .frame(minHeight: ThisDevice.target)
        .background(Color.poiseLift, in: RoundedRectangle(cornerRadius: PoiseRadius.field))
    }

    @ViewBuilder
    private func group(_ title: String, _ entries: [ThreadGroups.Entry], _ groups: ThreadGroups) -> some View {
        if !entries.isEmpty {
            heading(title)
            rows(entries, groups)
        }
    }

    private func rows(_ entries: [ThreadGroups.Entry], _ groups: ThreadGroups) -> some View {
        ForEach(entries) { entry in
            ThreadRow(
                entry: entry, isSelected: selection == entry.ref, drawsAttention: groups.oldestWaiting == entry.ref,
                showsComputer: model.computers.count > 1
            ) { selection = entry.ref }
        }
    }

    @ViewBuilder
    private func settled(_ groups: ThreadGroups) -> some View {
        // A search shows its matches wherever they are.
        let isOpen = showsSettled || !search.isEmpty
        Button {
            showsSettled.toggle()
        } label: {
            HStack {
                Text("Settled (\(groups.settled.count))")
                Spacer(minLength: 0)
                Text(isOpen ? "−" : "+").accessibilityHidden(true)
            }
            .font(PoiseTypography.label)
            .foregroundStyle(Color.poiseMid)
            .padding(.horizontal, PoiseSpacing.gutter)
            .frame(minHeight: ThisDevice.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Hide settled threads" : "Show settled threads")
        if isOpen { rows(groups.settled, groups) }
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(PoiseTypography.label)
            .foregroundStyle(Color.poiseMid)
            .padding(.horizontal, PoiseSpacing.gutter)
            .padding(.top, PoiseSpacing.gutter)
            .accessibilityAddTraits(.isHeader)
    }

    private var emptyWords: some View {
        let hasAnswered = model.computers.contains(where: \.hasAnswered)
        return Text(
            !search.isEmpty
                ? "No thread matches “\(search)”."
                : hasAnswered ? "No threads yet." : "Threads show here once a computer answers."
        )
        .font(PoiseTypography.reading)
        .foregroundStyle(Color.poiseMid)
        .padding(PoiseSpacing.gutter)
    }

    /// Moves through the threads and to the search field without a pointer.
    private var shortcuts: some View {
        Group {
            Button("Search Threads") { isSearching = true }.keyboardShortcut("f", modifiers: [.command, .option])
            Button("Next Thread") { step(1) }.keyboardShortcut(.downArrow, modifiers: [.command, .option])
            Button("Previous Thread") { step(-1) }.keyboardShortcut(.upArrow, modifiers: [.command, .option])
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    /// Reads the threads when pressed. A shortcut can outlive the list it was drawn with.
    private func step(_ direction: Int) {
        let refs = ThreadGroups(model.computers, search: search).inOrder.map(\.ref)
        guard !refs.isEmpty else { return }
        let place = selection.flatMap(refs.firstIndex).map { $0 + direction } ?? 0
        if refs.indices.contains(place) { selection = refs[place] }
    }
}

/// A full-width button that sits quietly above a list.
struct SidebarButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PoiseTypography.control)
            .foregroundStyle(Color.poiseBone)
            .frame(maxWidth: .infinity, minHeight: ThisDevice.target)
            .background(
                configuration.isPressed ? Color.poiseRise : Color.poiseLift,
                in: RoundedRectangle(cornerRadius: PoiseRadius.field)
            )
            .contentShape(Rectangle())
    }
}
