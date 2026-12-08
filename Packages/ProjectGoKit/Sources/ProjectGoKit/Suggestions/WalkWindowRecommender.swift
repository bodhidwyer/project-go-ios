import Foundation

/// One hour of forecast. Supplied by WeatherKit in the app; tests build these
/// by hand. Every field is optional because forecasts can be partial.
public struct HourForecast: Equatable, Sendable {
    public let start: Date
    public let temperatureCelsius: Double?
    public let precipitationChance: Double?

    public init(start: Date, temperatureCelsius: Double?, precipitationChance: Double?) {
        self.start = start
        self.temperatureCelsius = temperatureCelsius
        self.precipitationChance = precipitationChance
    }
}

public struct WalkWindow: Equatable, Sendable, Identifiable {
    public enum Reason: String, Equatable, Sendable {
        /// The hour before sunset or after sunrise: soft light, usually cooler.
        case goldenHour
        /// Noticeably cooler than the hottest part of the day.
        case cooler
        /// Dry now, rain likely within two hours afterwards.
        case beforeRain
        /// No special conditions; it simply fits the remaining goal.
        case fitsGoal
    }

    public var id: Date { start }
    public let start: Date
    public let minutes: Int
    public let reason: Reason
    public let temperatureCelsius: Double?
    /// Roughly how many steps the walk adds at the requested pace.
    public let steps: Int
    /// False when the rest of the target needs more than one walk. Walks are
    /// capped at an hour, so a big target can be out of reach in one go.
    public let coversRemaining: Bool
    let score: Double
}

public struct WalkWindowRequest: Sendable {
    public var now: Date
    public var remainingSteps: Int
    public var pace: WalkingPace
    /// The hours of the day the user is willing to walk, e.g. 7...21.
    public var preferredHours: ClosedRange<Int>
    public var sunrise: Date?
    public var sunset: Date?
    /// Empty when weather is unavailable or the user disabled location.
    public var forecast: [HourForecast]

    public init(now: Date, remainingSteps: Int, pace: WalkingPace = .steady, preferredHours: ClosedRange<Int> = 7...21, sunrise: Date? = nil, sunset: Date? = nil, forecast: [HourForecast] = []) {
        self.now = now
        self.remainingSteps = remainingSteps
        self.pace = pace
        self.preferredHours = preferredHours
        self.sunrise = sunrise
        self.sunset = sunset
        self.forecast = forecast
    }
}

/// Picks up to three walking windows for the rest of today.
///
/// Without weather or sun times it still works: it spreads suggestions over
/// the user's preferred hours and sizes them to the remaining goal. It never
/// claims a reason (golden hour, rain) it has no data for.
public enum WalkWindowRecommender {
    public static let slotMinutes = 30
    public static let maximumSuggestions = 3

    public static func recommend(_ request: WalkWindowRequest, calendar: Calendar = .current) -> [WalkWindow] {
        guard request.remainingSteps > 0 else { return [] }

        let walkMinutes = min(60, max(10, Int((Double(request.remainingSteps) / request.pace.cadence).rounded(.up))))
        let dayStart = calendar.startOfDay(for: request.now)
        guard let windowOpen = calendar.date(byAdding: .hour, value: request.preferredHours.lowerBound, to: dayStart),
              let windowClose = calendar.date(byAdding: .hour, value: request.preferredHours.upperBound, to: dayStart) else { return [] }

        // First slot: the next half-hour boundary, at least 10 minutes out.
        let earliest = max(windowOpen, request.now.addingTimeInterval(10 * 60))
        var cursor = roundUp(earliest, toMinutes: slotMinutes, calendar: calendar)
        let latestStart = windowClose.addingTimeInterval(-Double(walkMinutes) * 60)

        let hottest = request.forecast.compactMap(\.temperatureCelsius).max()
        var candidates: [WalkWindow] = []
        while cursor <= latestStart {
            candidates.append(evaluate(start: cursor, minutes: walkMinutes, request: request, hottest: hottest))
            cursor = cursor.addingTimeInterval(Double(slotMinutes) * 60)
        }

        // Highest score first, then earliest, skipping overlaps and slots
        // within 90 minutes of an already chosen one so suggestions are spread out.
        var chosen: [WalkWindow] = []
        for candidate in candidates.sorted(by: { $0.score == $1.score ? $0.start < $1.start : $0.score > $1.score }) {
            guard candidate.score > -2 else { continue }
            let tooClose = chosen.contains { abs($0.start.timeIntervalSince(candidate.start)) < 90 * 60 }
            if !tooClose { chosen.append(candidate) }
            if chosen.count == maximumSuggestions { break }
        }
        return chosen.sorted { $0.start < $1.start }
    }

    static func evaluate(start: Date, minutes: Int, request: WalkWindowRequest, hottest: Double?) -> WalkWindow {
        var score = 0.0
        var reason = WalkWindow.Reason.fitsGoal
        let hour = forecast(at: start, in: request.forecast)
        let temperature = hour?.temperatureCelsius

        if let rain = hour?.precipitationChance {
            if rain >= 0.5 { score -= 3 } else if rain >= 0.3 { score -= 1 }
        }
        if let temperature {
            if (12...24).contains(temperature) { score += 1 }
            if temperature >= 30 { score -= 2 }
            if temperature <= 0 { score -= 1 }
            if let hottest, hottest >= 24, hottest - temperature >= 4 {
                score += 1
                reason = .cooler
            }
        }
        if isGoldenHour(start, sunrise: request.sunrise, sunset: request.sunset) {
            score += 2
            reason = .goldenHour
        }
        let dryNow = (hour?.precipitationChance ?? 1) < 0.3
        let rainSoon = request.forecast.contains {
            let offset = $0.start.timeIntervalSince(start)
            return offset > 0 && offset <= 2 * 3_600 && ($0.precipitationChance ?? 0) >= 0.5
        }
        if dryNow && rainSoon {
            score += 1.5
            if reason == .fitsGoal || reason == .cooler { reason = .beforeRain }
        }
        // Mild preference for sooner, so a tie doesn't push everything to evening.
        score -= start.timeIntervalSince(request.now) / 3_600 * 0.05

        let steps = Int((Double(minutes) * request.pace.cadence).rounded())
        return WalkWindow(
            start: start,
            minutes: minutes,
            reason: reason,
            temperatureCelsius: temperature,
            steps: steps,
            coversRemaining: steps >= request.remainingSteps,
            score: score
        )
    }

    static func isGoldenHour(_ date: Date, sunrise: Date?, sunset: Date?) -> Bool {
        if let sunset, date >= sunset.addingTimeInterval(-3_600), date < sunset { return true }
        if let sunrise, date >= sunrise, date < sunrise.addingTimeInterval(3_600) { return true }
        return false
    }

    static func forecast(at date: Date, in hours: [HourForecast]) -> HourForecast? {
        hours.last { $0.start <= date && date.timeIntervalSince($0.start) < 3_600 }
    }

    static func roundUp(_ date: Date, toMinutes step: Int, calendar: Calendar) -> Date {
        let parts = calendar.dateComponents([.minute, .second, .nanosecond], from: date)
        let minute = parts.minute ?? 0
        let hasRemainder = minute % step != 0 || (parts.second ?? 0) != 0 || (parts.nanosecond ?? 0) != 0
        guard hasRemainder else { return date }
        let trimmed = calendar.date(bySettingHour: calendar.component(.hour, from: date), minute: (minute / step) * step, second: 0, of: date) ?? date
        return trimmed.addingTimeInterval(Double(step) * 60)
    }
}
