#if DEBUG
import Foundation
import SwiftData
import ProjectGoKit

/// FIXTURE DATA FOR SCREENSHOTS, UI CHECKS AND THE TEST-BUILD SAMPLE MODE.
///
/// Compiled into Debug builds only. It's switched on by the `-PGFixtures`
/// launch argument (the screenshot workflow passes it) or by the sample data
/// switch that only test builds have. Release builds don't contain the file.
enum LaunchFixtures {
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains("-PGFixtures")
            || UserDefaults.standard.bool(forKey: toggleKey)
    }

    /// Set from the Debug-only switch in Settings, for testers using a
    /// browser simulator that can't pass launch arguments.
    static let toggleKey = "PGFixturesEnabled"

    /// Theme to start in, from `-PGTheme night|paper` (dark or light).
    /// Without it, sample mode follows the system like a real install.
    static var themeID: Theme.ID {
        UserDefaults.standard.string(forKey: "PGTheme").flatMap(Theme.ID.init(rawValue:)) ?? .system
    }

    /// Settings for sample mode, kept apart from the real ones. `theme`
    /// carries over the look the tester already picked.
    @MainActor
    static func preferences(theme: Theme.ID? = nil) -> Preferences {
        let suite = "dev.projectgo.fixtures"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let preferences = Preferences(defaults: defaults)
        preferences.update {
            $0.hasCompletedOnboarding = true
            $0.themeID = theme ?? themeID
            $0.volumeUnit = .millilitres
            $0.distanceUnit = .kilometres
        }
        return preferences
    }

    /// Water for today and the last three weeks, plus a walking plan that
    /// started ten days ago.
    @MainActor
    static func seed(hydration: HydrationStore, plans: PlanStore, calendar: Calendar = .current) {
        let today = DayKey(.now, calendar: calendar)
        let start = calendar.startOfDay(for: .now)
        let drinks: [(Double, Double)] = [(7.75, 300), (10.2, 250), (12.7, 500), (15.1, 330), (17.3, 250), (19.5, 400)]
        for (hour, amount) in drinks {
            let date = start.addingTimeInterval(hour * 3_600)
            if date < .now { hydration.log(millilitres: amount, at: date) }
        }
        for offset in 1...21 {
            let day = today.adding(days: -offset, calendar: calendar)
            let dayStart = day.startDate(in: calendar)
            let count = 4 + Int(FixtureHealth.noise(day, 30) * 3)
            let total = 2_000 + FixtureHealth.noise(day, 31) * 1_000
            for index in 0..<count {
                let hour = 8 + Double(index) * (12 / Double(count)) + FixtureHealth.noise(day, 40 + index)
                let amount = (total / Double(count) / 50).rounded() * 50
                hydration.log(millilitres: amount, at: dayStart.addingTimeInterval(hour * 3_600))
            }
        }

        // Aim above the sample history so the plan visibly ramps up.
        let history = FixtureHealth.steps(calendar: calendar)
        let base = WalkingPlanner.baseline(from: history, today: today, calendar: calendar)?.0 ?? GoalLimits.defaultSteps
        let request = WalkingPlanRequest(targetDailySteps: WalkingPlanner.suggestedTarget(baseline: base) + 1_500, weeks: 6, availableMinutesPerDay: 45, pace: .steady)
        let draft = WalkingPlanner.makePlan(request, history: history, today: today, calendar: calendar)
        plans.start(draft, request: request)
        plans.current?.start = today.adding(days: -10, calendar: calendar)
    }
}

