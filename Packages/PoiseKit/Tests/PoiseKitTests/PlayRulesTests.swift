import XCTest
@testable import PoiseKit

final class PlayRulesTests: XCTestCase {
    func testATurnSaysTheGoalTheStateAndTheAction() {
        XCTAssertEqual(PoisePlayTurn(goal: "Light every path home.", status: "Oil 9 of 17 · Paths lit 1 of 2", action: "Hang lantern").problems, [])
        XCTAssertEqual(PoisePlayTurn(goal: "Light every path home.", status: "Oil 9 of 17", action: nil).problems, [])
        XCTAssertEqual(PoisePlayTurn(goal: " ", status: "", action: "").problems,
                       ["Goal is missing.", "Status is missing.", "Action is missing."])
        XCTAssertFalse(PoisePlayTurn(goal: "Go!", status: "Night 1", action: "Hang the lantern on the post").problems.isEmpty)
    }

    func testAWinIsAnsweredAndALossTeaches() {
        XCTAssertEqual(PoisePlayOutcome.won(worldAnswer: "Every window lights").problems, [])
        XCTAssertEqual(PoisePlayOutcome.won(worldAnswer: "").problems.count, 1)
        XCTAssertEqual(PoisePlayOutcome.lost(cause: "The path went dark by the pond.", marksPlace: true, keepsArrangement: true, actionsToRetry: 1).problems, [])
        XCTAssertEqual(PoisePlayOutcome.lost(cause: "", marksPlace: false, keepsArrangement: false, actionsToRetry: 3).problems.count, 4)
    }

    func testLazyPlansMayOnlyWinTeachingLevels() {
        let lesson = PoisePlayBalance(level: "Night 1", isTeaching: true, solvedWithShippedControls: true, lazyPlans: ["brightest": true])
        let good = PoisePlayBalance(level: "Night 7", isTeaching: false, solvedWithShippedControls: true, lazyPlans: ["brightest": false])
        let lazy = PoisePlayBalance(level: "Night 8", isTeaching: false, solvedWithShippedControls: true, lazyPlans: ["brightest": true, "cheapest": false])
        let untested = PoisePlayBalance(level: "Night 9", isTeaching: false, solvedWithShippedControls: false, lazyPlans: [:])
        XCTAssertEqual(PoisePlayBalance.problems(in: [lesson, good]), [])
        XCTAssertEqual(lazy.problems, ["Night 8 is won without thinking by: brightest."])
        XCTAssertEqual(untested.problems.count, 2)
        XCTAssertEqual(PoisePlayBalance.problems(in: []).count, 1)
        XCTAssertEqual(PoisePlayBalance.problems(in: [lesson]).count, 1)
    }

    func testBalanceResultsUseTheKeysTheValidatorReads() throws {
        let level = PoisePlayBalance(level: "Night 7", isTeaching: false, solvedWithShippedControls: true, lazyPlans: ["brightest": false])
        let data = try PoisePlayBalance.results([level])
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: [[String: Any]]])
        XCTAssertEqual(Set(try XCTUnwrap(root["levels"]?.first).keys), ["level", "isTeaching", "solvedWithShippedControls", "lazyPlans"])
        XCTAssertEqual(try JSONDecoder().decode([String: [PoisePlayBalance]].self, from: data)["levels"], [level])
    }

    func testAJumpIsBuiltFromItsHeightAndTime() {
        let jump = PoisePlayJump(height: 4, apexMs: 400, fallMs: 300, runSpeed: 6, measuredHeight: 4, measuredApexMs: 400, graceMs: 100, bufferMs: 80)
        XCTAssertEqual(jump.risingGravity, 50, accuracy: 1e-9)
        XCTAssertEqual(jump.launchSpeed, 20, accuracy: 1e-9)
        XCTAssertEqual(jump.reach(), 4.2, accuracy: 1e-9)
        XCTAssertEqual(jump.reach(rise: 3), 3.3, accuracy: 1e-9)
        XCTAssertEqual(jump.reach(rise: 4), 0)
    }

    func testGenreNumbersUseTheKeysTheValidatorReads() throws {
        var level = PoisePlayBalance(level: "1", isTeaching: false, solvedWithShippedControls: true, lazyPlans: ["run": false])
        level.imperfectPlayer = PoisePlayTally(wins: 3, tries: 100)
        level.turns = [PoisePlayTurnMoves(moves: 8, good: 1)]
        level.gaps = [PoisePlayGap(width: 2, rise: -1, landingVisible: true)]
        level.threats = [PoisePlayThreat(name: "Owl", warningMs: 900, choices: 4, moveMs: 200, latencyMs: 50)]
        let data = try PoisePlayBalance.results([level], matchups: PoisePlayMatchups(opposed: true, situations: ["a", "b"], plans: ["x": [0, 1], "y": [1, 0]]))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(root.keys), ["levels", "matchups"])
        let first = try XCTUnwrap((root["levels"] as? [[String: Any]])?.first)
        XCTAssertEqual(Set(first.keys), ["level", "isTeaching", "solvedWithShippedControls", "lazyPlans", "imperfectPlayer", "turns", "gaps", "threats"])
        XCTAssertEqual(Set(try XCTUnwrap((first["threats"] as? [[String: Any]])?.first).keys), ["name", "warningMs", "choices", "moveMs", "latencyMs"])
    }
}
