import XCTest
@testable import ProjectGoKit

final class PlannerTests: XCTestCase {
    let calendar = londonCalendar()
    let today = day(2026, 12, 7)

    private func history(_ steps: Double, days: Int) -> [DayKey: Double] {
        var values: [DayKey: Double] = [:]
        for offset in 1...days { values[today.adding(days: -offset, calendar: calendar)] = steps }
        return values
    }

    func testBaselineUsesMedianOfRecentDays() {
        var values = history(5_000, days: 14)
        values[today.adding(days: -1, calendar: calendar)] = 40_000 // one huge hike
        let baseline = WalkingPlanner.baseline(from: values, today: today, calendar: calendar)
        XCTAssertEqual(baseline?.0, 5_000)
    }

    func testTooLittleHistoryFallsBackToSelfReport() {
        let request = WalkingPlanRequest(targetDailySteps: 8_000, weeks: 6, availableMinutesPerDay: 45, pace: .steady, selfReportedDailySteps: 3_000)
        let plan = WalkingPlanner.makePlan(request, history: history(5_000, days: 3), today: today, calendar: calendar)
        XCTAssertEqual(plan.baseline, 3_000)
        XCTAssertEqual(plan.baselineSource, .selfReported)
    }

    func testWeeklyIncreaseIsGentle() {
        let request = WalkingPlanRequest(targetDailySteps: 12_000, weeks: 8, availableMinutesPerDay: 90, pace: .steady)
        let plan = WalkingPlanner.makePlan(request, history: history(6_000, days: 14), today: today, calendar: calendar)
        var previous = plan.baseline
        for week in plan.weeks {
            let allowed = max(WalkingPlanner.minWeeklyIncrease, Int(Double(previous) * WalkingPlanner.maxWeeklyIncreaseRatio)) + 100 // rounding slack
            XCTAssertLessThanOrEqual(week.dailyTarget - previous, allowed)
            XCTAssertGreaterThanOrEqual(week.dailyTarget, previous)
            previous = week.dailyTarget
        }
    }

    func testUnreachableTargetIsReducedAndFlagged() {
        let request = WalkingPlanRequest(targetDailySteps: 20_000, weeks: 2, availableMinutesPerDay: 30, pace: .easy)
        let plan = WalkingPlanner.makePlan(request, history: history(4_000, days: 14), today: today, calendar: calendar)
        XCTAssertTrue(plan.wasTargetReduced)
        XCTAssertLessThan(plan.achievableTarget, 20_000)
        XCTAssertLessThanOrEqual(plan.achievableTarget, 4_000 + 30 * 90 + 100)
    }

    func testPlanNeverAsksForLessThanCurrentLevel() {
        let request = WalkingPlanRequest(targetDailySteps: 5_000, weeks: 4, availableMinutesPerDay: 30, pace: .steady)
        let plan = WalkingPlanner.makePlan(request, history: history(9_000, days: 14), today: today, calendar: calendar)
        XCTAssertTrue(plan.weeks.allSatisfy { $0.dailyTarget >= 9_000 })
    }

    func testTargetBelowCurrentLevelIsNotAPlan() {
        let below = WalkingPlanRequest(targetDailySteps: 8_000, weeks: 6, availableMinutesPerDay: 30, pace: .steady)
        XCTAssertFalse(WalkingPlanner.makePlan(below, history: history(9_000, days: 14), today: today, calendar: calendar).raisesTheBar)
        let above = WalkingPlanRequest(targetDailySteps: 11_000, weeks: 6, availableMinutesPerDay: 30, pace: .steady)
        XCTAssertTrue(WalkingPlanner.makePlan(above, history: history(9_000, days: 14), today: today, calendar: calendar).raisesTheBar)
    }

    func testSuggestedTargetIsAClearStepUp() {
        XCTAssertEqual(WalkingPlanner.suggestedTarget(baseline: 4_000), 5_500) // +1,500 beats +20% here
        XCTAssertEqual(WalkingPlanner.suggestedTarget(baseline: 12_024), 14_500) // +20%, rounded up to 500
        XCTAssertEqual(WalkingPlanner.suggestedTarget(baseline: 49_000), GoalLimits.steps.upperBound)
    }

    func testInputsAreClamped() {
        let request = WalkingPlanRequest(targetDailySteps: 10_000, weeks: 99, availableMinutesPerDay: 1, pace: .brisk)
        let plan = WalkingPlanner.makePlan(request, history: [:], today: today, calendar: calendar)
        XCTAssertEqual(plan.weeks.count, WalkingPlanRequest.weekRange.upperBound)
        XCTAssertEqual(plan.baselineSource, .defaultEstimate)
    }

    func testAdherenceCountsOnlyFinishedDays() {
        let start = today.adding(days: -10, calendar: calendar)
        let weeks = [WalkingPlanWeek(index: 0, dailyTarget: 5_000, extraMinutes: 5), WalkingPlanWeek(index: 1, dailyTarget: 6_000, extraMinutes: 15)]
        var steps: [DayKey: Double] = [:]
        for offset in 0..<10 { steps[start.adding(days: offset, calendar: calendar)] = offset < 7 ? 5_500 : 5_500 }
        steps[today] = 50_000 // today is still in progress and must not count
        let adherence = PlanAdherence(start: start, weeks: weeks, steps: steps, today: today, calendar: calendar)
        XCTAssertEqual(adherence.daysElapsed, 10)
        XCTAssertEqual(adherence.daysOnTarget, 7)
    }
}
