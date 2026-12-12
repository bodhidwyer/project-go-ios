import Foundation
import Observation
import ProjectGoKit

/// Sleep, recovery and strain, worked out on the device from Apple Health.
@MainActor
@Observable
final class ScoresStore {
    struct Day: Equatable, Sendable {
        var sleep: SleepScore?
        var night: SleepNight?
        var recovery: RecoveryScore?
        var strain: StrainScore?
        var hrv: Double?
        var restingHeartRate: Double?
        /// Walks, runs and workouts found in the day's heart rate.
        var sessions: [ActivitySession] = []
    }

    private(set) var days: [DayKey: Day] = [:]
    private(set) var recoveryState: RecoveryScore.Calibration = .noData
    /// Minute heart rate for the days with full detail.
    private(set) var heartByDay: [DayKey: [HeartRatePoint]] = [:]
    /// Daily HRV and resting heart rate for about a year, for trends.
    private(set) var hrvByDay: [DayKey: Double] = [:]
    private(set) var restingByDay: [DayKey: Double] = [:]
    private(set) var hrvBaseline: Double?
    private(set) var restingBaseline: Double?
    /// One standard deviation either side of the 30-day baseline.
    private(set) var hrvUsualRange: ClosedRange<Double>?
    private(set) var restingUsualRange: ClosedRange<Double>?
    private(set) var maxHeartRate: Double = 190
    /// True when max heart rate is a guess because no age is known.
    private(set) var maxHeartRateIsGuess = true
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    /// Counts refreshes, so one that finishes after a newer one has
    /// started doesn't put older numbers back on screen.
    private var generation = 0

    /// Days with full detail (heart rate, strain, sessions): the day strip
    /// and the detail screens.
    let historyDays = 14
    /// Days of sleep stages and recovery scores kept for long-range Trends.
    let trendDays = 400
    /// Days of HRV and resting heart rate kept for Trends.
    let vitalsDays = 400
    private let baselineDays = 30
    private let health: HealthDataProviding
    private let calendar: Calendar

    init(health: HealthDataProviding, calendar: Calendar = .current) {
        self.health = health
        self.calendar = calendar
    }

    var today: DayKey { DayKey(.now, calendar: calendar) }
    var todayScores: Day { days[today] ?? Day() }
    var heartRateToday: [HeartRatePoint] { heartByDay[today] ?? [] }

    /// Any heart or sleep data at all in the last two weeks.
    var hasAnyData: Bool {
        historyKeys.contains { key in
            guard let day = days[key] else { return false }
            return day.sleep != nil || day.hrv != nil || day.restingHeartRate != nil || day.strain != nil
        }
    }

    var brief: DailyBrief {
        let recovery: Int? = if case .ready(let score) = recoveryState { score.value } else { nil }
        return DailyBrief.make(recovery: recovery, strain: todayScores.strain?.value, hasRecoveryData: hasAnyData)
    }

    /// True from launch until the first scores land, when Health is
    /// connected. Screens show empty rings then instead of saying there's
    /// no data, which would be untrue for a second or two.
    func isFirstLoadPending(access: HealthAccess) -> Bool {
        !hasLoaded && access == .requested
    }

    /// Resting heart rate used for a day's zones: that morning's reading, or
    /// the usual one when the morning has none.
    func restingHeartRate(on day: DayKey) -> Double {
        days[day]?.restingHeartRate ?? restingBaseline ?? 60
    }

    /// The 30-day average before a day, for "vs usual" notes.
    func usual(_ metric: HeartMetric, before day: DayKey) -> Double? {
        let values = metric == .variability ? hrvByDay : restingByDay
        return Self.mean(of: values, from: day.adding(days: -baselineDays, calendar: calendar), before: day)
    }

    /// Daily score values for Trends. Days without a score are absent.
    func series(_ kind: ScoreKind) -> [DayKey: Double] {
        days.compactMapValues { (day: Day) -> Double? in
            switch kind {
            case .sleep: day.sleep.map { Double($0.value) }
            case .recovery: day.recovery.map { Double($0.value) }
            case .strain: day.strain.map { Double($0.value) }
            }
        }
    }