/// Deterministic sample Health data. Every day is drawn from the date, so
/// runs repeat exactly and screenshots can be compared between builds, but
/// days still differ: runs on Tuesdays and Thursdays, the gym on Mondays and
/// Wednesdays, a long run on Saturdays and walks in between.
actor FixtureHealth: HealthDataProviding {
    /// One stretch of activity in a sample day.
    struct Block: Sendable {
        /// Minute of the day it starts.
        let start: Int
        let minutes: Int
        let bpm: Double
        let stepsPerMinute: Double
        var end: Int { start + minutes }
    }

    /// Stable noise in 0..<1 for a day and a salt.
    static func noise(_ day: DayKey, _ salt: Int) -> Double {
        var x = UInt64(day.year * 10_000 + day.month * 100 + day.day) &* 0x9E37_79B9_7F4A_7C15
        x = x &+ UInt64(salt) &* 0xBF58_476D_1CE4_E5B9
        x ^= x >> 31
        x = x &* 0x94D0_49BB_1331_11EB
        x ^= x >> 29
        return Double(x % 10_000) / 10_000
    }

    /// Days with nothing at all, as when the phone stays at home. Only in
    /// older history, so charts show gaps but recent days are complete.
    static func isGap(_ day: DayKey, today: DayKey, calendar: Calendar) -> Bool {
        let offset = day.days(until: today, calendar: calendar)
        return offset > 14 && (offset % 17 == 0 || offset % 23 == 0)
    }

    /// Quiet days break the streak now and then. The last eleven days never
    /// are, so the streak on Today has something to show.
    static func isQuiet(_ day: DayKey, today: DayKey, calendar: Calendar) -> Bool {
        let offset = day.days(until: today, calendar: calendar)
        if offset == 12 { return true }
        if offset < 12 { return false }
        return noise(day, 9) < 0.12
    }

    static func blocks(on day: DayKey, today: DayKey, calendar: Calendar) -> [Block] {
        let weekday = calendar.component(.weekday, from: day.startDate(in: calendar))
        let n = noise(day, 1)
        if isQuiet(day, today: today, calendar: calendar) {
            return [Block(start: 12 * 60 + Int(n * 120), minutes: 12, bpm: 116, stepsPerMinute: 96)]
        }
        var blocks: [Block] = []
        if weekday != 1 {
            blocks.append(Block(start: 7 * 60 + 40 + Int(n * 25), minutes: 22 + Int(noise(day, 5) * 14), bpm: 118 + n * 6, stepsPerMinute: 108))
        }
        switch weekday {
        case 3, 5:
            blocks.append(Block(start: 17 * 60 + 30 + Int(noise(day, 2) * 40), minutes: 30 + Int(noise(day, 3) * 14), bpm: 152 + noise(day, 4) * 10, stepsPerMinute: 160))
        case 7:
            blocks.append(Block(start: 9 * 60 + 15 + Int(noise(day, 2) * 30), minutes: 55 + Int(noise(day, 3) * 20), bpm: 145 + noise(day, 4) * 8, stepsPerMinute: 162))
        case 2, 4:
            blocks.append(Block(start: 12 * 60 + 10 + Int(noise(day, 2) * 20), minutes: 42 + Int(noise(day, 3) * 10), bpm: 124 + noise(day, 4) * 10, stepsPerMinute: 14))
        default:
            blocks.append(Block(start: 15 * 60 + 30 + Int(noise(day, 2) * 90), minutes: 35 + Int(noise(day, 3) * 25), bpm: 117 + noise(day, 4) * 6, stepsPerMinute: 104))
        }
        return blocks
    }

    static func resting(on day: DayKey, today: DayKey, calendar: Calendar) -> Double {
        let offset = Double(day.days(until: today, calendar: calendar))
        if offset == 0 { return 52 }
        return (55 - sin(offset / 2.3) * 2 + (noise(day, 60) - 0.5) * 2).rounded()
    }

    static func variability(on day: DayKey, today: DayKey, calendar: Calendar) -> Double {
        let offset = Double(day.days(until: today, calendar: calendar))
        if offset == 0 { return 61 }
        return (52 + sin(offset / 2.3) * 6 + (noise(day, 61) - 0.5) * 6).rounded()
    }

    /// Heart rate for one minute of a sample day, and whether it's active
    /// (active minutes are read every minute, the rest every five).
    static func heartRate(minute: Int, blocks: [Block], resting: Double, seed: Double) -> (bpm: Double, active: Bool) {
        if let block = blocks.first(where: { minute >= $0.start && minute < $0.end }) {
            let into = Double(minute - block.start)
            let ramp = min(into / 4, 1)
            var bpm = 98 + (block.bpm - 98) * ramp + 4 * sin(into / 3 + seed * 6)
            if block.stepsPerMinute > 150, minute >= block.end - 3 { bpm += 11 }
            return (bpm.rounded(), true)
        }
        let m = Double(minute)
        if minute < 7 * 60 || minute >= 23 * 60 {
            return ((resting + 1 + 2 * sin(m / 47)).rounded(), false)
        }
        return ((resting + 18 + 7 * sin(m / 19 + seed * 4) + 3 * sin(m / 5)).rounded(), false)
    }

    static func hourlySteps(on day: DayKey, today: DayKey, calendar: Calendar, now: Date) -> [Date: Double] {
        guard !isGap(day, today: today, calendar: calendar) else { return [:] }
        let start = day.startDate(in: calendar)
        let blocks = Self.blocks(on: day, today: today, calendar: calendar)
        let quiet = isQuiet(day, today: today, calendar: calendar)
        var result: [Date: Double] = [:]
        for hour in 0..<24 {
            guard let hourStart = calendar.date(byAdding: .hour, value: hour, to: start), hourStart <= now else { continue }
            let elapsed = min(1, max(0, now.timeIntervalSince(hourStart) / 3_600))
            var steps = 0.0
            if hour >= 7 && hour < 23 {
                steps += ((quiet ? 110 : 230) + 220 * noise(day, 100 + hour)) * elapsed
            } else if hour == 6 || hour == 23 {
                steps += 40 * noise(day, 200 + hour) * elapsed
            }
            let elapsedMinute = hour * 60 + Int(60 * elapsed)
            for block in blocks {
                let from = max(block.start, hour * 60)
                let to = min(block.end, elapsedMinute)
                if to > from { steps += Double(to - from) * block.stepsPerMinute }
            }
            if steps >= 1 { result[hourStart] = steps.rounded() }
        }
        return result
    }

    /// Daily step totals for the last 400 days. Also seeds the walking plan.
    static func steps(calendar: Calendar, now: Date = .now) -> [DayKey: Double] {
        let today = DayKey(now, calendar: calendar)
        return totals(in: today.adding(days: -400, calendar: calendar)...today, today: today, calendar: calendar, now: now)
    }

    private static func totals(in days: ClosedRange<DayKey>, today: DayKey, calendar: Calendar, now: Date) -> [DayKey: Double] {
        var result: [DayKey: Double] = [:]
        for day in days.days(calendar: calendar) where day <= today {
            let hourly = hourlySteps(on: day, today: today, calendar: calendar, now: now)
            if !hourly.isEmpty { result[day] = hourly.values.reduce(0, +) }
        }
        return result
    }

    // MARK: HealthDataProviding

    func access() async -> HealthAccess { .requested }
    func requestAccess() async throws {}

    func dailyTotals(_ metric: ActivityMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double] {
        let now = Date.now
        let steps = Self.totals(in: days, today: DayKey(now, calendar: calendar), calendar: calendar, now: now)
        switch metric {
        case .steps: return steps
        case .distanceMetres: return steps.mapValues { ($0 * 0.76).rounded() }
        case .activeEnergyKilocalories: return steps.mapValues { ($0 * 0.043).rounded() }
        case .flightsClimbed: return steps.mapValues { ($0 / 1_100).rounded() }
        }
    }

    func hourlySteps(on day: DayKey, calendar: Calendar) async throws -> [Date: Double] {
        let now = Date.now
        return Self.hourlySteps(on: day, today: DayKey(now, calendar: calendar), calendar: calendar, now: now)
    }

    func externalWater(in interval: DateInterval) async throws -> [HydrationEntry] { [] }
    func saveWater(_ entry: HydrationEntry) async throws -> UUID { UUID() }
    func deleteWater(entryID: UUID) async throws {}

    /// A Watch-style night for every day. Stages shift a little night to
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
        let today = DayKey(.now, calendar: calendar)
        var result: [DayKey: Double] = [:]
        for day in days.days(calendar: calendar) where day <= today {
            switch metric {
            case .variability: result[day] = Self.variability(on: day, today: today, calendar: calendar)
            case .resting: result[day] = Self.resting(on: day, today: today, calendar: calendar)
            }
        }
        return result
    }

    func minuteHeartRate(in interval: DateInterval, calendar: Calendar) async throws -> [HeartRatePoint] {
        let now = Date.now
        let today = DayKey(now, calendar: calendar)
        let end = min(interval.end, now)
        var result: [HeartRatePoint] = []
        var day = DayKey(interval.start, calendar: calendar)
        while day.startDate(in: calendar) < end {
            let blocks = Self.blocks(on: day, today: today, calendar: calendar)
            let resting = Self.resting(on: day, today: today, calendar: calendar)
            let seed = Self.noise(day, 7)
            let dayStart = day.startDate(in: calendar)
            var minute = 0
            while minute < 24 * 60 {
                let time = dayStart.addingTimeInterval(Double(minute) * 60)
                if time >= end { break }
                let reading = Self.heartRate(minute: minute, blocks: blocks, resting: resting, seed: seed)
                if time >= interval.start { result.append(HeartRatePoint(date: time, bpm: reading.bpm)) }
                let nextBlock = blocks.map(\.start).filter { $0 > minute }.min() ?? Int.max
                minute = reading.active ? minute + 1 : min(minute + 5, nextBlock)
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return result
    }

    func age() async -> Int? { 29 }
}
#endif
