// Says how much an agent may do before it has to ask.

public enum PermissionChoice: String, Codable, Sendable, CaseIterable {
    case ask, auto, full

    public var title: String {
        switch self {
        case .ask: "Ask first"
        case .auto: "Auto review"
        case .full: "Full access"
        }
    }
}