    func refresh(sleepNeed: TimeInterval, birthYear: Int?) async {
        guard await health.access() == .requested else { return }
        generation += 1
        let run = generation
        isLoading = true
        defer { if run == generation { isLoading = false } }

        let calendar = self.calendar
        let today = self.today
        let firstDetailDay = today.adding(days: -(historyDays - 1), calendar: calendar)
        let firstTrendDay = today.adding(days: -(trendDays - 1), calendar: calendar)
        let firstVitalsDay = min(
            firstTrendDay.adding(days: -baselineDays, calendar: calendar),
            today.adding(days: -(vitalsDays - 1), calendar: calendar)
        )
        // Sleep consistency looks back a week, so load a week before the
        // first trend day too.
        let firstNight = firstTrendDay.adding(days: -7, calendar: calendar)
        let sleepStart = calendar.date(byAdding: .hour, value: -12, to: firstNight.startDate(in: calendar)) ?? .distantPast
        let todayEnd = today.interval(in: calendar).end

        async let hrvRequest = health.dailyAverages(.variability, in: firstVitalsDay...today, calendar: calendar)
        async let restingRequest = health.dailyAverages(.resting, in: firstVitalsDay...today, calendar: calendar)
        async let sleepRequest = health.sleepSegments(in: DateInterval(start: sleepStart, end: todayEnd))
        async let heartRequest = health.minuteHeartRate(in: DateInterval(start: firstDetailDay.startDate(in: calendar), end: todayEnd), calendar: calendar)
        async let ageRequest = health.age()

        let readings = Readings(
            today: today,
            firstDetailDay: firstDetailDay,
            firstTrendDay: firstTrendDay,
            firstNight: firstNight,
            baselineDays: baselineDays,
            sleepNeed: sleepNeed,
            hrv: (try? await hrvRequest) ?? [:],
            resting: (try? await restingRequest) ?? [:],
            segments: (try? await sleepRequest) ?? [],
            heart: (try? await heartRequest) ?? [],
            age: await ageRequest ?? birthYear.map { calendar.component(.year, from: .now) - $0 },
            calendar: calendar
        )

        // Thirteen months of nights and two weeks of minute heart rate take long
        // enough to score that doing it here would freeze the screen while
        // Today animates in. It runs off the main actor instead.
        let scored = await Task.detached(priority: .userInitiated) {
            ScoresStore.score(readings)
        }.value
        guard run == generation else { return }

        days = scored.days
        recoveryState = scored.recoveryState
        heartByDay = scored.heartByDay
        hrvByDay = readings.hrv
        restingByDay = readings.resting
        hrvBaseline = scored.hrvBaseline
        restingBaseline = scored.restingBaseline
        hrvUsualRange = scored.hrvUsualRange
        restingUsualRange = scored.restingUsualRange
        maxHeartRate = scored.maxHeartRate
        maxHeartRateIsGuess = scored.maxHeartRateIsGuess
        hasLoaded = true
    }

    /// What a refresh read from Health, plus the windows it asked for.
    private struct Readings: Sendable {
        let today: DayKey
        let firstDetailDay: DayKey
        let firstTrendDay: DayKey
        let firstNight: DayKey
        let baselineDays: Int
        let sleepNeed: TimeInterval
        let hrv: [DayKey: Double]
        let resting: [DayKey: Double]
        let segments: [SleepSegment]
        let heart: [HeartRatePoint]
        let age: Int?
        let calendar: Calendar
    }

    /// Everything a refresh works out from its readings.
    private struct Scored: Sendable {
        var days: [DayKey: Day] = [:]
        var recoveryState: RecoveryScore.Calibration = .noData
        var heartByDay: [DayKey: [HeartRatePoint]] = [:]
        var hrvBaseline: Double?
        var restingBaseline: Double?
        var hrvUsualRange: ClosedRange<Double>?
        var restingUsualRange: ClosedRange<Double>?
        var maxHeartRate: Double = 190
        var maxHeartRateIsGuess = true
    }

