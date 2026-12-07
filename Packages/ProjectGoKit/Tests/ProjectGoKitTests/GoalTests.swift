import XCTest
@testable import ProjectGoKit

final class GoalTests: XCTestCase {
    func testProgressMaths() {
        let progress = GoalProgress(value: 6_000, goal: 8_000)
        XCTAssertEqual(progress.fraction, 0.75)
        XCTAssertEqual(progress.percent, 75)
        XCTAssertEqual(progress.remaining, 2_000)
        XCTAssertFalse(progress.isComplete)
    }

    func testPercentNeverShows100BeforeTheGoalIsMet() {
        XCTAssertEqual(GoalProgress(value: 7_999, goal: 8_000).percent, 99)
        XCTAssertEqual(GoalProgress(value: 8_000, goal: 8_000).percent, 100)
    }

    func testOverAchievingClampsFractionButNotRatio() {
        let progress = GoalProgress(value: 12_000, goal: 8_000)
        XCTAssertEqual(progress.fraction, 1)
        XCTAssertEqual(progress.ratio, 1.5)
        XCTAssertEqual(progress.remaining, 0)
        XCTAssertTrue(progress.isComplete)
    }

    func testZeroGoalIsNeverComplete() {
        let progress = GoalProgress(value: 100, goal: 0)
        XCTAssertFalse(progress.isComplete)
        XCTAssertEqual(progress.fraction, 0)
    }

    func testGoalClamping() {
        XCTAssertEqual(GoalLimits.clampSteps(8_240), 8_000)
        XCTAssertEqual(GoalLimits.clampSteps(8_260), 8_500)
        XCTAssertEqual(GoalLimits.clampSteps(10), 1_000)
        XCTAssertEqual(GoalLimits.clampSteps(999_999), 50_000)
        XCTAssertEqual(GoalLimits.clampWater(2_449), 2_400)
        XCTAssertEqual(GoalLimits.clampWater(50_000), 6_000)
    }

    func testGoalHistoryJudgesEachDayByItsOwnGoal() {
        var history = GoalHistory(fallback: 8_000)
        history.set(10_000, from: day(2026, 12, 1))
        history.set(9_000, from: day(2026, 12, 1)) // same-day change replaces
        XCTAssertEqual(history.goal(on: day(2026, 11, 30)), 8_000)
        XCTAssertEqual(history.goal(on: day(2026, 12, 1)), 9_000)
        XCTAssertEqual(history.goal(on: day(2027, 1, 1)), 9_000)
        XCTAssertEqual(history.changes.count, 1)
    }

    func testUnitConversionRoundTrips() {
        let ml = 500.0
        let ounces = VolumeUnit.fluidOunces.fromMillilitres(ml)
        XCTAssertEqual(ounces, 16.907, accuracy: 0.001)
        XCTAssertEqual(VolumeUnit.fluidOunces.toMillilitres(ounces), ml, accuracy: 0.0001)
        XCTAssertEqual(DistanceUnit.miles.fromMetres(1_609.344), 1, accuracy: 0.0001)
        XCTAssertEqual(VolumeUnit.fluidOunces.defaultServingsInMillilitres.first!, 6 * 29.5735295625, accuracy: 0.0001)
    }
}
