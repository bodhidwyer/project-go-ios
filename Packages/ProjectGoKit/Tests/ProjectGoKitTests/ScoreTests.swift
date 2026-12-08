import XCTest
@testable import ProjectGoKit

final class SleepScoreTests: XCTestCase {
    private let calendar = londonCalendar()

    /// iPhone says "in bed" 22:30 to 07:00; the Watch has stages inside it.
    private func overlappingNight(bedHour: Int = 23) -> [SleepSegment] {
        func seg(_ d: Int, _ h: Int, _ m: Int, _ d2: Int, _ h2: Int, _ m2: Int, _ stage: SleepStage) -> SleepSegment {
            SleepSegment(start: date(2026, 3, d, h, m), end: date(2026, 3, d2, h2, m2), stage: stage)
        }
        return [
            seg(10, 22, 30, 11, 7, 0, .inBed),
            seg(10, bedHour, 0, 11, 1, 0, .core),
            seg(11, 1, 0, 11, 2, 0, .deep),
            seg(11, 2, 0, 11, 2, 30, .awake),
            seg(11, 2, 30, 11, 4, 0, .core),
            seg(11, 4, 0, 11, 5, 30, .rem),
            seg(11, 5, 30, 11, 6, 45, .core),
        ]
    }

    func testOverlappingSourcesFlattenToTheMostSpecificStage() throws {
        let night = try XCTUnwrap(SleepNight.build(from: overlappingNight(), wakingOn: day(2026, 3, 11), calendar: calendar))
        XCTAssertEqual(night.segments.map(\.stage), [.inBed, .core, .deep, .awake, .core, .rem, .core, .inBed])
        XCTAssertEqual(night.asleep, 7.25 * 3_600, accuracy: 1)
        XCTAssertEqual(night.awake, 30 * 60, accuracy: 1)
        XCTAssertEqual(night.bedtime, date(2026, 3, 10, 23, 0))
        XCTAssertEqual(night.wakeTime, date(2026, 3, 11, 6, 45))
        XCTAssertTrue(night.hasStages)
    }

    func testSleepBeforeNoonTheDayBeforeBelongsToAnotherNight() {
        let early = SleepSegment(start: date(2026, 3, 10, 9, 0), end: date(2026, 3, 10, 10, 0), stage: .asleep)
        XCTAssertNil(SleepNight.build(from: [early], wakingOn: day(2026, 3, 11), calendar: calendar))
    }

    func testScoreWeighsDurationEfficiencyAndStages() throws {
        let night = try XCTUnwrap(SleepNight.build(from: overlappingNight(), wakingOn: day(2026, 3, 11), calendar: calendar))
        let score = try XCTUnwrap(SleepScore(night: night, previousNights: [], calendar: calendar))
        XCTAssertEqual(score.value, 87)
        XCTAssertFalse(score.contributors.contains { $0.kind == .sleepConsistency }, "Needs three past nights")
    }

    func testIPhoneOnlyNightScoresWithoutStages() throws {
        let plain = [SleepSegment(start: date(2026, 3, 10, 23, 0), end: date(2026, 3, 11, 7, 0), stage: .asleep)]
        let night = try XCTUnwrap(SleepNight.build(from: plain, wakingOn: day(2026, 3, 11), calendar: calendar))
        let score = try XCTUnwrap(SleepScore(night: night, previousNights: [], calendar: calendar))
        XCTAssertEqual(score.value, 100)
        XCTAssertFalse(score.contributors.contains { $0.kind == .restorativeSleep })
    }

    func testConsistencyRewardsTheUsualBedtimeAcrossMidnight() throws {
        let previous = (8...10).compactMap { d -> SleepNight? in
            // Usual bedtime 23:30.
            let seg = SleepSegment(start: date(2026, 3, d - 1, 23, 30), end: date(2026, 3, d, 7, 0), stage: .asleep)
            return SleepNight.build(from: [seg], wakingOn: day(2026, 3, d), calendar: calendar)
        }
        XCTAssertEqual(previous.count, 3)
        let onTime = [SleepSegment(start: date(2026, 3, 10, 23, 30), end: date(2026, 3, 11, 7, 0), stage: .asleep)]
        let late = [SleepSegment(start: date(2026, 3, 11, 0, 15), end: date(2026, 3, 11, 7, 45), stage: .asleep)]
        let a = try XCTUnwrap(SleepScore(night: XCTUnwrap(SleepNight.build(from: onTime, wakingOn: day(2026, 3, 11), calendar: calendar)), previousNights: previous, calendar: calendar))
        let b = try XCTUnwrap(SleepScore(night: XCTUnwrap(SleepNight.build(from: late, wakingOn: day(2026, 3, 11), calendar: calendar)), previousNights: previous, calendar: calendar))
        XCTAssertEqual(a.contributors.first { $0.kind == .sleepConsistency }?.quality, 1)
        XCTAssertEqual(try XCTUnwrap(b.contributors.first { $0.kind == .sleepConsistency }?.quality), 0.5, accuracy: 0.001)
    }
}

