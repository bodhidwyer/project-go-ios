import XCTest
@testable import ProjectGoKit

final class SunTimesTests: XCTestCase {
    private func utc(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    func testLondonMidsummer() throws {
        // Published times for 21 June 2026: sunrise 03:43 UTC, sunset 20:21 UTC.
        let result = try XCTUnwrap(SunTimes.compute(latitude: 51.5074, longitude: -0.1278, day: day(2026, 6, 21), calendar: londonCalendar()))
        XCTAssertEqual(result.sunrise.timeIntervalSince1970, utc(2026, 6, 21, 3, 43).timeIntervalSince1970, accuracy: 5 * 60)
        XCTAssertEqual(result.sunset.timeIntervalSince1970, utc(2026, 6, 21, 20, 21).timeIntervalSince1970, accuracy: 5 * 60)
    }

    func testLondonMidwinter() throws {
        // 21 December 2026: sunrise 08:04 UTC, sunset 15:54 UTC.
        let result = try XCTUnwrap(SunTimes.compute(latitude: 51.5074, longitude: -0.1278, day: day(2026, 12, 21), calendar: londonCalendar()))
        XCTAssertEqual(result.sunrise.timeIntervalSince1970, utc(2026, 12, 21, 8, 4).timeIntervalSince1970, accuracy: 5 * 60)
        XCTAssertEqual(result.sunset.timeIntervalSince1970, utc(2026, 12, 21, 15, 54).timeIntervalSince1970, accuracy: 5 * 60)
    }

    func testPolarNightHasNoSunrise() {
        // Tromsø, Norway, in December.
        XCTAssertNil(SunTimes.compute(latitude: 69.65, longitude: 18.96, day: day(2026, 12, 21), calendar: londonCalendar()))
    }

    func testRejectsImpossibleCoordinates() {
        XCTAssertNil(SunTimes.compute(latitude: 95, longitude: 0, day: day(2026, 6, 21)))
    }
}
