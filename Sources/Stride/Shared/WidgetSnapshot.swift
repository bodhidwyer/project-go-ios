import Foundation
import ProjectGoKit

/// What the app last knew, written to the shared app group so widgets,
/// Siri and Shortcuts can answer without opening the app.
///
/// Values are tied to `day`. A snapshot from yesterday says nothing about
/// today, so readers check the day before trusting a number.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    var day: DayKey
    var steps: Double?
    var stepGoal: Int
    var waterMillilitres: Double
    var waterGoal: Double
    var streak: Int
    var streakAtRisk: Bool
    var planTarget: Int?
    var themeID: String
    var volumeUnit: VolumeUnit
    var updatedAt: Date
    /// Today's scores and the one-line read of the day. Older snapshots
    /// don't have them, so they decode as nil.
    var sleepScore: Int? = nil
    var recoveryScore: Int? = nil
    var strainScore: Int? = nil
    var brief: String? = nil
    var distanceMetres: Int? = nil
    var activeEnergyKilocalories: Int? = nil
    var flights: Int? = nil
    var averageSteps: Int? = nil
    /// Whether Stride Plus is unlocked. Plus widgets show a lock otherwise.
    var isPlus: Bool? = nil
    /// Steps for the last seven days, oldest first, today last.
    var weekSteps: [Int?]? = nil
    /// Resting and maximum heart rate for the Watch's zone walks.
    var restingHeartRate: Double? = nil
    var maxHeartRate: Double? = nil
    var heartRateIsEstimated: Bool? = nil

    static let placeholder = WidgetSnapshot(
        day: DayKey(.now), steps: nil, stepGoal: GoalLimits.defaultSteps,
        waterMillilitres: 0, waterGoal: GoalLimits.defaultWaterMillilitres,
        streak: 0, streakAtRisk: false, planTarget: nil,
        themeID: "night", volumeUnit: .millilitres, updatedAt: .now
    )

    /// The snapshot as it applies to `today`: yesterday's totals reset, goals
    /// and settings carry over.
    func rolled(to today: DayKey, calendar: Calendar = .current) -> WidgetSnapshot {
        guard day != today else { return self }
        var copy = self
        copy.day = today
        copy.steps = nil
        copy.waterMillilitres = 0
        // A streak that ended yesterday is still alive until today ends.
        let yesterday = today.adding(days: -1, calendar: calendar)
        if day == yesterday {
            copy.streakAtRisk = streak > 0
        } else {
            copy.streak = 0
            copy.streakAtRisk = false
        }
        copy.planTarget = nil
        copy.sleepScore = nil
        copy.recoveryScore = nil
        copy.strainScore = nil
        copy.brief = nil
        copy.distanceMetres = nil
        copy.activeEnergyKilocalories = nil
        copy.flights = nil
        return copy
    }
}

/// Reads and writes shared state in the app group. Kept small on purpose:
/// app group defaults are fine for a few hundred bytes.
enum SharedStore {
    private static let snapshotKey = "widget.snapshot.v1"
    private static let pendingKey = "water.pending.v1"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppConfiguration.appGroup)
    }

    static func loadSnapshot() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: snapshotKey)
    }

    /// Water logged from a widget or Siri while the app wasn't running.
    /// The app moves these into its own store the next time it's active.
    struct PendingWater: Codable, Equatable, Sendable {
        let id: UUID
        let millilitres: Double
        let date: Date
    }

    static func enqueueWater(millilitres: Double, at date: Date = .now) {
        var queue = pendingWater()
        queue.append(PendingWater(id: UUID(), millilitres: millilitres, date: date))
        if let data = try? JSONEncoder().encode(queue) {
            defaults?.set(data, forKey: pendingKey)
        }
    }

    static func pendingWater() -> [PendingWater] {
        guard let data = defaults?.data(forKey: pendingKey) else { return [] }
        return (try? JSONDecoder().decode([PendingWater].self, from: data)) ?? []
    }

    /// Removes and returns the queue in one go.
    static func takePendingWater() -> [PendingWater] {
        let queue = pendingWater()
        defaults?.removeObject(forKey: pendingKey)
        return queue
    }
}
