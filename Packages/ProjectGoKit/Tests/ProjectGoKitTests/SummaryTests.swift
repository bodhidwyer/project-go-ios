import XCTest
@testable import ProjectGoKit

final class SummaryTests: XCTestCase {
    let calendar = londonCalendar()
    let goals = GoalHistory(fallback: 8_000)

    func testWeeklySummaryIgnoresMissingDays() {
        let week = Period.containing(day(2026, 12, 7), kind: .week, calendar: calendar)
        let values: [DayKey: Double] = [
            day(2026, 12, 7): 10_000,
            day(2026, 12, 8): 4_000,
            day(2026, 12, 10): 8_000,
        ]
        let summary = PeriodSummary(period: week, values: values, goals: goals, today: day(2026, 12, 13), calendar: calendar)
        XCTAssertEqual(summary.total, 22_000)
        XCTAssertEqual(summary.recordedDays, 3)
        XCTAssertEqual(summary.elapsedDays, 7)
        XCTAssertEqual(summary.average, 22_000 / 3)
        XCTAssertEqual(summary.best?.day, day(2026, 12, 7))
        XCTAssertEqual(summary.lowest?.value, 4_000)
        XCTAssertEqual(summary.goalDays, 2)
        XCTAssertTrue(summary.hasEnoughData)
    }

    func testCurrentWeekOnlyCountsDaysSoFar() {
        let week = Period.containing(day(2026, 12, 9), kind: .week, calendar: calendar)
        let values: [DayKey: Double] = [day(2026, 12, 7): 5_000, day(2026, 12, 12): 99_999]
        let summary = PeriodSummary(period: week, values: values, goals: goals, today: day(2026, 12, 9), calendar: calendar)
        XCTAssertEqual(summary.total, 5_000)
        XCTAssertEqual(summary.elapsedDays, 3)
    }

    func testNotEnoughDataMeansNoComparison() {
        let thisWeek = Period.containing(day(2026, 12, 7), kind: .week, calendar: calendar)
        let lastWeek = thisWeek.previous(calendar: calendar)
        let values: [DayKey: Double] = [
            day(2026, 11, 30): 5_000, day(2026, 12, 1): 5_000, day(2026, 12, 2): 5_000,
            day(2026, 12, 7): 9_000,
        ]
        let today = day(2026, 12, 7)
        let now = PeriodSummary(period: thisWeek, values: values, goals: goals, today: today, calendar: calendar)
        let before = PeriodSummary(period: lastWeek, values: values, goals: goals, today: today, calendar: calendar)
        XCTAssertFalse(now.hasEnoughData)
        XCTAssertNil(now.change(comparedTo: before))
    }

    func testComparisonWithEnoughData() {
        let thisWeek = Period.containing(day(2026, 12, 7), kind: .week, calendar: calendar)
        let lastWeek = thisWeek.previous(calendar: calendar)
        var values: [DayKey: Double] = [:]
        for d in lastWeek.days.days(calendar: calendar) { values[d] = 5_000 }
        for d in thisWeek.days.days(calendar: calendar) { values[d] = 6_000 }
        let today = day(2026, 12, 13)
        let now = PeriodSummary(period: thisWeek, values: values, goals: goals, today: today, calendar: calendar)
        let before = PeriodSummary(period: lastWeek, values: values, goals: goals, today: today, calendar: calendar)
        XCTAssertEqual(now.change(comparedTo: before)!, 0.2, accuracy: 0.0001)
    }

    func testFuturePeriodIsEmpty() {
        let next = Period.containing(day(2027, 1, 5), kind: .month, calendar: calendar)
        let summary = PeriodSummary(period: next, values: [:], goals: goals, today: day(2026, 12, 7), calendar: calendar)
        XCTAssertEqual(summary.elapsedDays, 0)
        XCTAssertNil(summary.average)
    }

    func testYearNeedsThirtyDays() {
        let year = Period.containing(day(2026, 6, 1), kind: .year, calendar: calendar)
        var values: [DayKey: Double] = [:]
        for offset in 0..<29 { values[day(2026, 6, 1).adding(days: offset, calendar: calendar)] = 7_000 }
        XCTAssertFalse(PeriodSummary(period: year, values: values, goals: goals, today: day(2026, 12, 7), calendar: calendar).hasEnoughData)
        values[day(2026, 7, 15)] = 7_000
        XCTAssertTrue(PeriodSummary(period: year, values: values, goals: goals, today: day(2026, 12, 7), calendar: calendar).hasEnoughData)
    }

    func testPersonalRecords() {
        let values: [DayKey: Double] = [
            day(2026, 11, 30): 12_000, day(2026, 12, 1): 3_000,
            day(2026, 12, 7): 14_000, day(2026, 12, 8): 2_000,
        ]
        let records = PersonalRecords(values: values, calendar: calendar)
        XCTAssertEqual(records.bestDay?.day, day(2026, 12, 7))
        XCTAssertEqual(records.bestWeekTotal, 16_000)
        XCTAssertEqual(records.bestWeekStart, day(2026, 12, 7))
    }
}
