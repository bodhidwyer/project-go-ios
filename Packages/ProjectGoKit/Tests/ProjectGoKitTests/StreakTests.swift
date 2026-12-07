import XCTest
@testable import ProjectGoKit

final class StreakTests: XCTestCase {
    let calendar = londonCalendar()
    let today = day(2026, 12, 7)

    private func days(_ offsets: [Int]) -> Set<DayKey> {
        Set(offsets.map { today.adding(days: $0, calendar: calendar) })
    }

    func testStreakIncludingToday() {
        let summary = StreakCalculator.summarise(completedDays: days([-2, -1, 0]), today: today, calendar: calendar)
        XCTAssertEqual(summary.current, 3)
        XCTAssertFalse(summary.isAtRiskToday)
    }

    func testStreakStaysAliveUntilTodayEnds() {
        let summary = StreakCalculator.summarise(completedDays: days([-3, -2, -1]), today: today, calendar: calendar)
        XCTAssertEqual(summary.current, 3)
        XCTAssertTrue(summary.isAtRiskToday)
    }

    func testMissedDayBreaksTheStreak() {
        let summary = StreakCalculator.summarise(completedDays: days([-5, -4, -3, -1, 0]), today: today, calendar: calendar)
        XCTAssertEqual(summary.current, 2)
        XCTAssertEqual(summary.longest, 3)
        XCTAssertEqual(summary.history.map(\.length), [2, 3])
    }

    func testMissedYesterdayMeansNoCurrentStreak() {
        let summary = StreakCalculator.summarise(completedDays: days([-4, -3, -2]), today: today, calendar: calendar)
        XCTAssertEqual(summary.current, 0)
        XCTAssertEqual(summary.longest, 3)
    }

    func testStreakAcrossDaylightSavingChange() {
        let october = day(2026, 10, 26)
        let completed: Set<DayKey> = [day(2026, 10, 24), day(2026, 10, 25), october]
        XCTAssertEqual(StreakCalculator.summarise(completedDays: completed, today: october, calendar: calendar).current, 3)
    }

    func testStreakAcrossYearBoundary() {
        let completed: Set<DayKey> = [day(2026, 12, 30), day(2026, 12, 31), day(2027, 1, 1)]
        XCTAssertEqual(StreakCalculator.summarise(completedDays: completed, today: day(2027, 1, 1), calendar: calendar).current, 3)
    }

    func testFutureDaysAreIgnored() {
        let summary = StreakCalculator.summarise(completedDays: days([0, 1, 2]), today: today, calendar: calendar)
        XCTAssertEqual(summary.current, 1)
    }

    func testCompletedDaysUseTheGoalOfThatDay() {
        var goals = GoalHistory(fallback: 8_000)
        goals.set(12_000, from: today)
        let values: [DayKey: Double] = [today.adding(days: -1, calendar: calendar): 9_000, today: 9_000]
        let completed = StreakCalculator.completedDays(values: values, goals: goals)
        XCTAssertEqual(completed, [today.adding(days: -1, calendar: calendar)])
    }

    func testEmptyHistory() {
        let summary = StreakCalculator.summarise(completedDays: [], today: today, calendar: calendar)
        XCTAssertEqual(summary, StreakSummary(current: 0, longest: 0, isAtRiskToday: false, history: []))
    }
}
