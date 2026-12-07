import XCTest
@testable import ProjectGoKit

final class PlanScheduleTests: XCTestCase {
    let calendar = londonCalendar()
    let start = day(2026, 11, 2)
    let weeks = [
        WalkingPlanWeek(index: 0, dailyTarget: 5_000, extraMinutes: 5),
        WalkingPlanWeek(index: 1, dailyTarget: 5_500, extraMinutes: 10),
    ]

    func testTargetsByWeek() {
        let schedule = PlanSchedule(start: start, weeks: weeks)
        XCTAssertEqual(schedule.target(on: start, calendar: calendar), 5_000)
        XCTAssertEqual(schedule.target(on: start.adding(days: 7, calendar: calendar), calendar: calendar), 5_500)
        XCTAssertNil(schedule.target(on: start.adding(days: 14, calendar: calendar), calendar: calendar))
        XCTAssertNil(schedule.target(on: start.adding(days: -1, calendar: calendar), calendar: calendar))
        XCTAssertEqual(schedule.lastDay(calendar: calendar), day(2026, 11, 15))
    }

    func testFirstFullWeekMilestone() {
        let schedule = PlanSchedule(start: start, weeks: weeks)
        var steps: [DayKey: Double] = [:]
        for offset in 0..<7 { steps[start.adding(days: offset, calendar: calendar)] = 6_000 }
        let today = start.adding(days: 8, calendar: calendar)
        let milestones = schedule.milestones(steps: steps, today: today, calendar: calendar)
        XCTAssertEqual(milestones["plan.first-week"], day(2026, 11, 8))
        XCTAssertNil(milestones["plan.completed"])
    }

    func testWeekInProgressDoesNotCount() {
        let schedule = PlanSchedule(start: start, weeks: weeks)
        var steps: [DayKey: Double] = [:]
        for offset in 0..<7 { steps[start.adding(days: offset, calendar: calendar)] = 6_000 }
        // Today is the last day of week one: not finished yet.
        XCTAssertTrue(schedule.milestones(steps: steps, today: day(2026, 11, 8), calendar: calendar).isEmpty)
    }

    func testCompletionNeedsEightyPercent() {
        let schedule = PlanSchedule(start: start, weeks: weeks)
        var steps: [DayKey: Double] = [:]
        for offset in 0..<14 { steps[start.adding(days: offset, calendar: calendar)] = offset < 11 ? 6_000 : 0 }
        let today = day(2026, 11, 20)
        XCTAssertNil(schedule.milestones(steps: steps, today: today, calendar: calendar)["plan.completed"]) // 11/14 = 78.6%
        steps[day(2026, 11, 13)] = 6_000
        XCTAssertEqual(schedule.milestones(steps: steps, today: today, calendar: calendar)["plan.completed"], day(2026, 11, 15))
    }
}
