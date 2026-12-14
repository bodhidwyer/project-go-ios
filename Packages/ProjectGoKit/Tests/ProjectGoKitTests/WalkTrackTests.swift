import XCTest
@testable import ProjectGoKit

final class WalkTrackTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_797_000_000)
    /// Metres per degree of latitude, near enough for building test routes.
    let metresPerDegree = 111_195.0

    /// A fix `metres` north of the start, `seconds` into the walk.
    func fix(_ metres: Double, at seconds: TimeInterval, accuracy: Double = 5) -> RouteSample {
        RouteSample(latitude: 51.5 + metres / metresPerDegree, longitude: -0.12, horizontalAccuracy: accuracy, timestamp: start.addingTimeInterval(seconds))
    }

    func testHaversineMatchesAKnownDistance() {
        // One degree of latitude is about 111.2 km.
        let a = RouteSample(latitude: 0, longitude: 0, horizontalAccuracy: 5, timestamp: start)
        let b = RouteSample(latitude: 1, longitude: 0, horizontalAccuracy: 5, timestamp: start)
        XCTAssertEqual(WalkTrack.metres(from: a, to: b), 111_195, accuracy: 50)
    }

    func testCountsSteadyWalkingAndDropsBadFixes() {
        var track = WalkTrack(unit: .kilometres)
        track.add(fix(0, at: 0), elapsed: 0)
        track.add(fix(14, at: 10), elapsed: 10)
        // Poor accuracy, invalid accuracy and drift are all ignored.
        track.add(fix(28, at: 20, accuracy: 60), elapsed: 20)
        track.add(fix(28, at: 20, accuracy: -1), elapsed: 20)
        track.add(fix(15, at: 21), elapsed: 21)
        XCTAssertEqual(track.route.count, 2)
        XCTAssertEqual(track.distanceMetres, 14, accuracy: 0.5)
    }

    func testIgnoresGPSJumps() {
        var track = WalkTrack(unit: .kilometres)
        track.add(fix(0, at: 0), elapsed: 0)
        // 300 m in 5 s is 60 m/s.
        track.add(fix(300, at: 5), elapsed: 5)
        XCTAssertEqual(track.distanceMetres, 0)
        track.add(fix(10, at: 8), elapsed: 8)
        XCTAssertEqual(track.distanceMetres, 10, accuracy: 0.5)
    }

    func testSplitsInterpolateTheCrossing() {
        var track = WalkTrack(unit: .kilometres)
        track.add(fix(0, at: 0), elapsed: 0)
        var finished: [WalkSplit] = []
        // 1.4 m/s for 1,500 m, a fix every 10 s.
        var metres = 0.0
        var seconds = 0.0
        while metres < 1_500 {
            metres += 14
            seconds += 10
            if let split = track.add(fix(metres, at: seconds), elapsed: seconds) { finished.append(split) }
        }
        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(finished[0].number, 1)
        // 1,000 m at 1.4 m/s is about 714 s.
        XCTAssertEqual(finished[0].duration, 714, accuracy: 3)
        XCTAssertEqual(track.splits, finished)
    }

    func testMileSplitsUseTheMile() {
        var track = WalkTrack(unit: .miles)
        XCTAssertEqual(track.splitLength, 1_609.344, accuracy: 0.001)
        track.add(fix(0, at: 0), elapsed: 0)
        var metres = 0.0
        var seconds = 0.0
        while metres < 1_620 {
            metres += 15
            seconds += 10
            track.add(fix(metres, at: seconds), elapsed: seconds)
        }
        XCTAssertEqual(track.splits.count, 1)
        XCTAssertEqual(track.distanceInUnit, 1.0, accuracy: 0.02)
    }

    func testAPauseDoesNotAddDistanceOrTime() {
        var track = WalkTrack(unit: .kilometres)
        track.add(fix(0, at: 0), elapsed: 0)
        track.add(fix(980, at: 700), elapsed: 700)
        // Paused for ten minutes, then resumed 200 m further on (they drove,
        // or the phone lost signal). The gap isn't walked distance.
        track.resume()
        track.add(fix(1_180, at: 1_300), elapsed: 700)
        XCTAssertEqual(track.distanceMetres, 980, accuracy: 1)
        let split = track.add(fix(1_200, at: 1_314), elapsed: 714)
        XCTAssertEqual(split?.number, 1)
        // The split took about 714 s of walking, not 1,314 s of clock time.
        XCTAssertEqual(split?.duration ?? 0, 714, accuracy: 1)
    }

    func testPaceAndClock() {
        XCTAssertNil(WalkPace.secondsPerUnit(metres: 20, seconds: 60, unit: .kilometres))
        let pace = WalkPace.secondsPerUnit(metres: 2_000, seconds: 1_450, unit: .kilometres)
        XCTAssertEqual(pace ?? 0, 725, accuracy: 0.001)
        XCTAssertEqual(WalkPace.clock(pace), "12:05")
        XCTAssertNil(WalkPace.clock(100 * 60))
        XCTAssertNil(WalkPace.clock(nil))
    }

    func testSpokenWords() {
        XCTAssertEqual(WalkPace.spoken(725), "12 minutes 5 seconds")
        XCTAssertEqual(WalkPace.spoken(61), "1 minute 1 second")
        XCTAssertEqual(WalkPace.spoken(3_725), "1 hour 2 minutes")
        XCTAssertEqual(WalkPace.spoken(0), "0 seconds")
        let split = WalkSplit(number: 2, duration: 700, endsAt: 1_390)
        XCTAssertEqual(
            WalkPace.announcement(for: split, unit: .kilometres),
            "2 kilometres. That one took 11 minutes 40 seconds. Total time 23 minutes 10 seconds."
        )
        XCTAssertTrue(WalkPace.announcement(for: WalkSplit(number: 1, duration: 900, endsAt: 900), unit: .miles).hasPrefix("1 mile."))
    }
}

