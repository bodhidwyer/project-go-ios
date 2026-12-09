import XCTest
import ProjectGoKit
@testable import ProjectGo

/// Test double for Apple Health. Records calls so tests can assert we never
/// write duplicates and that deletes reach Health.
actor FakeHealth: HealthDataProviding {
    private(set) var saved: [UUID: Double] = [:]
    private(set) var saveCalls = 0
    private(set) var deleted: [UUID] = []
    var external: [HydrationEntry] = []
    var failSaves = false

    func setFailSaves(_ value: Bool) { failSaves = value }
    func setExternal(_ entries: [HydrationEntry]) { external = entries }

    func access() async -> HealthAccess { .requested }
    func requestAccess() async throws {}
    func dailyTotals(_ metric: ActivityMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double] { [:] }
    func hourlySteps(on day: DayKey, calendar: Calendar) async throws -> [Date: Double] { [:] }
    func externalWater(in interval: DateInterval) async throws -> [HydrationEntry] { external }
    func sleepSegments(in interval: DateInterval) async throws -> [SleepSegment] { [] }
    func dailyAverages(_ metric: HeartMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double] { [:] }
    func minuteHeartRate(in interval: DateInterval, calendar: Calendar) async throws -> [HeartRatePoint] { [] }
    func age() async -> Int? { nil }

    func saveWater(_ entry: HydrationEntry) async throws -> UUID {
        saveCalls += 1
        if failSaves { throw URLError(.notConnectedToInternet) }
        saved[entry.id] = entry.millilitres // keyed by entry id, like a sync identifier
        return UUID()
    }

    func deleteWater(entryID: UUID) async throws {
        deleted.append(entryID)
        saved[entryID] = nil
    }
}

@MainActor
final class HydrationStoreTests: XCTestCase {
    private func makeStore(_ health: FakeHealth, file: RecordFile<WaterRecord> = .inMemory) -> HydrationStore {
        HydrationStore(file: file, health: health)
    }

    /// Lets the fire-and-forget Health mirroring tasks finish.
    private func drain() async {
        for _ in 0..<10 { await Task.yield() }
        try? await Task.sleep(for: .milliseconds(50))
    }

    func testLoggingPersistsAndMirrorsOnce() async throws {
        let health = FakeHealth()
        let store = makeStore(health)
        store.log(millilitres: 250)
        await drain()
        XCTAssertEqual(store.total(on: DayKey(.now)), 250)
        let saved = await health.saved
        XCTAssertEqual(Array(saved.values), [250])
        XCTAssertEqual(store.records.count, 1)
        XCTAssertTrue(store.records[0].isSyncedToHealth)
    }

    func testEditReplacesInsteadOfDuplicating() async throws {
        let health = FakeHealth()
        let store = makeStore(health)
        store.log(millilitres: 250)
        let id = try XCTUnwrap(store.entries(on: DayKey(.now)).first?.id)
        store.edit(id, millilitres: 500)
        await drain()
        let saved = await health.saved
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved[id], 500)
    }

    func testDeleteRemovesFromHealthAndUndoRestores() async throws {
        let health = FakeHealth()
        let store = makeStore(health)
        store.log(millilitres: 300)
        let id = try XCTUnwrap(store.entries(on: DayKey(.now)).first?.id)
        store.delete(id)
        await drain()
        let deleted = await health.deleted
        XCTAssertEqual(deleted, [id])
        store.undo()
        XCTAssertEqual(store.total(on: DayKey(.now)), 300)
    }

    func testFailedHealthWriteKeepsLocalEntryAndRetries() async throws {
        let health = FakeHealth()
        await health.setFailSaves(true)
        let store = makeStore(health)
        store.log(millilitres: 200)
        await drain()
        XCTAssertEqual(store.total(on: DayKey(.now)), 200)
        XCTAssertFalse(store.records[0].isSyncedToHealth)

        await health.setFailSaves(false)
        await store.syncPendingToHealth()
        XCTAssertTrue(store.records[0].isSyncedToHealth)
    }

    func testRejectsInvalidAmountWithMessage() {
        let store = makeStore(FakeHealth())
        store.log(millilitres: 9_000)
        XCTAssertEqual(store.total(on: DayKey(.now)), 0)
        XCTAssertNotNil(store.lastError)
    }

    func testRepeatedImportsDoNotDuplicate() async throws {
        let health = FakeHealth()
        let sample = UUID()
        await health.setExternal([HydrationEntry(id: sample, date: .now, millilitres: 330, source: .health, healthSampleID: sample)])
        let store = makeStore(health)
        await store.importFromHealth()
        await store.importFromHealth()
        XCTAssertEqual(store.total(on: DayKey(.now)), 330)
    }

    func testEntriesAndSyncStateSurviveARelaunch() async throws {
        let file = RecordFile<WaterRecord>(url: try temporaryFile("water.json"))
        let health = FakeHealth()
        let first = makeStore(health, file: file)
        first.log(millilitres: 250)
        first.log(millilitres: 400)
        let removed = try XCTUnwrap(first.entries(on: DayKey(.now)).first { $0.millilitres == 400 }?.id)
        first.delete(removed)
        await drain()

        let relaunched = makeStore(health, file: file)
        XCTAssertEqual(relaunched.total(on: DayKey(.now)), 250)
        XCTAssertEqual(relaunched.records.count, 1)
        XCTAssertTrue(relaunched.records[0].isSyncedToHealth)
    }
}

@MainActor
final class FormattingTests: XCTestCase {
    func testVolumeFormatting() {
        XCTAssertEqual(VolumeFormat.short(250, .millilitres), "250 ml")
        XCTAssertEqual(VolumeFormat.short(2_500, .millilitres), "2.5 L")
        XCTAssertEqual(VolumeFormat.short(VolumeUnit.millilitresPerFluidOunce * 8, .fluidOunces), "8 fl oz")
    }

    func testWaterReminderHours() {
        var settings = ReminderSettings()
        settings.waterWindowStartHour = 9
        settings.waterWindowEndHour = 20
        settings.waterIntervalHours = 3
        XCTAssertEqual(ReminderScheduler.waterHours(settings), [9, 12, 15, 18])
        settings.waterIntervalHours = 0
        XCTAssertEqual(ReminderScheduler.waterHours(settings).count, 12)
    }
}

@MainActor
final class StreakReminderTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar
    }

    private func date(_ d: Int, _ h: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: d, hour: h))!
    }

    func testSkipsTodayWhenGoalIsMet() {
        let dates = ReminderScheduler.streakDates(hour: 19, goalMetToday: true, now: date(10, 14), calendar: calendar)
        XCTAssertEqual(dates.count, 6)
        XCTAssertEqual(dates.first, date(11, 19))
    }

    func testIncludesTodayWhenGoalIsOpen() {
        let dates = ReminderScheduler.streakDates(hour: 19, goalMetToday: false, now: date(10, 14), calendar: calendar)
        XCTAssertEqual(dates.count, 7)
        XCTAssertEqual(dates.first, date(10, 19))
    }

    func testSkipsTodayOnceTheHourHasPassed() {
        let dates = ReminderScheduler.streakDates(hour: 19, goalMetToday: false, now: date(10, 20), calendar: calendar)
        XCTAssertEqual(dates.first, date(11, 19))
    }
}
