import XCTest
@testable import ProjectGoKit

final class AchievementTests: XCTestCase {
    let calendar = londonCalendar()

    private func record(_ d: DayKey, steps: Double?, water: Double = 0) -> DayRecord {
        DayRecord(day: d, steps: steps, stepGoal: 8_000, waterMillilitres: water, waterGoal: 2_000)
    }

    func testFirstGoalUnlocksOnTheRightDay() {
        let records = [
            record(day(2026, 12, 1), steps: 5_000),
            record(day(2026, 12, 2), steps: 8_000),
            record(day(2026, 12, 3), steps: 11_000),
        ]
        let unlocks = AchievementEvaluator.unlocks(records: records.shuffled(), calendar: calendar)
        XCTAssertEqual(unlocks["steps.first-goal"], day(2026, 12, 2))
        XCTAssertEqual(unlocks["steps.10k-day"], day(2026, 12, 3))
        XCTAssertNil(unlocks["streak.7"])
    }

    func testSevenDayStreakRequiresConsecutiveDays() {
        var records = (0..<6).map { record(day(2026, 12, 1).adding(days: $0, calendar: calendar), steps: 9_000) }
        // Gap on the 7th, then one more goal day: still not seven in a row.
        records.append(record(day(2026, 12, 8), steps: 9_000))
        XCTAssertNil(AchievementEvaluator.unlocks(records: records, calendar: calendar)["streak.7"])
        records.append(record(day(2026, 12, 7), steps: 9_000))
        XCTAssertEqual(AchievementEvaluator.unlocks(records: records, calendar: calendar)["streak.7"], day(2026, 12, 7))
    }

    func testMissingStepDataNeverCountsAsAGoalDay() {
        let records = [record(day(2026, 12, 1), steps: nil, water: 2_500)]
        let unlocks = AchievementEvaluator.unlocks(records: records, calendar: calendar)
        XCTAssertNil(unlocks["steps.first-goal"])
        XCTAssertEqual(unlocks["water.first-goal"], day(2026, 12, 1))
    }

    func testPlanEventsOnlyUnlockPlanAchievements() {
        let unlocks = AchievementEvaluator.unlocks(records: [], planEvents: ["plan.completed": day(2026, 12, 1), "steps.20k-day": day(2026, 12, 1)], calendar: calendar)
        XCTAssertEqual(unlocks["plan.completed"], day(2026, 12, 1))
        XCTAssertNil(unlocks["steps.20k-day"])
    }

    func testCatalogueIdsAreUnique() {
        XCTAssertEqual(Set(AchievementCatalogue.all.map(\.id)).count, AchievementCatalogue.all.count)
    }
}
