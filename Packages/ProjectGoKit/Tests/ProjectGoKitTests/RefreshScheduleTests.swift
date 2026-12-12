import XCTest
@testable import ProjectGoKit

final class RefreshScheduleTests: XCTestCase {
    let calendar = londonCalendar()

    func testDaytimeRefreshesAnHourLater() {
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 10, 14, 0), calendar: calendar),
                       date(2026, 6, 10, 15, 0))
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 10, 21, 59), calendar: calendar),
                       date(2026, 6, 10, 22, 59))
    }

    func testLateEveningWaitsForTheNextMorning() {
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 10, 22, 0), calendar: calendar),
                       date(2026, 6, 11, 5, 30))
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 10, 23, 45), calendar: calendar),
                       date(2026, 6, 11, 5, 30))
    }

    func testAfterMidnightWaitsForThatMorning() {
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 11, 0, 40), calendar: calendar),
                       date(2026, 6, 11, 5, 30))
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 11, 4, 59), calendar: calendar),
                       date(2026, 6, 11, 5, 30))
    }

    func testFiveInTheMorningCountsAsDaytime() {
        XCTAssertEqual(RefreshSchedule.earliestBegin(after: date(2026, 6, 11, 5, 10), calendar: calendar),
                       date(2026, 6, 11, 6, 10))
    }

    func testMorningSurvivesTheClocksGoingForward() {
        // UK clocks jump from 01:00 to 02:00 on 29 March 2026.
        let wake = RefreshSchedule.earliestBegin(after: date(2026, 3, 28, 23, 15), calendar: calendar)
        XCTAssertEqual(wake, date(2026, 3, 29, 5, 30))
        XCTAssertEqual(calendar.component(.hour, from: wake), 5)
    }

    func testCustomEveningAndMorning() {
        let wake = RefreshSchedule.earliestBegin(
            after: date(2026, 6, 10, 21, 0), calendar: calendar,
            eveningHour: 21, morning: DateComponents(hour: 6, minute: 15))
        XCTAssertEqual(wake, date(2026, 6, 11, 6, 15))
    }
}
