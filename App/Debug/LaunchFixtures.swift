#if DEBUG
import Foundation
import SwiftData
import ProjectGoKit

/// FIXTURE DATA FOR SCREENSHOTS AND UI CHECKS ONLY.
///
/// Compiled into Debug builds only, and only switched on by the `-PGFixtures`
/// launch argument (the screenshot workflow passes it). Real users never see
/// any of this: Release builds don't contain the file.
enum LaunchFixtures {
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains("-PGFixtures")
            || UserDefaults.standard.bool(forKey: toggleKey)
    }

    /// Set from the Debug-only switch in Settings, for testers using a
    /// browser simulator that can't pass launch arguments.
    static let toggleKey = "PGFixturesEnabled"

    /// Theme to start in, from `-PGTheme night|paper` (dark or light).
    static var themeID: Theme.ID {
        UserDefaults.standard.string(forKey: "PGTheme").flatMap(Theme.ID.init(rawValue:)) ?? .dark
    }

    @MainActor
    static func preferences() -> Preferences {
        let suite = "dev.projectgo.fixtures"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let preferences = Preferences(defaults: defaults)
        preferences.update {
            $0.hasCompletedOnboarding = true
            $0.themeID = themeID
            $0.volumeUnit = .millilitres
            $0.distanceUnit = .kilometres
        }
        return preferences
    }

    /// Water for today and the last few weeks, plus a walking plan that
    /// started ten days ago.
    @MainActor
    static func seed(hydration: HydrationStore, plans: PlanStore, calendar: Calendar = .current) {
        let today = DayKey(.now, calendar: calendar)
        let start = calendar.startOfDay(for: .now)
        for (hour, amount) in [(8, 300.0), (10, 250.0), (13, 500.0), (15, 250.0)] {
            if let date = calendar.date(byAdding: .hour, value: hour, to: start), date < .now {
                hydration.log(millilitres: amount, at: date)
            }
        }
        for offset in 1...20 {
            let day = today.adding(days: -offset, calendar: calendar).startDate(in: calendar)
            let total = 1_800 + Double((offset * 37) % 900)
            // Two drinks a day: one entry can't exceed 2 litres.
            hydration.log(millilitres: (total / 2).rounded(), at: day.addingTimeInterval(10 * 3_600))
            hydration.log(millilitres: (total / 2).rounded(), at: day.addingTimeInterval(16 * 3_600))
        }

        let request = WalkingPlanRequest(targetDailySteps: 10_000, weeks: 6, availableMinutesPerDay: 30, pace: .steady)
        let draft = WalkingPlanner.makePlan(request, history: FixtureHealth.steps(calendar: calendar), today: today, calendar: calendar)
        plans.start(draft, request: request)
        plans.current?.start = today.adding(days: -10, calendar: calendar)
    }
}

