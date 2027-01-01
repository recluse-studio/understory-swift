// Proves that a thread can be run from start to finish in the real views, by keyboard and by buttons.
import AppKit
import SwiftUI
import Testing
import UnderstoryKit
import UnderstoryTesting

@testable import UnderstoryUI

extension WindowTests {
    @MainActor
    @Suite(.serialized)
    struct ThreadJourneyTests {
        enum Route: CaseIterable { case keyboard, buttons }

        @Test(.timeLimit(.minutes(3)), arguments: Route.allCases)
        func runAThreadByKeyboardAndByButton(_ route: Route) async throws {
            let folder = FileManager.default.temporaryDirectory.appending(path: "journey-\(UUID())")
            defer { try? FileManager.default.removeItem(at: folder) }
            let host = try await PracticeHost(folder: folder)
            let other = try #require(try await host.play(.stopped).first)
            let drafts = folder.appending(path: "drafts.json")
            let line = PracticeLine.computer
            let computer = ComputerModel(line, isThisComputer: true) { _ in PracticeLine(host.supervisor) }
            let model = HostModel(computers: [computer], drafts: DraftStore(file: drafts))
            model.start()
            let window = OffscreenWindow(MainWindow(model: model))
            let person = Person(window: window, route: route)
            try await window.wait("the threads") { window.shows("Publish the summer sailing guide") }

            // Start a thread that asks to run a command.
            try await person.newThread()
            try await person.send("Fix the tide times that are an hour early")
            try await window.wait("the command") { window.shows("swift test --filter TideTableTests") }
            let summary = try #require(computer.threads.first { $0.id != other })
            let id = summary.id
            func state() async throws -> ThreadState { try #require(await host.supervisor.state(of: id)) }

            // Return alone must not approve. A second message waits its turn.
            try await person.send("Choose a colour for the harbour lights")
            try await window.wait("the queued message") { window.shows("Queued: sent when this turn ends") }
            let asking = try await state()
            #expect(asking.requests.count == 1 && asking.queue.count == 1)

            try await person.choose(1, "Allow")
            try await window.wait("the question") { window.shows("Which should the harbour chart use?") }
            try await person.choose(2, "Each light's real colour")
            try await window.wait("the end") { window.shows("I have used that on the chart.") }

            try await person.find("12 tests")
            try await window.wait("two places") { window.shows("1 of 2") }
            try await person.closeFind()

            // A draft survives another thread and another window.
            try await person.write("Not sent yet")
            try await person.open("Publish the summer sailing guide", steps: 1)
            try await window.wait("the other thread") { window.shows("Reconnect, then send a message to try again.") }
            #expect(!window.elements.contains { $0.value == "Not sent yet" })
            window.close()
            let silent = ComputerModel(line) { _ in throw CancellationError() }
            let both = HostModel(computers: [silent, computer], drafts: DraftStore(file: drafts))
            #expect(both.preferredComputer === computer, "A computer that answers comes before one that does not")
            let reopened = HostModel(computers: [computer], drafts: DraftStore(file: drafts))
            let second = OffscreenWindow(
                MainWindow(model: reopened, opening: ThreadRef(computer: computer.id, thread: id)))
            defer { second.close() }
            try await second.wait("the draft") { second.elements.contains { $0.value == "Not sent yet" } }
            let nameless = second.elements.filter { $0.role == "AXButton" && $0.name.isEmpty }
            #expect(nameless.isEmpty, "\(nameless.count) buttons have no name")

            try await Person(window: second, route: route).settle()
            try await second.wait("the thread to settle") { computer.threads.first { $0.id == id }?.status == .settled }

            // Both routes must leave the same thread behind.
            let final = try await state()
            #expect(Self.outline(final) == Self.expected)
        }

        private static func outline(_ state: ThreadState) -> [String] {
            state.items.map { item in
                switch item.content {
                case .message(let message): "sent \(message.text)"
                case .reply(let text): "reply \(text.prefix(20))"
                case .activity(let step): "step \(step.title)"
                case .request(let request, let answer): "\(request.subject) \(answer?.choice ?? "open")"
                case .ending, .undone: "ended"
                }
            }
        }

        private static let expected = [
            "sent Fix the tide times that are an hour early", "reply The times ignore sum",
            "step Read Sources/TideTable.swift",
            "command allow", "step Ran swift test --filter TideTableTests", "reply The tide times are r",
            "sent Choose a colour for the harbour lights", "reply The chart can use on",
            "question Each light's real colour",
            "reply I have used that on ",
        ]
    }
}

/// Does the same things by one route or the other.
@MainActor
private struct Person {
    let window: OffscreenWindow
    let route: WindowTests.ThreadJourneyTests.Route

    func newThread() async throws {
        if route == .keyboard { try await window.key("n", .command) } else { try await window.press("New Thread") }
        try await window.wait("a place to write") { window.shows("What should the agent do?") }
    }

    func write(_ words: String) async throws {
        if route == .keyboard { try await window.type(words) } else { try await window.write(words, in: "Write ") }
    }

    func send(_ words: String) async throws {
        try await write(words)
        if route == .keyboard { return try await window.pressReturn() }
        try await window.press(
            window.elements.contains { $0.name == "Queue this message" } ? "Queue this message" : "Send this message")
    }

    func choose(_ number: Int, _ name: String) async throws {
        if route == .keyboard { try await window.key("\(number)", .command) } else { try await window.press(name) }
    }

    func find(_ words: String) async throws {
        if route == .keyboard {
            try await window.key("f", .command)
            try await Task.sleep(for: .milliseconds(100))
            try await window.type(words)
        } else {
            try await window.press("Find in this thread")
            try await window.write(words, in: "Find in this thread")
        }
    }

    func closeFind() async throws {
        if route == .keyboard { try await window.key("\u{1b}", code: 53) } else { try await window.press("Close Find") }
        try await window.wait("Find to close") { !window.elements.contains { $0.name == "Close Find" } }
        if route == .keyboard { try await window.focus("Write ") }
    }

    func open(_ title: String, steps: Int) async throws {
        if route == .keyboard {
            for _ in 0..<steps { try await window.key("\u{F701}", code: 125, [.command, .option]) }
        } else {
            let row = window.elements.first { $0.role == "AXButton" && $0.name.hasPrefix(title) }
            try await window.press(try #require(row).name)
        }
    }

    /// Settle sits in a menu that opens outside the window, so both routes use its shortcut.
    func settle() async throws { try await window.key("k", [.command, .shift]) }
}
