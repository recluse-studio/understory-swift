// Holds devices that asked to connect until a person allows them, declines them, or two minutes pass.
import Foundation
import UnderstoryKit

actor WaitingDevices {
    /// Enough for a household, and too few for a stranger to fill the screen.
    private static let most = 5
    private static let patience: Duration = .seconds(120)

    private var line: [(device: AskingDevice, answer: CheckedContinuation<Bool, Never>)] = []
    private var watchers: [UUID: AsyncStream<[AskingDevice]>.Continuation] = [:]

    /// Returns once there is an answer. No answer means no.
    func ask(_ device: AskingDevice) async -> Bool {
        guard line.count < Self.most else { return false }
        let clock = Task {
            try await Task.sleep(for: Self.patience)
            answer(device.id, false)
        }
        defer { clock.cancel() }
        return await withCheckedContinuation { answer in
            line.append((device, answer))
            tell()
        }
    }

    /// False when that device is no longer waiting.
    @discardableResult
    func answer(_ id: UUID, _ isAllowed: Bool) -> Bool {
        guard let place = line.firstIndex(where: { $0.device.id == id }) else { return false }
        line.remove(at: place).answer.resume(returning: isAllowed)
        tell()
        return true
    }

    /// Who is waiting, now and after every change.
    func changes() -> AsyncStream<[AskingDevice]> {
        let (stream, watcher) = AsyncStream.makeStream(of: [AskingDevice].self)
        let id = UUID()
        watchers[id] = watcher
        watcher.onTermination = { _ in Task { await self.forget(id) } }
        watcher.yield(line.map(\.device))
        return stream
    }

    private func forget(_ watcher: UUID) { watchers[watcher] = nil }

    private func tell() { for watcher in watchers.values { watcher.yield(line.map(\.device)) } }
}
