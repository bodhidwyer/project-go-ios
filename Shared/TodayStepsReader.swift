import Foundation
import HealthKit

/// Today's step total straight from Apple Health, for the widget and Siri.
/// Returns nil when Health is unavailable, locked (the phone hasn't been
/// unlocked since restart) or access was never requested; callers then fall
/// back to the app's last snapshot.
enum TodayStepsReader {
    static func read(now: Date = .now, calendar: Calendar = .current) async -> Double? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        let store = HKHealthStore()
        let start = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: predicate),
            options: .cumulativeSum
        )
        do {
            let statistics = try await descriptor.result(for: store)
            return statistics?.sumQuantity()?.doubleValue(for: .count())
        } catch {
            return nil
        }
    }
}

/// Today's water from Apple Health, all sources. Used by Watch complications.
enum TodayWaterReader {
    static func read(now: Date = .now, calendar: Calendar = .current) async -> Double? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        let store = HKHealthStore()
        let start = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.dietaryWater), predicate: predicate),
            options: .cumulativeSum
        )
        guard let statistics = try? await descriptor.result(for: store) else { return nil }
        return statistics.sumQuantity()?.doubleValue(for: .literUnit(with: .milli))
    }
}
