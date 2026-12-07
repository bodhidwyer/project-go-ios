import Foundation
import HealthKit
import ProjectGoKit

/// The only file in the app that imports HealthKit queries.
actor HealthKitService: HealthDataProviding {
    private let store = HKHealthStore()
    private let requestedKey = "health.accessRequested"

    // Computed rather than stored: HealthKit types aren't Sendable, so
    // static stored constants would trip Swift 6 isolation checking.
    private static var water: HKQuantityType { HKQuantityType(.dietaryWater) }
    private static var readTypes: Set<HKObjectType> { [
        HKQuantityType(.stepCount),
        HKQuantityType(.distanceWalkingRunning),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.flightsClimbed),
        water,
    ] }
    private static var shareTypes: Set<HKSampleType> { [water] }

    func access() async -> HealthAccess {
        guard HKHealthStore.isHealthDataAvailable() else { return .unavailable }
        do {
            let status = try await store.statusForAuthorizationRequest(toShare: Self.shareTypes, read: Self.readTypes)
            return status == .shouldRequest ? .notDetermined : .requested
        } catch {
            return UserDefaults.standard.bool(forKey: requestedKey) ? .requested : .notDetermined
        }
    }

    func requestAccess() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
        UserDefaults.standard.set(true, forKey: requestedKey)
    }

    func dailyTotals(_ metric: ActivityMetric, in days: ClosedRange<DayKey>, calendar: Calendar) async throws -> [DayKey: Double] {
        let (type, unit) = Self.descriptor(for: metric)
        let start = days.lowerBound.startDate(in: calendar)
        let end = days.upperBound.interval(in: calendar).end
        return try await sums(of: type, unit: unit, from: start, to: end, every: DateComponents(day: 1), calendar: calendar)
            .reduce(into: [:]) { result, pair in result[DayKey(pair.key, calendar: calendar)] = pair.value }
    }

    func hourlySteps(on day: DayKey, calendar: Calendar) async throws -> [Date: Double] {
        let interval = day.interval(in: calendar)
        return try await sums(of: HKQuantityType(.stepCount), unit: .count(), from: interval.start, to: interval.end, every: DateComponents(hour: 1), calendar: calendar)
    }

    func externalWater(in interval: DateInterval) async throws -> [HydrationEntry] {
        let datePredicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
        let notMine = NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: HKSource.default()))
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [datePredicate, notMine])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: Self.water, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let samples = try await descriptor.result(for: store)
        return samples.map { sample in
            HydrationEntry(
                id: sample.uuid,
                date: sample.startDate,
                millilitres: sample.quantity.doubleValue(for: .literUnit(with: .milli)),
                source: .health,
                healthSampleID: sample.uuid
            )
        }
    }

    func saveWater(_ entry: HydrationEntry) async throws -> UUID {
        // Sync identifier + increasing version makes HealthKit replace the
        // previous sample instead of adding a duplicate. That is what keeps
        // edits and retries from double counting.
        let sample = HKQuantitySample(
            type: Self.water,
            quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: entry.millilitres),
            start: entry.date,
            end: entry.date,
            metadata: [
                HKMetadataKeySyncIdentifier: entry.id.uuidString,
                HKMetadataKeySyncVersion: Int(Date().timeIntervalSince1970 * 1_000),
            ]
        )
        try await store.save(sample)
        return sample.uuid
    }

    func deleteWater(entryID: UUID) async throws {
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [entryID.uuidString])
        _ = try await store.deleteObjects(of: Self.water, predicate: predicate)
    }

    // MARK: Private

    private static func descriptor(for metric: ActivityMetric) -> (HKQuantityType, HKUnit) {
        switch metric {
        case .steps: (HKQuantityType(.stepCount), .count())
        case .distanceMetres: (HKQuantityType(.distanceWalkingRunning), .meter())
        case .activeEnergyKilocalories: (HKQuantityType(.activeEnergyBurned), .kilocalorie())
        case .flightsClimbed: (HKQuantityType(.flightsClimbed), .count())
        }
    }

    /// Uses a statistics collection query so HealthKit de-duplicates iPhone
    /// and Watch steps for us, instead of summing raw samples (which would
    /// double count anyone who carries both).
    private func sums(of type: HKQuantityType, unit: HKUnit, from start: Date, to end: Date, every interval: DateComponents, calendar: Calendar) async throws -> [Date: Double] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: predicate),
            options: .cumulativeSum,
            anchorDate: calendar.startOfDay(for: start),
            intervalComponents: interval
        )
        let collection = try await query.result(for: store)
        var result: [Date: Double] = [:]
        for statistics in collection.statistics() where statistics.startDate >= start && statistics.startDate < end {
            if let sum = statistics.sumQuantity() {
                result[statistics.startDate] = sum.doubleValue(for: unit)
            }
        }
        return result
    }
}