final class ReviewPromptPolicyTests: XCTestCase {
    let calendar = londonCalendar()
    let policy = ReviewPromptPolicy()

    func testWaitsForSettlingAndGoodMoments() {
        let first = date(2026, 12, 1)
        XCTAssertFalse(policy.shouldAsk(now: date(2026, 12, 2), firstUse: first, previousAsks: [], momentsSinceLastAsk: 5, calendar: calendar))
        XCTAssertFalse(policy.shouldAsk(now: date(2026, 12, 10), firstUse: first, previousAsks: [], momentsSinceLastAsk: 2, calendar: calendar))
        XCTAssertTrue(policy.shouldAsk(now: date(2026, 12, 10), firstUse: first, previousAsks: [], momentsSinceLastAsk: 3, calendar: calendar))
    }

    func testSpacesAsksAndCapsThemPerYear() {
        let first = date(2026, 1, 1)
        let asked = [date(2026, 2, 1)]
        XCTAssertFalse(policy.shouldAsk(now: date(2026, 4, 1), firstUse: first, previousAsks: asked, momentsSinceLastAsk: 9, calendar: calendar))
        XCTAssertTrue(policy.shouldAsk(now: date(2026, 7, 1), firstUse: first, previousAsks: asked, momentsSinceLastAsk: 9, calendar: calendar))
        let twice = [date(2026, 2, 1), date(2026, 7, 1)]
        XCTAssertFalse(policy.shouldAsk(now: date(2026, 12, 1), firstUse: first, previousAsks: twice, momentsSinceLastAsk: 9, calendar: calendar))
        // A year after the first ask, one slot opens again.
        XCTAssertTrue(policy.shouldAsk(now: date(2027, 2, 2), firstUse: first, previousAsks: twice, momentsSinceLastAsk: 9, calendar: calendar))
    }
}
