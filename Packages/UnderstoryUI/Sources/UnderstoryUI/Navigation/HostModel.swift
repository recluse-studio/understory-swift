// Holds every computer this device can use, and the drafts written on it. Views read only this.
import Foundation
import Observation
import UnderstoryKit

@Observable
public final class HostModel {
    public private(set) var computers: [ComputerModel] = []
    public let drafts: DraftStore
    /// Computers connected with a code, whether or not they answer now.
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

    init(computers: [ComputerModel], drafts: DraftStore, store: ComputerStore = .memory, greets: Bool = false) {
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

    func connect(_ code: PairingCode) {
        let paired = PairedComputer(code, deviceName: ThisDevice.name)
        // Pairing the same computer again replaces it, so it is never listed twice.
        for old in pairedComputers where old.certificateMark == paired.certificateMark { remove(old.id) }
        pairedComputers.append(paired)
        add(ComputerModel(paired))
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

    /// Replaces a used code with the token the computer gave for it.
    private func keep(_ computer: PairedComputer) {
        guard let index = pairedComputers.firstIndex(where: { $0.id == computer.id }) else { return }
        pairedComputers[index] = computer
        save()
    }

    private func save() {
        let known = pairedComputers.filter { if case .token = $0.credential { true } else { false } }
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
