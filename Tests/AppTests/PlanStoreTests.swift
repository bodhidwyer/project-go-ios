import XCTest
import SwiftData
import ProjectGoKit
@testable import ProjectGo

@MainActor
final class PlanStoreTests: XCTestCase {
    private var container: ModelContainer?

    private func makeStore() throws -> PlanStore {
        let container = try ModelContainer(for: WalkingPlanRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        self.container = container
        return PlanStore(context: container.mainContext)
    }

    private func draft() -> (WalkingPlanDraft, WalkingPlanRequest) {
        let request = WalkingPlanRequest(targetDailySteps: 9_000, weeks: 4, availableMinutesPerDay: 30, pace: .steady, selfReportedDailySteps: 6_000)
        return (WalkingPlanner.makePlan(request, history: [:], today: DayKey(.now)), request)
    }

    func testStartingStoresTheDraftUnchanged() throws {
        let store = try makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)

        let plan = try XCTUnwrap(store.current)
        XCTAssertEqual(plan.weeks, draft.weeks)
        XCTAssertEqual(plan.baseline, 6_000)
        XCTAssertEqual(plan.start, DayKey(.now))
        XCTAssertEqual(plan.status, .active)
    }

    func testStartingAgainEndsThePreviousPlan() throws {
        let store = try makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)
        store.start(draft, request: request)

        XCTAssertEqual(store.plans.count, 2)
        XCTAssertEqual(store.past.count, 1)
        XCTAssertEqual(store.plans.filter { $0.status != .ended }.count, 1)
    }

    func testPauseAndResumeSameDayKeepsStart() throws {
        let store = try makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)
        let plan = try XCTUnwrap(store.current)

        store.pause(plan)
        XCTAssertEqual(plan.status, .paused)
        XCTAssertNotNil(plan.pausedOn)

        store.resume(plan)
        XCTAssertEqual(plan.status, .active)
        XCTAssertNil(plan.pausedOn)
        XCTAssertEqual(plan.start, DayKey(.now))
    }

    func testStepTargetFollowsOnlyARunningPlan() throws {
        let store = try makeStore()
        let today = DayKey(.now)
        XCTAssertEqual(store.stepTarget(on: today, goal: 8_000), 8_000)

        let (draft, request) = draft()
        store.start(draft, request: request)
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
        let store = try makeStore()
        let (draft, request) = draft()
        store.start(draft, request: request)
        store.end(try XCTUnwrap(store.current))

        XCTAssertNil(store.current)
        XCTAssertEqual(store.past.count, 1)
        XCTAssertNotNil(store.past.first?.endedAt)
    }
}
