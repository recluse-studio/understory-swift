// Lists what an agent can tell the host while it works, in the same words for every agent.

public enum AgentEvent: Sendable, Equatable {
    /// The agent's own name for the conversation, used to resume it later.
    case session(String)
    /// The permission the agent says it is really using.
    case permission(PermissionChoice)
    case reply(String)
    case activity(Activity)
    case asked(PendingRequest)
    /// The agent no longer needs an answer.
    case withdrew(request: String)
    /// The words a message may begin with after a slash.
    case commands([String])
    case ended(TurnEnding)
}
