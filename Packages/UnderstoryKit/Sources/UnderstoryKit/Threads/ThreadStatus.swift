// Names the five states a thread can be in, in the order a person should see them.

public enum ThreadStatus: String, Codable, Sendable, CaseIterable, Comparable {
    case waiting, working, stopped, ready, settled

    public var word: String {
        switch self {
        case .waiting: "Needs you"
        case .working: "Working"
        case .stopped: "Stopped"
        case .ready: "Ready"
        case .settled: "Settled"
        }
    }

    public static func < (left: ThreadStatus, right: ThreadStatus) -> Bool {
        (allCases.firstIndex(of: left) ?? 0) < (allCases.firstIndex(of: right) ?? 0)
    }
}
