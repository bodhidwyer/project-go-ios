import Foundation
@testable import ProjectGoKit

/// A fixed calendar so results never depend on the machine running the tests.
/// London is used on purpose: it has daylight-saving transitions.
func londonCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/London")!
    calendar.firstWeekday = 2 // Monday
    return calendar
}

func day(_ y: Int, _ m: Int, _ d: Int) -> DayKey {
    DayKey(year: y, month: m, day: d)
}

func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, calendar: Calendar = londonCalendar()) -> Date {
    calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
