import Foundation

// The numbers `poise play` reads for each kind of game. The rules and limits are in docs/PLAY_GENRES.md and are checked
// by the command, so they are not repeated here.

/// How often a simulated player won.
public struct PoisePlayTally: Codable, Equatable, Sendable {
    public let wins, tries: Int
    public init(wins: Int, tries: Int) { self.wins = wins; self.tries = tries }
}

/// One turn of a puzzle: the legal moves, and how many of them still lead to a solution.
public struct PoisePlayTurnMoves: Codable, Equatable, Sendable {
    public let moves, good: Int
    public init(moves: Int, good: Int) { self.moves = moves; self.good = good }
}

/// One required jump. `rise` is negative when the landing is lower than the take-off.
public struct PoisePlayGap: Codable, Equatable, Sendable {
    public let width, rise: Double
    public let landingVisible: Bool
    public init(width: Double, rise: Double, landingVisible: Bool) { self.width = width; self.rise = rise; self.landingVisible = landingVisible }
}

/// One threat, from the first sign of it to the moment it can hit.
public struct PoisePlayThreat: Codable, Equatable, Sendable {
    public let name: String
    public let warningMs: Double
    public let choices: Int
    public let moveMs, latencyMs: Double
    public init(name: String, warningMs: Double, choices: Int, moveMs: Double, latencyMs: Double) {
        self.name = name; self.warningMs = warningMs; self.choices = choices; self.moveMs = moveMs; self.latencyMs = latencyMs
    }
}

/// A jump designed by its height and its time, and what the running game measured.
public struct PoisePlayJump: Codable, Equatable, Sendable {
    public let height, apexMs, fallMs, runSpeed, measuredHeight, measuredApexMs, graceMs, bufferMs: Double
    public init(height: Double, apexMs: Double, fallMs: Double, runSpeed: Double, measuredHeight: Double, measuredApexMs: Double, graceMs: Double, bufferMs: Double) {
        self.height = height; self.apexMs = apexMs; self.fallMs = fallMs; self.runSpeed = runSpeed
        self.measuredHeight = measuredHeight; self.measuredApexMs = measuredApexMs; self.graceMs = graceMs; self.bufferMs = bufferMs
    }

    /// Set the game's physics from these, in distance units and seconds.
    public var risingGravity: Double { 2 * height / pow(apexMs / 1000, 2) }
    public var fallingGravity: Double { 2 * height / pow(fallMs / 1000, 2) }
    public var launchSpeed: Double { 2 * height / (apexMs / 1000) }

    /// How far the jump carries to a landing `rise` above the take-off.
    public func reach(rise: Double = 0) -> Double {
        guard rise < height else { return 0 }
        return runSpeed * (apexMs + fallMs * ((height - rise) / height).squareRoot()) / 1000
    }
}

/// Each plan's win rate, from 0 to 1, in each situation. `opposed` is true when two sides choose at once.
public struct PoisePlayMatchups: Codable, Equatable, Sendable {
    public let opposed: Bool
    public let situations: [String]
    public let plans: [String: [Double]]
    public init(opposed: Bool, situations: [String], plans: [String: [Double]]) { self.opposed = opposed; self.situations = situations; self.plans = plans }
}

struct PoisePlayResults: Codable {
    let levels: [PoisePlayBalance]
    let jump: PoisePlayJump?
    let matchups: PoisePlayMatchups?
}