final class RecoveryScoreTests: XCTestCase {
    private let hrv = [45.0, 50, 55, 48, 52, 50, 47, 53, 49, 51]
    private let rhr = [55.0, 56, 54, 55, 57, 53, 55, 56, 54, 55]

    func testATypicalMorningLandsNearTheLowSixties() {
        guard case .ready(let score) = RecoveryScore.evaluate(hrv: 50, restingHeartRate: 55, hrvBaseline: hrv, restingBaseline: rhr, sleepScore: nil) else {
            return XCTFail("Expected a score")
        }
        XCTAssertTrue((58...66).contains(score.value), "Got \(score.value)")
    }

    func testHighHRVAndLowRestingRateScoreHigh() {
        guard case .ready(let score) = RecoveryScore.evaluate(hrv: 62, restingHeartRate: 51, hrvBaseline: hrv, restingBaseline: rhr, sleepScore: 90) else {
            return XCTFail("Expected a score")
        }
        XCTAssertGreaterThan(score.value, 85)
        XCTAssertGreaterThan(score.hrvRatio ?? 0, 1.2)
    }

    func testPoorNightScoresLow() {
        guard case .ready(let score) = RecoveryScore.evaluate(hrv: 38, restingHeartRate: 60, hrvBaseline: hrv, restingBaseline: rhr, sleepScore: 40) else {
            return XCTFail("Expected a score")
        }
        XCTAssertLessThan(score.value, 20)
        XCTAssertEqual(score.restingDelta ?? 0, 5, accuracy: 0.01)
    }

    func testShortHistoryIsStillLearning() {
        XCTAssertEqual(RecoveryScore.evaluate(hrv: 50, restingHeartRate: 55, hrvBaseline: [50, 51, 49], restingBaseline: [55, 55, 56], sleepScore: nil), .learning(daysSoFar: 3))
        XCTAssertEqual(RecoveryScore.evaluate(hrv: nil, restingHeartRate: nil, hrvBaseline: hrv, restingBaseline: rhr, sleepScore: 80), .noData)
    }
}

final class StrainScoreTests: XCTestCase {
    private let calendar = londonCalendar()

    private func minutes(_ count: Int, bpm: Double, from start: Date) -> [HeartRatePoint] {
        (0..<count).map { HeartRatePoint(date: start.addingTimeInterval(Double($0) * 60), bpm: bpm) }
    }

    func testHalfHourAtSeventyPercentReserve() throws {
        let points = minutes(30, bpm: 152, from: date(2026, 3, 11, 7, 0))
        let strain = try XCTUnwrap(StrainScore(points: points, restingHeartRate: 60, maxHeartRate: 190, calendar: calendar))
        XCTAssertEqual(strain.trimp, 52.875, accuracy: 0.01)
        XCTAssertEqual(strain.value, 36)
        XCTAssertEqual(strain.zoneMinutes[3], 30, accuracy: 0.001)
        XCTAssertEqual(strain.hourly[date(2026, 3, 11, 7, 0)] ?? 0, 52.875, accuracy: 0.01)
    }

    func testRestingHeartRateAddsNothing() throws {
        let points = minutes(600, bpm: 70, from: date(2026, 3, 11, 8, 0))
        XCTAssertEqual(try XCTUnwrap(StrainScore(points: points, restingHeartRate: 60, maxHeartRate: 190)).value, 0)
    }

    func testLongGapsAreCappedNotFilled() throws {
        let points = [HeartRatePoint(date: date(2026, 3, 11, 7, 0), bpm: 152), HeartRatePoint(date: date(2026, 3, 11, 9, 0), bpm: 70)]
        let strain = try XCTUnwrap(StrainScore(points: points, restingHeartRate: 60, maxHeartRate: 190))
        XCTAssertEqual(strain.trimp, 17.625, accuracy: 0.01)
    }

    func testScoreNeverPassesOneHundred() {
        XCTAssertEqual(StrainScore.score(forTRIMP: 10_000), 100)
        XCTAssertEqual(StrainScore.estimatedMaxHeartRate(age: 30), 187)
        XCTAssertNil(StrainScore(points: [], restingHeartRate: 60, maxHeartRate: 190))
    }
}

final class DailyBriefTests: XCTestCase {
    func testBriefFollowsRecoveryAndStrain() {
        XCTAssertEqual(DailyBrief.make(recovery: 80, strain: 20, hasRecoveryData: true), .push)
        XCTAssertEqual(DailyBrief.make(recovery: 50, strain: nil, hasRecoveryData: true), .steady)
        XCTAssertEqual(DailyBrief.make(recovery: 20, strain: 10, hasRecoveryData: true), .easy)
        XCTAssertEqual(DailyBrief.make(recovery: 20, strain: 70, hasRecoveryData: true), .enoughForToday)
        XCTAssertEqual(DailyBrief.make(recovery: nil, strain: nil, hasRecoveryData: true), .learning)
        XCTAssertEqual(DailyBrief.make(recovery: nil, strain: nil, hasRecoveryData: false), .stepsOnly)
    }
}
