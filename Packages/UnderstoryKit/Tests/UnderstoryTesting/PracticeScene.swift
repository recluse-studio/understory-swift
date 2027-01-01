// Sets up the named practice scenes used for learning, for tests and for the visual check.
import Foundation
import UnderstoryKit

public enum PracticeScene: String, CaseIterable, Sendable {
    case empty
    case sixThreads = "six-threads"
    case waitingApproval = "waiting-approval"
    case waitingQuestion = "waiting-question"
    case working, stopped, changes
    case longThread = "long-thread"
    case pairing, offline

    /// Each thread's first message, and how many minutes ago it was sent. Oldest first.
    var threads: [(message: String, minutesAgo: Double)] {
        switch self {
        case .empty: []
        case .waitingApproval: [("Fix the tide times that are an hour early", 4)]
        case .waitingQuestion: [("Choose a colour for the harbour lights", 3)]
        case .working: [("Add wind speed to the forecast", 2)]
        case .stopped: [("Publish the summer sailing guide", 12)]
        case .changes: [("Rename the boats list to fleet", 20)]
        case .longThread: [("Explain how the harbour chart is drawn", 30)]
        case .sixThreads, .pairing, .offline:
            [
                ("Check the spelling on every page", 180), ("Explain how the harbour chart is drawn", 95),
                ("Rename the boats list to fleet", 40), ("Publish the summer sailing guide", 12),
                ("Fix the tide times that are an hour early", 4), ("Add wind speed to the forecast", 2),
            ]
        }
    }
}
