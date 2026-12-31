// Says when a usage limit resets, as a person would.
import Foundation

enum ResetTime {
    static func words(_ seconds: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(seconds))
        let time = date.formatted(date: .omitted, time: .shortened)
        return Calendar.current.isDateInToday(date)
            ? "at \(time)" : "on \(date.formatted(.dateTime.weekday(.wide))) at \(time)"
    }
}
