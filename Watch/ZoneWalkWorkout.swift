import Foundation
import HealthKit

/// The HealthKit half of a zone walk: a walking workout on the Watch that
/// streams heart rate and saves the walk to Apple Health when it ends.
///
/// HealthKit calls its delegates on its own queues, so this class isn't tied
/// to the main actor. It keeps the session behind a lock and hands plain
/// values to `onEvent`, which hops to the main actor itself.
final class ZoneWalkWorkout: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate, @unchecked Sendable {
    enum Event: Sendable {
        case heartRate(Double, Date)
        case finished(saved: Bool)
        case failed
    }

    enum Failure: Error {
        case healthUnavailable
    }

    /// Set once, before the first walk, and only read afterwards.
    var onEvent: (@Sendable (Event) -> Void)?

    private let store = HKHealthStore()
    private let lock = NSLock()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var isWrappingUp = false

    private static var heartRate: HKQuantityType { HKQuantityType(.heartRate) }
    private static var beatsPerMinute: HKUnit { HKUnit.count().unitDivided(by: .minute()) }

    func requestAccess() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw Failure.healthUnavailable }
        try await store.requestAuthorization(
            toShare: [HKObjectType.workoutType()],
            read: [Self.heartRate, HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning)]
        )
    }

    /// Starts a walking workout and returns the moment it began.
    func start(indoor: Bool) async throws -> Date {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .walking
        configuration.locationType = indoor ? .indoor : .outdoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        let source = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        // The Watch already counts steps on its own. Stride never writes
        // step samples, so the workout leaves them out.
        source.disableCollection(for: HKQuantityType(.stepCount))
        builder.dataSource = source
        session.delegate = self
        builder.delegate = self
        lock.withLock {
            self.session = session
            self.builder = builder
            isWrappingUp = false
        }
        let start = Date()
        session.startActivity(with: start)
        do {
            try await builder.beginCollection(at: start)
        } catch {
            // Claim the wrap-up first so the ended callback doesn't try to
            // save a walk that never started.
            lock.withLock { isWrappingUp = true }
            session.end()
            builder.discardWorkout()
            clear()
            throw error
        }
        return start
    }

    /// Stops the walk. The session moves to stopped, and the delegate then
    /// saves the workout and sends `.finished`.
    func stop() {
        let session = lock.withLock { self.session }
        session?.stopActivity(with: .now)
    }

    // MARK: HKWorkoutSessionDelegate

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .stopped || toState == .ended else { return }
        Task { await self.wrapUp(at: date) }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        onEvent?(.failed)
    }

    // MARK: HKLiveWorkoutBuilderDelegate

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let type = Self.heartRate
        guard collectedTypes.contains(type),
              let statistics = workoutBuilder.statistics(for: type),
              let quantity = statistics.mostRecentQuantity() else { return }
        let date = statistics.mostRecentQuantityDateInterval()?.end ?? Date()
        onEvent?(.heartRate(quantity.doubleValue(for: Self.beatsPerMinute), date))
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    // MARK: Ending

    /// Ends collection, saves the workout and ends the session. Runs once
    /// per walk, whichever state change gets here first.
    private func wrapUp(at date: Date) async {
        let claimed: (HKWorkoutSession, HKLiveWorkoutBuilder)? = lock.withLock {
            guard !isWrappingUp, let session, let builder else { return nil }
            isWrappingUp = true
            return (session, builder)
        }
        guard let claimed else { return }
        let session = claimed.0
        let builder = claimed.1
        var saved = false
        do {
            try await builder.endCollection(at: date)
            saved = try await builder.finishWorkout() != nil
        } catch {
            builder.discardWorkout()
        }
        session.end()
        clear()
        onEvent?(.finished(saved: saved))
    }

    private func clear() {
        lock.withLock {
            session = nil
            builder = nil
            isWrappingUp = false
        }
    }
}