    /// Pure work with no store state, so it can run on any thread.
    nonisolated private static func score(_ readings: Readings) -> Scored {
        let calendar = readings.calendar
        let today = readings.today
        let baselineDays = readings.baselineDays
        let hrv = readings.hrv
        let resting = readings.resting
        var scored = Scored()

        if let age = readings.age, (10...110).contains(age) {
            scored.maxHeartRate = StrainScore.estimatedMaxHeartRate(age: age)
            scored.maxHeartRateIsGuess = false
        }
        // A measured peak above the formula is better evidence than the formula.
        if let peak = readings.heart.map(\.bpm).max(), peak > scored.maxHeartRate { scored.maxHeartRate = peak }
        let maxHeartRate = scored.maxHeartRate

        // Bucket sleep by the day each segment would wake on, so building a
        // night only looks at its neighbours instead of every segment.
        var buckets: [DayKey: [SleepSegment]] = [:]
        for segment in readings.segments {
            buckets[DayKey(segment.start.addingTimeInterval(12 * 3_600), calendar: calendar), default: []].append(segment)
        }
        var nights: [DayKey: SleepNight] = [:]
        for day in (readings.firstNight...today).days(calendar: calendar) {
            let nearby = (buckets[day.adding(days: -1, calendar: calendar)] ?? [])
                + (buckets[day] ?? [])
                + (buckets[day.adding(days: 1, calendar: calendar)] ?? [])
            nights[day] = SleepNight.build(from: nearby, wakingOn: day, calendar: calendar)
        }

        for point in readings.heart {
            scored.heartByDay[DayKey(point.date, calendar: calendar), default: []].append(point)
        }

        for day in (readings.firstTrendDay...today).days(calendar: calendar) {
            var entry = Day(hrv: hrv[day], restingHeartRate: resting[day])
            if let night = nights[day] {
                let previous = (1...7).compactMap { nights[day.adding(days: -$0, calendar: calendar)] }
                entry.night = night
                entry.sleep = SleepScore(night: night, previousNights: previous, need: readings.sleepNeed, calendar: calendar)
            }
            let window = day.adding(days: -baselineDays, calendar: calendar)...day.adding(days: -1, calendar: calendar)
            let state = RecoveryScore.evaluate(
                hrv: hrv[day], restingHeartRate: resting[day],
                hrvBaseline: hrv.filter { window.contains($0.key) }.map(\.value),
                restingBaseline: resting.filter { window.contains($0.key) }.map(\.value),
                sleepScore: entry.sleep?.value
            )
            if case .ready(let score) = state { entry.recovery = score }
            if day == today { scored.recoveryState = state }

            if day >= readings.firstDetailDay {
                let points = scored.heartByDay[day] ?? []
                let rest = resting[day] ?? mean(of: resting, from: day.adding(days: -baselineDays, calendar: calendar), before: day) ?? 60
                entry.strain = StrainScore(points: points, restingHeartRate: rest, maxHeartRate: maxHeartRate, calendar: calendar)
                entry.sessions = ActivitySessions.detect(points: points, restingHeartRate: rest, maxHeartRate: maxHeartRate)
            }
            scored.days[day] = entry
        }

        let baselineStart = today.adding(days: -baselineDays, calendar: calendar)
        scored.hrvBaseline = mean(of: hrv, from: baselineStart, before: today)
        scored.restingBaseline = mean(of: resting, from: baselineStart, before: today)
        scored.hrvUsualRange = usualRange(of: hrv, from: baselineStart, before: today)
        scored.restingUsualRange = usualRange(of: resting, from: baselineStart, before: today)
        return scored
    }

    nonisolated private static func mean(of values: [DayKey: Double], from start: DayKey, before day: DayKey) -> Double? {
        let window = values.filter { $0.key >= start && $0.key < day }.map(\.value)
        guard !window.isEmpty else { return nil }
        return window.reduce(0, +) / Double(window.count)
    }

    /// Mean plus and minus one standard deviation, once there are enough
    /// days for the spread to mean something.
    nonisolated private static func usualRange(of values: [DayKey: Double], from start: DayKey, before day: DayKey) -> ClosedRange<Double>? {
        let window = values.filter { $0.key >= start && $0.key < day }.map(\.value)
        guard window.count >= RecoveryScore.minimumBaselineDays else { return nil }
        let mean = window.reduce(0, +) / Double(window.count)
        let variance = window.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(window.count - 1)
        let spread = variance.squareRoot()
        return (mean - spread)...(mean + spread)
    }

    /// The last two weeks, oldest first, for charts and the day strip.
    var historyKeys: [DayKey] {
        (0..<historyDays).reversed().map { today.adding(days: -$0, calendar: calendar) }
    }
}
