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
    /// Whether a first launch says what the app does.
    let greets: Bool

    @ObservationIgnored private let store: ComputerStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let isOnTailscale: () -> Bool
    /// Set once a person forgets a computer. After that, only they connect one.
    private static let waitsForPerson = "waitsForPersonToConnect"
    @ObservationIgnored private var books: [UUID: NoticeBook] = [:]
    @ObservationIgnored private var hasStarted = false
    /// Tells the person, outside the app, that a thread needs them.
    @ObservationIgnored public var onNotice: (AttentionNotice, UUID) -> Void = { _, _ in }

    /// Tells the person, outside the app, that a new device wants to use a computer.
    @ObservationIgnored public var onAsking: (AskingDevice, String) -> Void = { _, _ in }

    init(
        computers: [ComputerModel], drafts: DraftStore, store: ComputerStore = .memory,
        finder: ComputerFinder = ComputerFinder(showing: []), greets: Bool = false,
        defaults: UserDefaults = .standard, isOnTailscale: @escaping () -> Bool = { ThisDevice.isOnTailscale }
    ) {
        self.defaults = defaults
        self.isOnTailscale = isOnTailscale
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

    /// Where a new thread goes unless the person chooses: the first computer that answers, or the first to say why not.
    var preferredComputer: ComputerModel? {
        computers.first { $0.hasAnswered && !$0.isRefused } ?? computers.first
    }

    func thread(_ ref: ThreadRef) -> ThreadState? { computer(ref.computer)?.states[ref.thread] }

    // MARK: Computers

    func connect(_ host: FoundHost) {
        let new = PairedComputer(asking: host, deviceName: ThisDevice.name)
        // An earlier try that was never let in gives way to this one.
        for old in pairedComputers where old.isAsking && old.addresses == new.addresses { remove(old.id) }
        pairedComputers.append(new)
        add(ComputerModel(new))
    }

    /// Whether looking on the network could help: nothing is connected yet, or a computer may have moved.
    var needsToLook: Bool {
        computers.isEmpty || pairedComputers.contains { computer($0.id)?.status == .offline }
    }

    /// Follows a known computer to its new address. With none known, connects the only one there is, but just over
    /// Tailscale, where nobody else can stand in for it. Anywhere else a person chooses.
    func notice(_ found: [FoundHost]) {
        for paired in pairedComputers {
            guard let model = computer(paired.id), model.status == .offline,
                let host = found.first(where: { $0.id == paired.hostID?.uuidString })
            else { continue }
            model.moved(to: host)
        }
        guard computers.isEmpty, found.count == 1, let only = found.first, isOnTailscale(),
            !defaults.bool(forKey: Self.waitsForPerson)
        else { return }
        let own = only.addresses.filter(TailscaleAddress.matches)
        if !own.isEmpty { connect(FoundHost(id: only.id, name: only.name, addresses: own, port: only.port)) }
    }

    func forget(_ computer: PairedComputer) {
        defaults.set(true, forKey: Self.waitsForPerson)
        remove(computer.id)
        save()
    }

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
        for old in pairedComputers where old.id != computer.id {
            let isGone = self.computer(old.id)?.status == .refused(.replaced)
            let isSame =
                old.certificateMark == computer.certificateMark
                || isGone && !Set(old.addresses).isDisjoint(with: computer.addresses)
            if isSame { remove(old.id) }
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