/// Deterministic fake Health data. Same numbers every run so screenshots
/// can be compared between builds.
actor FixtureHealth: HealthDataProviding {
    static func steps(calendar: Calendar) -> [DayKey: Double] {
        let today = DayKey(.now, calendar: calendar)
        var result: [DayKey: Double] = [:]
        for offset in 1...400 {
            // Two gap days a month so "no data" shows up in charts.
            if offset % 17 == 0 || offset % 23 == 0 { continue }
            let wave = sin(Double(offset) / 3.1) * 2_400 + cos(Double(offset) / 11.0) * 1_300
            let weekendBoost = offset % 7 == 2 ? 3_100.0 : 0
            result[today.adding(days: -offset, calendar: calendar)] = max(1_900, (8_200 + wave + weekendBoost).rounded())
        }
        // Keep the current streak going.
        for offset in 1...9 { result[today.adding(days: -offset, calendar: calendar)] = 8_400 + Double(offset * 211) }
        result[today] = todaySteps
        return result
    }

    static let todaySteps = 6_482.0

    func access() async -> HealthAccess { .requested }
    func requestAccess() async throws {}

    func dailyTotals(_ metric: ActivityMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double] {
        let steps = Self.steps(calendar: calendar).filter { days.contains($0.key) }
        switch metric {
        case .steps: return steps
        case .distanceMetres: return steps.mapValues { ($0 * 0.74).rounded() }
        case .activeEnergyKilocalories: return steps.mapValues { ($0 * 0.041).rounded() }
        case .flightsClimbed: return steps.mapValues { ($0 / 1_100).rounded() }
        }
    }

    func hourlySteps(on day: DayKey, calendar: Calendar) async throws -> [Date: Double] {
        let start = day.startDate(in: calendar)
        let shape: [Int: Double] = [7: 420, 8: 1_150, 9: 380, 10: 260, 11: 310, 12: 1_420, 13: 640, 14: 290, 15: 330, 16: 410, 17: 880, 18: 1_240, 19: 620, 20: 310]
        var result: [Date: Double] = [:]
        for (hour, value) in shape {
            guard let date = calendar.date(byAdding: .hour, value: hour, to: start), date <= .now else { continue }
            result[date] = value
        }
        return result
    }

    func externalWater(in interval: DateInterval) async throws -> [HydrationEntry] { [] }
    func saveWater(_ entry: HydrationEntry) async throws -> UUID { UUID() }
    func deleteWater(entryID: UUID) async throws {}

    /// A Watch-style night for every day: stages shift a little night to
    /// night so the charts have shape.
    func sleepSegments(in interval: DateInterval) async throws -> [SleepSegment] {
        let calendar = Calendar.current
        var result: [SleepSegment] = []
        var day = DayKey(interval.start, calendar: calendar)
        let last = DayKey(interval.end, calendar: calendar).adding(days: 1, calendar: calendar)
        while day <= last {
            let seed = Double(abs(day.day * 31 + day.month * 7) % 11)
            let midnight = day.startDate(in: calendar)
            // Bed between 22:50 and 23:40; pattern of stages in minutes.
            var cursor = midnight.addingTimeInterval(-(70 - seed * 5) * 60)
            let pattern: [(SleepStage, Double)] = [
                (.core, 35 + seed), (.deep, 55), (.core, 40), (.rem, 25), (.awake, 6 + seed / 2),
                (.core, 50), (.deep, 35 - seed), (.rem, 35), (.core, 45), (.rem, 40 + seed * 2), (.core, 50), (.awake, 4),
            ]
            result.append(SleepSegment(start: cursor.addingTimeInterval(-15 * 60), end: cursor, stage: .inBed))
            for (stage, minutes) in pattern {
                let end = cursor.addingTimeInterval(minutes * 60)
                result.append(SleepSegment(start: cursor, end: end, stage: stage))
                cursor = end
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return result.filter { interval.contains($0.start) && $0.end <= .now }
    }

    func dailyAverages(_ metric: HeartMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double] {
        var result: [DayKey: Double] = [:]
        var day = days.lowerBound
        let today = DayKey(.now, calendar: calendar)
        while day <= days.upperBound {
            let offset = Double(day.days(until: today, calendar: calendar))
            let wave = sin(offset / 2.3)
            switch metric {
            case .variability: result[day] = (offset == 0 ? 61 : 52 + wave * 6).rounded()
            case .resting: result[day] = (offset == 0 ? 52 : 55 - wave * 2).rounded()
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return result
    }

    /// Resting most of the day, a brisk walk at 8:00, a run at 17:30.
    func minuteHeartRate(in interval: DateInterval, calendar: Calendar) async throws -> [HeartRatePoint] {
        var result: [HeartRatePoint] = []
        var time = interval.start
        let end = min(interval.end, .now)
        while time < end {
            let parts = calendar.dateComponents([.hour, .minute], from: time)
            let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            let bpm: Double = switch minute {
            case 480..<520: 118
            case 1_050..<1_062: 132
            case 1_062..<1_090: 158
            case 1_090..<1_100: 171
            case 0..<420: 54
            default: 72 + Double(minute % 13)
            }
            result.append(HeartRatePoint(date: time, bpm: bpm))
            // Passive readings every five minutes, every minute while active.
            time = time.addingTimeInterval(bpm > 100 ? 60 : 300)
        }
        return result
    }

    func age() async -> Int? { 29 }
}
#endif
