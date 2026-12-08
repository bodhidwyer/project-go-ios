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

    func testNextDayClearsScoresAndTheBrief() {
        let day = DayKey(year: 2026, month: 3, day: 10)
        var value = snapshot(day: day, streak: 4)
        value.sleepScore = 81
        value.recoveryScore = 70
        value.strainScore = 34
        value.brief = "Well recovered"
        let rolled = value.rolled(to: day.adding(days: 1, calendar: calendar), calendar: calendar)
        XCTAssertNil(rolled.sleepScore, "Last night's score must not show as tonight's")
        XCTAssertNil(rolled.recoveryScore)
        XCTAssertNil(rolled.strainScore)
        XCTAssertNil(rolled.brief)
    }

    func testSnapshotsWithoutScoresStillDecode() throws {
        // Nil scores are left out of the JSON, which is exactly what a
        // snapshot saved by an older build looks like.
        let data = try JSONEncoder().encode(snapshot(day: DayKey(year: 2026, month: 3, day: 10), streak: 2))
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("recoveryScore"))
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: data)
        XCTAssertEqual(decoded.streak, 2)
        XCTAssertNil(decoded.recoveryScore)
    }

    func testWatchSettingsOnlyTrustScoresForTheirDay() throws {
        let day = DayKey(year: 2026, month: 3, day: 10)
        var settings = WatchSettings(stepGoal: 9_000)
        settings.scoresDay = day
        settings.recoveryScore = 72
        XCTAssertTrue(settings.scoresAreFor(day))
        XCTAssertFalse(settings.scoresAreFor(day.adding(days: 1, calendar: calendar)))

        let old = try JSONEncoder().encode(WatchSettings(stepGoal: 9_000))
        let decoded = try JSONDecoder().decode(WatchSettings.self, from: old)
        XCTAssertEqual(decoded.stepGoal, 9_000)
        XCTAssertNil(decoded.scoresDay)
        XCTAssertFalse(decoded.scoresAreFor(day))
    }

    func testPendingWaterQueueDrainsOnce() {
        _ = SharedStore.takePendingWater()
        SharedStore.enqueueWater(millilitres: 250)
        SharedStore.enqueueWater(millilitres: 500)
        XCTAssertEqual(SharedStore.takePendingWater().map(\.millilitres), [250, 500])
        XCTAssertTrue(SharedStore.takePendingWater().isEmpty)
    }
}
