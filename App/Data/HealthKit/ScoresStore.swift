import Foundation
import Observation
import ProjectGoKit

/// Sleep, recovery and strain, worked out on the device from Apple Health.
@MainActor
@Observable
final class ScoresStore {
    struct Day: Equatable {
        var sleep: SleepScore?
        var night: SleepNight?
        var recovery: RecoveryScore?
        var strain: StrainScore?
        var hrv: Double?
        var restingHeartRate: Double?
    }

    private(set) var days: [DayKey: Day] = [:]
    private(set) var recoveryState: RecoveryScore.Calibration = .noData
    private(set) var heartRateToday: [HeartRatePoint] = []
    private(set) var hrvBaseline: Double?
    private(set) var restingBaseline: Double?
    private(set) var maxHeartRate: Double = 190
    /// True when max heart rate is a guess because no age is known.
    private(set) var maxHeartRateIsGuess = true
    private(set) var isLoading = false
    private(set) var hasLoaded = false

    /// Days of history shown on detail screens.
    let historyDays = 14
    private let baselineDays = 30
    private let health: HealthDataProviding
    private let calendar: Calendar

    init(health: HealthDataProviding, calendar: Calendar = .current) {
        self.health = health
        self.calendar = calendar
    }

    var today: DayKey { DayKey(.now, calendar: calendar) }
    var todayScores: Day { days[today] ?? Day() }

    /// Any heart or sleep data at all in the last two weeks.
    var hasAnyData: Bool {
        days.values.contains { $0.sleep != nil || $0.hrv != nil || $0.restingHeartRate != nil || $0.strain != nil }
    }

    var brief: DailyBrief {
        let recovery: Int? = if case .ready(let score) = recoveryState { score.value } else { nil }
        return DailyBrief.make(recovery: recovery, strain: todayScores.strain?.value, hasRecoveryData: hasAnyData)
    }

    func refresh(sleepNeed: TimeInterval, birthYear: Int?) async {
        guard await health.access() == .requested else { return }
        isLoading = true
        defer { isLoading = false; hasLoaded = true }

        let today = self.today
        let firstHistoryDay = today.adding(days: -(historyDays - 1), calendar: calendar)
        let firstBaselineDay = firstHistoryDay.adding(days: -baselineDays, calendar: calendar)
        let sleepStart = calendar.date(byAdding: .hour, value: -12, to: firstHistoryDay.adding(days: -7, calendar: calendar).startDate(in: calendar)) ?? .distantPast
        let strainStart = today.adding(days: -6, calendar: calendar).startDate(in: calendar)

        async let hrvRequest = health.dailyAverages(.variability, in: firstBaselineDay...today, calendar: calendar)
        async let restingRequest = health.dailyAverages(.resting, in: firstBaselineDay...today, calendar: calendar)
        async let sleepRequest = health.sleepSegments(in: DateInterval(start: sleepStart, end: today.interval(in: calendar).end))
        async let heartRequest = health.minuteHeartRate(in: DateInterval(start: strainStart, end: today.interval(in: calendar).end), calendar: calendar)
        async let ageRequest = health.age()

        let hrv = (try? await hrvRequest) ?? [:]
        let resting = (try? await restingRequest) ?? [:]
        let segments = (try? await sleepRequest) ?? []
        let heart = (try? await heartRequest) ?? []
        let age = await ageRequest ?? birthYear.map { calendar.component(.year, from: .now) - $0 }

        if let age, (10...110).contains(age) {
            maxHeartRate = StrainScore.estimatedMaxHeartRate(age: age)
            maxHeartRateIsGuess = false
        } else {
            maxHeartRate = 190
            maxHeartRateIsGuess = true
        }
        // A measured peak above the formula is better evidence than the formula.
        if let peak = heart.map(\.bpm).max(), peak > maxHeartRate { maxHeartRate = peak }

        // Nights first: recovery uses last night's sleep score.
        var nights: [DayKey: SleepNight] = [:]
        var day = firstHistoryDay.adding(days: -7, calendar: calendar)
        while day <= today {
            nights[day] = SleepNight.build(from: segments, wakingOn: day, calendar: calendar)
            day = day.adding(days: 1, calendar: calendar)
        }

        var result: [DayKey: Day] = [:]
        day = firstHistoryDay
        while day <= today {
            var entry = Day(hrv: hrv[day], restingHeartRate: resting[day])
            if let night = nights[day] {
                let previous = (1...7).compactMap { nights[day.adding(days: -$0, calendar: calendar)] }
                entry.night = night
                entry.sleep = SleepScore(night: night, previousNights: previous, need: sleepNeed, calendar: calendar)
            }
            let window = day.adding(days: -baselineDays, calendar: calendar)...day.adding(days: -1, calendar: calendar)
            let state = RecoveryScore.evaluate(
                hrv: hrv[day], restingHeartRate: resting[day],
                hrvBaseline: hrv.filter { window.contains($0.key) }.map(\.value),
                restingBaseline: resting.filter { window.contains($0.key) }.map(\.value),
                sleepScore: entry.sleep?.value
            )
            if case .ready(let score) = state { entry.recovery = score }
            if day == today { recoveryState = state }

            let interval = day.interval(in: calendar)
            let points = heart.filter { interval.contains($0.date) }
            let rest = resting[day] ?? baselineMean(resting, before: day) ?? 60
            entry.strain = StrainScore(points: points, restingHeartRate: rest, maxHeartRate: maxHeartRate, calendar: calendar)
            result[day] = entry
            day = day.adding(days: 1, calendar: calendar)
        }

        days = result
        heartRateToday = heart.filter { today.interval(in: calendar).contains($0.date) }
        hrvBaseline = baselineMean(hrv, before: today)
        restingBaseline = baselineMean(resting, before: today)
    }

    private func baselineMean(_ values: [DayKey: Double], before day: DayKey) -> Double? {
        let start = day.adding(days: -baselineDays, calendar: calendar)
        let window = values.filter { $0.key >= start && $0.key < day }.map(\.value)
        guard !window.isEmpty else { return nil }
        return window.reduce(0, +) / Double(window.count)
    }

    /// Days in order, oldest first, for charts.
    var historyKeys: [DayKey] {
        (0..<historyDays).reversed().map { today.adding(days: -$0, calendar: calendar) }
    }
}
