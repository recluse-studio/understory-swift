// A clock that stands still until it is moved, so practice threads always show the same times.
import Foundation
import UnderstoryKit

public final class HeldClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time: Date

    /// Held at 09:41 today.
    public init() {
        time = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: Date()) ?? Date()
    }

    public var now: Date { lock.withLock { time } }

    public func move(minutes: Double) { lock.withLock { time += minutes * 60 } }
}
