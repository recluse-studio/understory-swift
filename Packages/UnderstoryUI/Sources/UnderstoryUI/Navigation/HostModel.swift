// Holds every computer this device can use, and the drafts written on it. Views read only this.
import Foundation
import Observation
import UnderstoryKit

@Observable
public final class HostModel {
    public private(set) var computers: [ComputerModel]
    public let drafts: DraftStore

    public init(computers: [ComputerModel], drafts: DraftStore) {
        self.computers = computers
        self.drafts = drafts
    }

    public func start() { for computer in computers { computer.start() } }

    public func computer(_ id: UUID?) -> ComputerModel? { computers.first { $0.id == id } }

    func thread(_ ref: ThreadRef) -> ThreadState? { computer(ref.computer)?.states[ref.thread] }

    /// The first thing to say above the threads, if anything went wrong.
    var problem: (text: String, computer: ComputerModel)? {
        computers.lazy.compactMap { computer in computer.problem.map { ($0, computer) } }.first
    }
}
