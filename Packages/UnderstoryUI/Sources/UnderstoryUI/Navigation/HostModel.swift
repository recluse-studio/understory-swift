// Holds every computer this device can use, and the drafts written on it. Views read only this.
import Foundation
import Observation
import UnderstoryKit

@Observable
public final class HostModel {
    public private(set) var computers: [ComputerModel] = []
    public let drafts: DraftStore
    let finder: ComputerFinder
    /// Computers this device was let in to, or is asking, whether or not they answer now.
    private(set) var pairedComputers: [PairedComputer] = []
    /// A thread chosen outside any window, such as from a notice. A window takes it and clears it.
    public var opening: ThreadRef?
    private var storeProblem: String?
    /// Whether a first launch says what the app does. Practice scenes start past it.
    let greets: Bool

    @ObservationIgnored private let store: ComputerStore
    @ObservationIgnored private var books: [UUID: NoticeBook] = [:]
    @ObservationIgnored private var practiceID: UUID?
    @ObservationIgnored private var hasStarted = false
    /// Tells the person, outside the app, that a thread needs them.
    @ObservationIgnored public var onNotice: (AttentionNotice, UUID) -> Void = { _, _ in }

    /// Tells the person, outside the app, that a new device wants to use a computer.
    @ObservationIgnored public var onAsking: (AskingDevice, String) -> Void = { _, _ in }

    init(
        computers: [ComputerModel], drafts: DraftStore, store: ComputerStore = .memory,
        finder: ComputerFinder = .practice, greets: Bool = false
    ) {
        self.finder = finder
        self.greets = greets
        self.drafts = drafts
        self.store = store
        for computer in computers { add(computer) }
        do {
            pairedComputers = try store.read()
        } catch {
            storeProblem = "The computers you connected could not be read: \(error.localizedDescription)"
        }
        for paired in pairedComputers { add(ComputerModel(paired)) }
    }

    public func start() {
        hasStarted = true
        for computer in computers { computer.start() }
    }

    public func reconnect() { for computer in computers where !computer.isConnected { computer.reconnect() } }

    public func computer(_ id: UUID?) -> ComputerModel? { computers.first { $0.id == id } }

    func thread(_ ref: ThreadRef) -> ThreadState? { computer(ref.computer)?.states[ref.thread] }

    // MARK: Computers

    func connect(_ host: FoundHost) {
        let new = PairedComputer(asking: host, deviceName: ThisDevice.name)
        // An earlier try that was never let in gives way to this one.
        for old in pairedComputers where old.isAsking && old.addresses == new.addresses { remove(old.id) }
        pairedComputers.append(new)
        add(ComputerModel(new))
    }

    func forget(_ computer: PairedComputer) {
        remove(computer.id)
        save()
    }

    var isPractising: Bool { computers.contains { $0.id == practiceID } }

    /// Adds a pretend computer to try things on. Nothing it does is real.
    func practise() {
        guard !isPractising else { return }
        let practice = AppLaunch.practice(.sixThreads)
        practiceID = practice.id
        add(practice)
    }

    func stopPractising() { if let practiceID { remove(practiceID) } }

    private func add(_ computer: ComputerModel) {
        computer.onPaired = { [weak self] in self?.keep($0) }
        computer.onAsking = { [weak self, weak computer] in self?.onAsking($0, computer?.name ?? "this computer") }
        computer.onOverview = { [weak self, id = computer.id] in self?.books[id, default: NoticeBook()].learn($0) }
        computer.onSummary = { [weak self, id = computer.id] summary in
            guard let self else { return }
            for notice in books[id, default: NoticeBook()].take(summary) { onNotice(notice, id) }
        }
        computers.append(computer)
        if hasStarted { computer.start() }
    }

    private func remove(_ id: UUID) {
        computer(id)?.stop()
        computers.removeAll { $0.id == id }
        pairedComputers.removeAll { $0.id == id }
    }

    /// Saves a computer that let this device in. Connecting to it again replaces it, so it is never listed twice.
    private func keep(_ computer: PairedComputer) {
        for old in pairedComputers where old.id != computer.id && old.certificateMark == computer.certificateMark {
            remove(old.id)
        }
        guard let index = pairedComputers.firstIndex(where: { $0.id == computer.id }) else { return }
        pairedComputers[index] = computer
        save()
    }

    private func save() {
        let known = pairedComputers.filter { !$0.isAsking }
        do { try store.write(known) } catch {
            storeProblem = "This connection could not be saved: \(error.localizedDescription)"
        }
    }

    // MARK: Problems

    /// The first thing to say above the threads, if anything went wrong.
    var problem: String? { storeProblem ?? computers.lazy.compactMap(\.problem).first }

    func dismissProblem() {
        if storeProblem != nil { storeProblem = nil } else { computers.first { $0.problem != nil }?.problem = nil }
    }
}
