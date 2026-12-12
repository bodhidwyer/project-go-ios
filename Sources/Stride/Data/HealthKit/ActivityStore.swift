import Foundation
import Observation
import ProjectGoKit

/// Today's activity plus recent history, loaded from Apple Health.
@MainActor
@Observable
final class ActivityStore {
    enum LoadState: Equatable { case idle, loading, loaded, failed(String) }

    /// Steps by hour and the day's other totals.
    struct DayDetail: Equatable {
        var hourlySteps: [Date: Double] = [:]
        var distanceMetres: Double?
        var energy: Double?
        var flights: Double?
    }

    private(set) var state: LoadState = .idle
    private(set) var access: HealthAccess

    private(set) var todaySteps: Double?
    private(set) var todayDistanceMetres: Double?
    private(set) var todayEnergy: Double?
    private(set) var todayFlights: Double?
    private(set) var hourlySteps: [Date: Double] = [:]
    /// Daily steps for the last `historyDays`. Missing days have no data.
    private(set) var dailySteps: [DayKey: Double] = [:]
    /// Detail for earlier days, loaded when someone opens one on Today.
    private(set) var pastDays: [DayKey: DayDetail] = [:]

    let historyDays = 800
    private let health: HealthDataProviding
    private let calendar: Calendar

    /// `access` lets sample data start in the "already asked" state, so the
    /// Health prompt never flashes up while the first load runs.
    init(health: HealthDataProviding, calendar: Calendar = .current, access: HealthAccess = .notDetermined) {
        self.health = health
        self.calendar = calendar
        self.access = access
    }

    var today: DayKey { DayKey(.now, calendar: calendar) }

    /// True from launch until the first load lands, when Health is
    /// connected. Screens hold back "no steps" and "no data" lines until
    /// then, because for a second or two they wouldn't be true. A failed
    /// load ends the wait too, so the error can show.
    var isFirstLoadPending: Bool {
        guard access == .requested, todaySteps == nil else { return false }
        if case .failed = state { return false }
        return true
    }

    /// Steps on a day. Today counts from zero once Health is connected;
    /// other days without data stay empty.
    func steps(on day: DayKey) -> Double? {
        day == today ? todaySteps : dailySteps[day]
    }

    func detail(on day: DayKey) -> DayDetail? {
        guard day != today else {
            return DayDetail(hourlySteps: hourlySteps, distanceMetres: todayDistanceMetres, energy: todayEnergy, flights: todayFlights)
        }
        return pastDays[day]
    }

    func requestAccess() async {
        do {
            try await health.requestAccess()
        } catch {
            state = .failed("Apple Health couldn't be opened.")
        }
        await refresh()
    }

    func refresh() async {
        access = await health.access()
        guard access == .requested else { return }
        state = .loading
        let today = self.today
        let historyRange = today.adding(days: -historyDays, calendar: calendar)...today
        do {
            async let steps = health.dailyTotals(.steps, in: historyRange, calendar: calendar)
            async let distance = health.dailyTotals(.distanceMetres, in: today...today, calendar: calendar)
            async let energy = health.dailyTotals(.activeEnergyKilocalories, in: today...today, calendar: calendar)
            async let flights = health.dailyTotals(.flightsClimbed, in: today...today, calendar: calendar)
            async let hourly = health.hourlySteps(on: today, calendar: calendar)

            dailySteps = try await steps
            // Today with no samples yet is a genuine zero once access was
            // requested: the phone counts steps whenever it's carried.
            todaySteps = dailySteps[today] ?? 0
            todayDistanceMetres = (try await distance)[today]
            todayEnergy = (try await energy)[today]
            todayFlights = (try await flights)[today]
            hourlySteps = try await hourly
            // Yesterday may have been "today" when it was cached.
            pastDays[today.adding(days: -1, calendar: calendar)] = nil
            state = .loaded
        } catch {
            state = .failed("Couldn't read from Apple Health.")
        }
    }

    /// Loads an earlier day's detail the first time it's opened.
    func loadDay(_ day: DayKey, force: Bool = false) async {
        guard access == .requested, day < today, force || pastDays[day] == nil else { return }
        do {
            async let hourly = health.hourlySteps(on: day, calendar: calendar)
            async let distance = health.dailyTotals(.distanceMetres, in: day...day, calendar: calendar)
            async let energy = health.dailyTotals(.activeEnergyKilocalories, in: day...day, calendar: calendar)
            async let flights = health.dailyTotals(.flightsClimbed, in: day...day, calendar: calendar)
            let detail = DayDetail(
                hourlySteps: try await hourly,
                distanceMetres: (try await distance)[day],
                energy: (try await energy)[day],
                flights: (try await flights)[day]
            )
            pastDays[day] = detail
        } catch {
            // The cards show dashes for anything that didn't load.
        }
    }
}

extension ActivityStore {
    /// The step streak as every screen shows it: recorded days against the
    /// goal each day had at the time.
    func streak(goals: GoalHistory) -> StreakSummary {
        StreakCalculator.summarise(
            completedDays: StreakCalculator.completedDays(values: dailySteps, goals: goals),
            today: today,
            calendar: calendar
        )
    }

    func streak(goalForDay: (DayKey) -> Int, graceDay: DayKey? = nil) -> StreakSummary {
        var completed = Set(dailySteps.compactMap { day, value in
            GoalProgress(value: value, goal: Double(goalForDay(day))).isComplete ? day : nil
        })
        if let graceDay { completed.insert(graceDay) }
        return StreakCalculator.summarise(completedDays: completed, today: today, calendar: calendar)
    }
}
