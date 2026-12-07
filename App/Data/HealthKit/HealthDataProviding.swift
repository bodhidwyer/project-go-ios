import Foundation
import ProjectGoKit

enum ActivityMetric: CaseIterable, Sendable {
    case steps, distanceMetres, activeEnergyKilocalories, flightsClimbed
}

enum HealthAccess: Equatable, Sendable {
    /// HealthKit doesn't exist on this device (e.g. some iPads).
    case unavailable
    /// We haven't asked yet.
    case notDetermined
    /// We've asked. HealthKit never tells apps whether *read* access was
    /// granted, so this only means the sheet was shown. Empty results after
    /// this point may mean "no data" or "denied" and the UI says so gently.
    case requested
}

/// Everything the app needs from Apple Health. Views and stores depend on
/// this protocol, never on HealthKit, so previews and tests use fixtures.
protocol HealthDataProviding: Sendable {
    func access() async -> HealthAccess
    func requestAccess() async throws

    /// Daily sums. Days with no samples are absent from the result, which
    /// is how "no data" stays distinct from "zero".
    func dailyTotals(_ metric: ActivityMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double]

    /// Hourly step sums for one day, keyed by hour start.
    func hourlySteps(on day: DayKey, calendar: Calendar) async throws -> [Date: Double]

    /// Water written by *other* apps in the interval. Our own samples are
    /// excluded; the local store is already their source of truth.
    func externalWater(in interval: DateInterval) async throws -> [HydrationEntry]

    /// Saves or replaces our sample for `entry`. Idempotent: calling twice
    /// leaves one sample. Returns the HealthKit sample UUID.
    @discardableResult
    func saveWater(_ entry: HydrationEntry) async throws -> UUID

    func deleteWater(entryID: UUID) async throws
}
