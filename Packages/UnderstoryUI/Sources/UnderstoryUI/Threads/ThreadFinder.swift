// Finds words in a thread and steps from one place to the next.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadFinder: Equatable {
    var isOpen = false
    var words = ""
    private(set) var place = 0

    func matches(_ items: [ThreadItem]) -> [Int] {
        guard isOpen, !words.isEmpty else { return [] }
        return items.filter { ThreadItemView.searchText($0).localizedStandardContains(words) }.map(\.id)
    }

    func current(_ matches: [Int]) -> Int? { matches.isEmpty ? nil : matches[min(place, matches.count - 1)] }

    mutating func step(_ direction: Int, _ matches: [Int]) {
        guard !matches.isEmpty else { return }
        place = (min(place, matches.count - 1) + direction + matches.count) % matches.count
    }

    mutating func close() { self = ThreadFinder() }
    mutating func restart() { place = 0 }
}

struct FindBar: View {
    @Binding var finder: ThreadFinder
    let matches: [Int]
    @FocusState private var isFocused: Bool

    private var count: String {
        guard !finder.words.isEmpty else { return "" }
        guard let current = finder.current(matches), let place = matches.firstIndex(of: current) else {
            return "Not found"
        }
        return "\(place + 1) of \(matches.count)"
    }

    var body: some View {
        HStack(spacing: PoiseSpacing.gutter) {
            TextField("Find in this thread", text: $finder.words)
                .textFieldStyle(.plain)
                .font(PoiseTypography.reading)
                .foregroundStyle(Color.poiseBone)
                .focused($isFocused)
                .onSubmit { finder.step(1, matches) }
                .padding(.horizontal, PoiseSpacing.gutter)
                .frame(minHeight: ThisDevice.target)
                .background(Color.poiseLift, in: RoundedRectangle(cornerRadius: PoiseRadius.field))
                .accessibilityLabel("Find in this thread")
            Text(count).font(PoiseTypography.value).foregroundStyle(Color.poiseMid).fixedSize()
            Button("Previous") { finder.step(-1, matches) }.keyboardShortcut("g", modifiers: [.command, .shift])
                .accessibilityLabel("Previous match").disabled(matches.isEmpty)
            Button("Next") { finder.step(1, matches) }.keyboardShortcut("g").accessibilityLabel("Next match")
                .disabled(matches.isEmpty)
            Button("Close") { finder.close() }.keyboardShortcut(.cancelAction).accessibilityLabel("Close Find")
        }
        .buttonStyle(.understory(.quiet))
        .padding(.horizontal, PoiseSpacing.wideGutter)
        .padding(.bottom, PoiseSpacing.step * 2)
        .onAppear { isFocused = true }
        .onChange(of: finder.words) { finder.restart() }
    }
}
