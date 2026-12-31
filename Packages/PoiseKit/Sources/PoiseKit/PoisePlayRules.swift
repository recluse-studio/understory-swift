import Foundation

// MARK: - Play Worth Another Turn (docs/PLAY.md)
//
// These checks show that a game has said and recorded the right things.
// They cannot show that anyone understood it or enjoyed it.

private func plainLineProblems(_ text: String, name: String, maxWords: Int) -> [String] {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return ["\(name) is missing."] }
    var problems: [String] = []
    let words = PoiseStoryRules.wordCount(trimmed)
    if words > maxWords { problems.append("\(name) has \(words) words; keep it to \(maxWords).") }
    if trimmed.contains("!") { problems.append("\(name) contains an exclamation mark.") }
    return problems
}

/// What a player can read at any moment of play (PL-5, PL-6, CC-6).
public struct PoisePlayTurn: Equatable, Sendable {
    /// What the player is trying to do, such as "Light every path home."
    public let goal: String
    /// Progress and what is left to spend, such as "Oil 9 of 17 · Paths lit 1 of 2".
    public let status: String
    /// What the main control does now, such as "Hang lantern". Nil while the game is answering a move.
    public let action: String?

    public init(goal: String, status: String, action: String?) {
        self.goal = goal
        self.status = status
        self.action = action
    }

    public var problems: [String] {
        var found = plainLineProblems(goal, name: "Goal", maxWords: 14)
        found += plainLineProblems(status, name: "Status", maxWords: 14)
        if let action { found += plainLineProblems(action, name: "Action", maxWords: 3) }
        return found
    }
}

/// How an attempt ended (PL-8, PL-9).
public enum PoisePlayOutcome: Equatable, Sendable {
    /// `worldAnswer` names what visibly changes in the world, such as "Every window in the warren lights".
    case won(worldAnswer: String)
    /// `cause` is one sentence the player can act on. `marksPlace` is true when the board shows where it went wrong.
    case lost(cause: String, marksPlace: Bool, keepsArrangement: Bool, actionsToRetry: Int)

    public var problems: [String] {
        switch self {
        case .won(let worldAnswer):
            return worldAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? ["The win changes nothing in the world."] : []
        case .lost(let cause, let marksPlace, let keepsArrangement, let actionsToRetry):
            var found = plainLineProblems(cause, name: "Cause of the loss", maxWords: 14)
            if !marksPlace { found.append("The board does not show where the attempt failed.") }
            if !keepsArrangement { found.append("The player's arrangement is lost.") }
            if actionsToRetry != 1 { found.append("Trying again takes \(actionsToRetry) actions; it should take one.") }
            return found
        }
    }
}

/// One level's balance record, filled in by the game's own solver and lazy players (PL-2, PL-4).
public struct PoisePlayBalance: Codable, Equatable, Sendable {
    public let level: String
    /// Teaching levels may be won by a lazy plan.
    public let isTeaching: Bool
    /// True only when a solver finished the level using the controls that ship.
    public let solvedWithShippedControls: Bool
    /// Every lazy plan that was tried, and whether it won.
    public let lazyPlans: [String: Bool]
    /// A player who guesses half the time, or who plays with human timing error (DC-1, PZ-2, AC-2).
    public var imperfectPlayer: PoisePlayTally?
    /// Why a jump in difficulty is meant.
    public var spikeBecause: String?
    /// Puzzles: legal moves and good moves, turn by turn, from an exact solver (PZ-1).
    public var turns: [PoisePlayTurnMoves]?
    /// Puzzles without an exact solver: a player who only guesses (PZ-1).
    public var randomPlayer: PoisePlayTally?
    /// Platformers: every required jump (PF-2, PF-4).
    public var gaps: [PoisePlayGap]?
    /// Action games: every threat (AC-1).
    public var threats: [PoisePlayThreat]?

    public init(level: String, isTeaching: Bool, solvedWithShippedControls: Bool, lazyPlans: [String: Bool]) {
        self.level = level
        self.isTeaching = isTeaching
        self.solvedWithShippedControls = solvedWithShippedControls
        self.lazyPlans = lazyPlans
    }

    public var problems: [String] {
        var found: [String] = []
        if !solvedWithShippedControls { found.append("\(level) was not finished using the shipped controls.") }
        guard !isTeaching else { return found }
        if lazyPlans.isEmpty { found.append("\(level) was not tried by any lazy plan.") }
        for plan in lazyPlans.filter(\.value).keys.sorted() {
            found.append("\(level) is won without thinking by: \(plan).")
        }
        return found
    }

    /// The balance results `poise play` reads. Write them from the game's own balance test, then run `poise play --stamp`.
    public static func results(_ levels: [PoisePlayBalance], jump: PoisePlayJump? = nil, matchups: PoisePlayMatchups? = nil) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(PoisePlayResults(levels: levels, jump: jump, matchups: matchups))
    }

    /// Checks a whole game. A game made only of teaching levels never asks for a decision.
    public static func problems(in levels: [PoisePlayBalance]) -> [String] {
        guard !levels.isEmpty else { return ["No levels were checked."] }
        var found = levels.flatMap(\.problems)
        if levels.allSatisfy(\.isTeaching) { found.append("Every level is marked as teaching.") }
        return found
    }
}
