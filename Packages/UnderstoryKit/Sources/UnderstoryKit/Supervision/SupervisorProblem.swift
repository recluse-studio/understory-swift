// Explains why the supervisor could not do what a person asked.

enum SupervisorProblem: Error, Equatable, CustomStringConvertible {
    case alreadyAnswered
    case wrongAnswer
    case stillWorking
    case nothingToUndo
    case noThread
    case unknownAgent(String)
    case permissionNotOffered(agent: String, String)

    var description: String {
        switch self {
        case .alreadyAnswered: "This was already answered."
        case .wrongAnswer: "That is not one of the answers offered."
        case .stillWorking: "This thread is still working. Stop it first."
        case .nothingToUndo: "There is no turn to undo."
        case .noThread: "This thread was deleted."
        case .unknownAgent(let id): "This computer has no agent called \(id). Choose another agent."
        case .permissionNotOffered(let agent, let permission):
            "\(agent) has no \(permission) mode. Choose another permission."
        }
    }
}
