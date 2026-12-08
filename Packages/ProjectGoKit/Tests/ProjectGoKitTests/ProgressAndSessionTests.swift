import XCTest
@testable import ProjectGoKit

final class ActivitySessionTests: XCTestCase {
    private func minutes(_ count: Int, bpm: Double, from start: Date) -> [HeartRatePoint] {
        (0..<count).map { HeartRatePoint(date: start.addingTimeInterval(Double($0) * 60), bpm: bpm) }
    }

    func testFindsAWalkAndARunButNotAShortBurst() {
        let walk = minutes(30, bpm: 120, from: date(2026, 3, 11, 8, 0))
        let burst = minutes(5, bpm: 140, from: date(2026, 3, 11, 12, 0))
        let run = minutes(25, bpm: 160, from: date(2026, 3, 11, 17, 30))
        let rest = minutes(60, bpm: 65, from: date(2026, 3, 11, 9, 0))
        let sessions = ActivitySessions.detect(points: walk + burst + run + rest, restingHeartRate: 55, maxHeartRate: 190)
        XCTAssertEqual(sessions.count, 2)
        XCTAssertEqual(sessions[0].start, date(2026, 3, 11, 8, 0))
        XCTAssertEqual(sessions[0].duration, 30 * 60, accuracy: 1)
        XCTAssertEqual(sessions[0].averageBPM, 120, accuracy: 0.01)
        XCTAssertEqual(sessions[1].peakBPM, 160)
        XCTAssertEqual(sessions[1].intensity(restingHeartRate: 55, maxHeartRate: 190), .hard)
        // 120 bpm is 48% of heart rate reserve here: a brisk, moderate walk.
        XCTAssertEqual(sessions[0].intensity(restingHeartRate: 55, maxHeartRate: 190), .moderate)
    }

    func testASessionThatSagsBelowFortyPercentReadsAsLight() {
        let session = ActivitySession(start: date(2026, 3, 11, 8, 0), end: date(2026, 3, 11, 8, 30), averageBPM: 100, peakBPM: 112, trimp: 5)
        // (100 - 55) / 135 = 33% of reserve.
        XCTAssertEqual(session.intensity(restingHeartRate: 55, maxHeartRate: 190), .light)
    }

    func testShortDipsDoNotSplitASession() {
        let first = minutes(10, bpm: 130, from: date(2026, 3, 11, 7, 0))
        let dip = minutes(2, bpm: 80, from: date(2026, 3, 11, 7, 10))
        let second = minutes(10, bpm: 130, from: date(2026, 3, 11, 7, 12))
        let sessions = ActivitySessions.detect(points: first + dip + second, restingHeartRate: 55, maxHeartRate: 190)
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].duration, 22 * 60, accuracy: 1)
    }

    func testSparsePassiveReadingsMakeNoSessions() {
        let passive = (0..<50).map { HeartRatePoint(date: date(2026, 3, 11, 9, 0).addingTimeInterval(Double($0) * 300), bpm: 70) }
        XCTAssertTrue(ActivitySessions.detect(points: passive, restingHeartRate: 55, maxHeartRate: 190).isEmpty)
        XCTAssertTrue(ActivitySessions.detect(points: [], restingHeartRate: 55, maxHeartRate: 190).isEmpty)
    }
}

final class DayProgressTests: XCTestCase {
    private let calendar = londonCalendar()

    func testCumulativeRunsThroughTheDayAndFindsTheGoalHour() {
        let hourly: [Date: Double] = [
            date(2026, 3, 11, 8, 0): 2_000,
            date(2026, 3, 11, 12, 0): 3_000,
            date(2026, 3, 11, 18, 0): 4_000,
            date(2026, 3, 12, 8, 0): 9_999, // next day, ignored
        ]
        let points = DayProgress.cumulative(hourly: hourly, day: day(2026, 3, 11), calendar: calendar)
        XCTAssertEqual(points.map(\.total), [0, 2_000, 5_000, 9_000])
        XCTAssertEqual(points[1].date, date(2026, 3, 11, 9, 0))
        XCTAssertEqual(DayProgress.goalReached(hourly: hourly, goal: 8_000, day: day(2026, 3, 11), calendar: calendar), date(2026, 3, 11, 19, 0))
        XCTAssertNil(DayProgress.goalReached(hourly: hourly, goal: 10_000, day: day(2026, 3, 11), calendar: calendar))
    }

    func testPaceRisesEvenlyAcrossWakingHours() {
        let d = day(2026, 3, 11)
        XCTAssertEqual(DayProgress.pace(at: date(2026, 3, 11, 6, 0), goal: 8_000, hours: 7...21, day: d, calendar: calendar), 0)
        XCTAssertEqual(DayProgress.pace(at: date(2026, 3, 11, 14, 0), goal: 8_000, hours: 7...21, day: d, calendar: calendar), 4_000, accuracy: 0.01)
        XCTAssertEqual(DayProgress.pace(at: date(2026, 3, 11, 23, 0), goal: 8_000, hours: 7...21, day: d, calendar: calendar), 8_000)
    }
}
