// Opens every practice thread in the app's real window, so a build that freezes or stays blank is caught.
import Foundation
import UnderstoryKit

enum WindowCheck {
    /// Nil when every thread opened. A frozen window never returns, so the caller must also keep time.
    static func run(_ model: HostModel) async -> String? {
        guard let computer = model.computers.first else { return "There is no practice computer." }
        model.start()
        guard await happens({ computer.threads.count > 5 }) else { return "The practice threads did not arrive." }
        for thread in computer.threads {
            model.opening = ThreadRef(computer: computer.id, thread: thread.id)
            guard await happens({ computer.isShown(thread.id) }) else { return "\(thread.title) did not open." }
            // Leaves time for the window to draw it.
            try? await Task.sleep(for: .milliseconds(300))
        }
        computer.stop()
        return nil
    }

    private static func happens(_ check: () -> Bool) async -> Bool {
        for _ in 0..<200 where !check() { try? await Task.sleep(for: .milliseconds(50)) }
        return check()
    }
}
