import XCTest
@testable import ProjectGoKit

final class RecapTests: XCTestCase {
    private let calendar = londonCalendar()
    private let goals = GoalHistory(fallback: 8_000)
    private let water = GoalHistory(fallback: 2_000)

    func testWeekRecapHasSevenBucketsAndStreak() {
        let week = Period.containing(day(2026, 3, 11), kind: .week, calendar: calendar) // Mon 9 to Sun 15
        let steps: [DayKey: Double] = [
            day(2026, 3, 9): 9_000, day(2026, 3, 10): 8_500, day(2026, 3, 11): 8_000,
            day(2026, 3, 12): 3_000, day(2026, 3, 13): 12_000,
        ]
        let recap = Recap(period: week, steps: steps, water: [day(2026, 3, 9): 1_500, day(2026, 3, 10): 2_500],
                          stepGoals: goals, waterGoals: water, today: day(2026, 3, 13), calendar: calendar)
        XCTAssertEqual(recap.buckets.count, 7)
        XCTAssertEqual(recap.buckets.first?.start, day(2026, 3, 9))
        XCTAssertNil(recap.buckets.last?.value, "Future days have no value")
        XCTAssertEqual(recap.longestStreakInPeriod, 3)
        XCTAssertEqual(recap.steps.goalDays, 4)
        XCTAssertEqual(recap.waterAverage, 2_000)
        XCTAssertNil(recap.bestMonth)
    }

    func testYearRecapPicksBestMonthByDailyAverage() {
        let year = Period.containing(day(2026, 6, 1), kind: .year, calendar: calendar)
        var steps: [DayKey: Double] = [:]
        steps[day(2026, 1, 5)] = 20_000 // one big day, average 20k
        for d in 1...10 { steps[day(2026, 2, d)] = 9_000 } // more total, lower average
        let recap = Recap(period: year, steps: steps, water: [:], stepGoals: goals, waterGoals: water, today: day(2026, 12, 31), calendar: calendar)
        XCTAssertEqual(recap.buckets.count, 12)
        XCTAssertEqual(recap.bestMonth?.start, day(2026, 1, 1))
        XCTAssertNil(recap.buckets[5].value, "Months with no data stay empty, not zero")
        XCTAssertNil(recap.waterAverage)
        XCTAssertEqual(recap.longestStreakInPeriod, 10)
    }
}
