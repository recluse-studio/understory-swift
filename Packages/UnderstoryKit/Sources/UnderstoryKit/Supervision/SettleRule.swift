// Decides when a finished thread has been quiet long enough to be put away.
import Foundation

enum SettleRule {
    static func isDue(_ thread: ThreadState, hours: Int?, at time: Date) -> Bool {
        guard let hours, !thread.isPinned, [.ready, .stopped].contains(thread.status), thread.queue.isEmpty else {
            return false
        }
        return time.timeIntervalSince(thread.changedAt) >= Double(hours) * 3600
    }
}
