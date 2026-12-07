import Foundation
import HealthKit

/// The Watch talks to its own copy of Apple Health, which syncs with the
/// iPhone. Water logged here is saved straight to Health and the iPhone app
/// picks it up on its next import, so the two never need to agree on IDs.
actor WatchHealth {
    private let store = HKHealthStore()

    private static var steps: HKQuantityType { HKQuantityType(.stepCount) }
    private static var water: HKQuantityType { HKQuantityType(.dietaryWater) }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAccess() async throws {
        guard isAvailable else { return }
        try await store.requestAuthorization(toShare: [Self.water], read: [Self.steps, Self.water])
    }

    func todaySteps(now: Date = .now) async -> Double? {
        await todaySum(Self.steps, unit: .count(), now: now)
    }

    func todayWaterMillilitres(now: Date = .now) async -> Double? {
        await todaySum(Self.water, unit: .literUnit(with: .milli), now: now)
    }

    func logWater(millilitres: Double, at date: Date = .now) async throws {
        let id = UUID().uuidString
        let sample = HKQuantitySample(
            type: Self.water,
            quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: millilitres),
            start: date,
            end: date,
            metadata: [
                HKMetadataKeySyncIdentifier: "watch-\(id)",
                HKMetadataKeySyncVersion: 1,
            ]
        )
        try await store.save(sample)
    }

    private func todaySum(_ type: HKQuantityType, unit: HKUnit, now: Date) async -> Double? {
        guard isAvailable else { return nil }
        let start = Calendar.current.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: predicate),
            options: .cumulativeSum
        )
        guard let statistics = try? await descriptor.result(for: store) else { return nil }
        return statistics.sumQuantity()?.doubleValue(for: unit)
    }
}
