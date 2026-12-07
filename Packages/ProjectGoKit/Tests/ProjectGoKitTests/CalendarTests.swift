import XCTest
@testable import ProjectGoKit

final class CalendarTests: XCTestCase {
    let calendar = londonCalendar()

    func testLateNightEntryBelongsToItsOwnDay() {
        XCTAssertEqual(DayKey(date(2026, 3, 4, 23, 59), calendar: calendar), day(2026, 3, 4))
        XCTAssertEqual(DayKey(date(2026, 3, 5, 0, 0), calendar: calendar), day(2026, 3, 5))
    }

    func testSameInstantIsADifferentDayInAnotherTimeZone() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        let instant = date(2026, 3, 5, 2, 0) // 02:00 London = 21:00 previous day in New York
        XCTAssertEqual(DayKey(instant, calendar: calendar), day(2026, 3, 5))
        XCTAssertEqual(DayKey(instant, calendar: newYork), day(2026, 3, 4))
    }

    func testDaylightSavingDaysHaveTheirRealLength() {
        // UK clocks go forward on 29 March 2026 and back on 25 October 2026.
        XCTAssertEqual(day(2026, 3, 29).interval(in: calendar).duration, 23 * 3_600)
        XCTAssertEqual(day(2026, 10, 25).interval(in: calendar).duration, 25 * 3_600)
        XCTAssertEqual(day(2026, 3, 28).adding(days: 2, calendar: calendar), day(2026, 3, 30))
    }

    func testWeekStartsOnCalendarFirstWeekday() {
        let week = Period.containing(day(2026, 12, 9), kind: .week, calendar: calendar) // a Wednesday
        XCTAssertEqual(week.days.lowerBound, day(2026, 12, 7))
        XCTAssertEqual(week.days.upperBound, day(2026, 12, 13))
        XCTAssertEqual(week.previous(calendar: calendar).days.lowerBound, day(2026, 11, 30))
    }

    func testMonthAndYearBounds() {
        let february = Period.containing(day(2028, 2, 10), kind: .month, calendar: calendar)
        XCTAssertEqual(february.days.upperBound, day(2028, 2, 29)) // leap year
        let year = Period.containing(day(2026, 6, 1), kind: .year, calendar: calendar)
        XCTAssertEqual(year.days.lowerBound, day(2026, 1, 1))
        XCTAssertEqual(year.days.upperBound, day(2026, 12, 31))
    }
}
