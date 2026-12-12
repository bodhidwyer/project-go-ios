import XCTest
@testable import ProjectGoKit

final class HeartRateZoneTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_797_000_000)
    let zones = HeartRateZones(resting: 60, maximum: 190)!

    func testRejectsImpossibleNumbers() {
        XCTAssertNil(HeartRateZones(resting: 10, maximum: 190))
        XCTAssertNil(HeartRateZones(resting: 60, maximum: 300))
        XCTAssertNil(HeartRateZones(resting: 90, maximum: 105))
        XCTAssertEqual(HeartRateZones.estimate, zones)
    }

    func testBoundsMatchTheStrainScore() {
        // Reserve is 130, so zone 1 starts at 60 + 0.3 * 130 = 99.
        XCTAssertEqual(zones.lowerBound(of: 1), 99, accuracy: 0.001)
        XCTAssertEqual(zones.lowerBound(of: 3), 138, accuracy: 0.001)
        XCTAssertEqual(zones.lowerBound(of: 5), 164, accuracy: 0.001)
    }

    func testReadingsLandInTheRightZone() {
        XCTAssertEqual(zones.zone(for: 70), 0)
        XCTAssertEqual(zones.zone(for: 98.9), 0)
        XCTAssertEqual(zones.zone(for: 120), 1)
        XCTAssertEqual(zones.zone(for: 130), 2)
        XCTAssertEqual(zones.zone(for: 200), 5)
        for zone in HeartRateZones.zoneNumbers {
            XCTAssertEqual(zones.zone(for: zones.lowerBound(of: zone)), zone, "zone \(zone) should start at its own bound")
        }
    }

    func testDisplayRangesMeetWithoutGaps() {
        let odd = HeartRateZones(resting: 57, maximum: 183.4)!
        for zone in 1..<HeartRateZones.count {
            XCTAssertEqual(odd.displayRange(of: zone).upperBound + 1, odd.displayRange(of: zone + 1).lowerBound)
        }
        XCTAssertEqual(odd.displayRange(of: 5).upperBound, 183)
        XCTAssertEqual(zones.displayRange(of: 2), 125...137)
    }

    func testNoCueUntilOutOfZoneForTheGracePeriod() {
        var coach = ZoneCoach(zones: zones, target: 2)
        coach.warmUp = 0
        XCTAssertNil(coach.update(bpm: 130, at: start))
        XCTAssertNil(coach.update(bpm: 145, at: start.addingTimeInterval(10)))
        XCTAssertEqual(coach.drift, .above)
        XCTAssertNil(coach.update(bpm: 146, at: start.addingTimeInterval(25)))
        XCTAssertEqual(coach.update(bpm: 146, at: start.addingTimeInterval(31)), .easeOff)
    }

    func testCuesDoNotRepeatStraightAway() {
        var coach = ZoneCoach(zones: zones, target: 2)
        coach.warmUp = 0
        _ = coach.update(bpm: 110, at: start)
        XCTAssertEqual(coach.update(bpm: 110, at: start.addingTimeInterval(20)), .speedUp)
        XCTAssertNil(coach.update(bpm: 110, at: start.addingTimeInterval(50)))
        XCTAssertEqual(coach.update(bpm: 110, at: start.addingTimeInterval(81)), .speedUp)
    }

    func testBackInZoneOnlyAfterACue() {
        var coach = ZoneCoach(zones: zones, target: 2)
        coach.warmUp = 0
        _ = coach.update(bpm: 145, at: start)
        XCTAssertNil(coach.update(bpm: 130, at: start.addingTimeInterval(5)), "a short wobble gets no tap either way")
        _ = coach.update(bpm: 145, at: start.addingTimeInterval(10))
        XCTAssertEqual(coach.update(bpm: 145, at: start.addingTimeInterval(30)), .easeOff)
        XCTAssertEqual(coach.update(bpm: 131, at: start.addingTimeInterval(40)), .backInZone)
    }

    func testNoSpeedUpDuringTheWarmUp() {
        var coach = ZoneCoach(zones: zones, target: 3)
        _ = coach.update(bpm: 95, at: start)
        XCTAssertNil(coach.update(bpm: 100, at: start.addingTimeInterval(60)))
        XCTAssertNil(coach.update(bpm: 110, at: start.addingTimeInterval(170)))
        XCTAssertEqual(coach.update(bpm: 115, at: start.addingTimeInterval(185)), .speedUp)
    }

    func testTallyCountsTimeUntilTheNextReading() {
        var tally = ZoneTally()
        tally.add(zone: 2, at: start)
        tally.add(zone: 2, at: start.addingTimeInterval(5))
        tally.add(zone: 3, at: start.addingTimeInterval(10))
        tally.add(zone: 3, at: start.addingTimeInterval(70))
        tally.add(zone: 2, at: start.addingTimeInterval(65))
        XCTAssertEqual(tally.seconds(in: 2), 10)
        XCTAssertEqual(tally.seconds(in: 3), ZoneTally.maxGap, "a long gap only counts the cap, and readings out of order are ignored")
        XCTAssertEqual(tally.total, 10 + ZoneTally.maxGap)
        XCTAssertEqual(tally.seconds(in: 9), 0)
    }
}
