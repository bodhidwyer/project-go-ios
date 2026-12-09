import XCTest
import ProjectGoKit
@testable import ProjectGo

@MainActor
final class PlanStoreTests: XCTestCase {
    private func makeStore(file: RecordFile<WalkingPlanRecord> = .inMemory) -> PlanStore {
        PlanStore(file: file)
    }

    private func draft() -> (WalkingPlanDraft, WalkingPlanRequest) {
        let request = WalkingPlanRequest(targetDailySteps: 9_000, weeks: 4, availableMinutesPerDay: 30, pace: .steady, selfReportedDailySteps: 6_000)
        return (WalkingPlanner.makePlan(request, history: [:], today: DayKey(.now)), request)
    }

    func testStartingStoresTheDraftUnchanged() throws {
        let store = makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)

        let plan = try XCTUnwrap(store.current)
        XCTAssertEqual(plan.weeks, draft.weeks)
        XCTAssertEqual(plan.baseline, 6_000)
        XCTAssertEqual(plan.start, DayKey(.now))
        XCTAssertEqual(plan.status, .active)
    }

    func testStartingOnAnEarlierDayKeepsThatDay() throws {
        let store = makeStore()
        let (draft, request) = draft()
        let tenDaysAgo = DayKey(.now).adding(days: -10)
        store.start(draft, request: request, on: tenDaysAgo)
        XCTAssertEqual(try XCTUnwrap(store.current).start, tenDaysAgo)
    }

    func testStartingAgainEndsThePreviousPlan() throws {
        let store = makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)
        store.start(draft, request: request)

        XCTAssertEqual(store.plans.count, 2)
        XCTAssertEqual(store.past.count, 1)
        XCTAssertEqual(store.plans.filter { $0.status != .ended }.count, 1)
    }

    func testPauseAndResumeSameDayKeepsStart() throws {
        let store = makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)

        store.pause(try XCTUnwrap(store.current))
        let paused = try XCTUnwrap(store.current)
        XCTAssertEqual(paused.status, .paused)
        XCTAssertNotNil(paused.pausedOn)

        store.resume(paused)
        let resumed = try XCTUnwrap(store.current)
        XCTAssertEqual(resumed.status, .active)
        XCTAssertNil(resumed.pausedOn)
        XCTAssertEqual(resumed.start, DayKey(.now))
    }

    func testStepTargetFollowsOnlyARunningPlan() throws {
        let store = makeStore()
        let today = DayKey(.now)
        XCTAssertEqual(store.stepTarget(on: today, goal: 8_000), 8_000)

        let (draft, request) = draft()
        store.start(draft, request: request)
        // Screens keep this copy while the store changes underneath it.
        let plan = try XCTUnwrap(store.current)
        XCTAssertEqual(store.stepTarget(on: today, goal: 8_000), draft.weeks[0].dailyTarget)

        // A paused plan sets no target; the user's own goal applies again.
        store.pause(plan)
        XCTAssertNil(store.active)
        XCTAssertEqual(store.stepTarget(on: today, goal: 8_000), 8_000)

        store.resume(plan)
        XCTAssertEqual(store.stepTarget(on: today, goal: 8_000), draft.weeks[0].dailyTarget)

        store.end(plan)
        XCTAssertEqual(store.stepTarget(on: today, goal: 8_000), 8_000)
    }

    func testEndMovesPlanToPast() throws {
        let store = makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)
        store.end(try XCTUnwrap(store.current))

        XCTAssertNil(store.current)
        XCTAssertEqual(store.past.count, 1)
        XCTAssertNotNil(store.past.first?.endedAt)
    }

    func testPlansSurviveARelaunchNewestFirst() throws {
        let file = RecordFile<WalkingPlanRecord>(url: try temporaryFile("walking-plans.json"))
        let (draft, request) = draft()
        let first = makeStore(file: file)
        first.start(draft, request: request)
        first.start(draft, request: request)
        first.pause(try XCTUnwrap(first.current))

        let relaunched = makeStore(file: file)
        XCTAssertEqual(relaunched.plans.map(\.id), first.plans.map(\.id))
        XCTAssertEqual(relaunched.plans.map(\.status), [.paused, .ended])
        XCTAssertEqual(relaunched.current?.weeks, draft.weeks)
    }
}
