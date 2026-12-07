import XCTest
import ProjectGoKit
@testable import ProjectGo

final class WidgetSnapshotTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func snapshot(day: DayKey, streak: Int) -> WidgetSnapshot {
        var value = WidgetSnapshot.placeholder
        value.day = day
        value.steps = 9_100
        value.waterMillilitres = 1_750
        value.streak = streak
        value.streakAtRisk = false
        value.planTarget = 8_500
        return value
    }

    func testSameDayIsUnchanged() {
        let day = DayKey(year: 2026, month: 3, day: 10)
        let original = snapshot(day: day, streak: 4)
        XCTAssertEqual(original.rolled(to: day, calendar: calendar), original)
    }

    func testNextDayClearsTotalsAndPutsStreakAtRisk() {
        let day = DayKey(year: 2026, month: 3, day: 10)
        let rolled = snapshot(day: day, streak: 4).rolled(to: day.adding(days: 1, calendar: calendar), calendar: calendar)
        XCTAssertNil(rolled.steps, "Yesterday's steps must not show as today's")
        XCTAssertEqual(rolled.waterMillilitres, 0)
        XCTAssertNil(rolled.planTarget)
        XCTAssertEqual(rolled.streak, 4)
        XCTAssertTrue(rolled.streakAtRisk)
    }

    func testOlderSnapshotDropsStreak() {
        let day = DayKey(year: 2026, month: 3, day: 10)
        let rolled = snapshot(day: day, streak: 4).rolled(to: day.adding(days: 3, calendar: calendar), calendar: calendar)
        XCTAssertEqual(rolled.streak, 0)
        XCTAssertFalse(rolled.streakAtRisk)
    }

    func testPendingWaterQueueDrainsOnce() {
        _ = SharedStore.takePendingWater()
        SharedStore.enqueueWater(millilitres: 250)
        SharedStore.enqueueWater(millilitres: 500)
        XCTAssertEqual(SharedStore.takePendingWater().map(\.millilitres), [250, 500])
        XCTAssertTrue(SharedStore.takePendingWater().isEmpty)
    }
}
