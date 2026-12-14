import CoreLocation
import Foundation
import HealthKit

/// The HealthKit half of a walk recorded on the iPhone (iOS 26 workout
/// sessions): a walking workout that keeps Stride running while the phone
/// is locked, and is saved to Apple Health with its route when it ends.
///
/// Built like the Watch's `ZoneWalkWorkout`: HealthKit calls the delegates
/// on its own queues, so the session sits behind a lock and plain values go
/// out through `onEvent`, which hops to the main actor itself.
final class PhoneWalkWorkout: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate, @unchecked Sendable {
    enum Event: Sendable {
        case paused
        case resumed
        /// `saved` is false when Health refused the workout, usually because
        /// Stride isn't allowed to write workouts.
        case finished(saved: Bool)
        case failed
    }

    enum Failure: Error {
        case healthUnavailable
    }

    /// A location fix as plain values, so it can cross from the main actor
    /// to HealthKit without sharing a `CLLocation`.
    struct Fix: Sendable {
        var latitude: Double
        var longitude: Double
        var altitude: Double
        var horizontalAccuracy: Double
        var verticalAccuracy: Double
        var course: Double
        var speed: Double
        var timestamp: Date

        init(_ location: CLLocation) {
            latitude = location.coordinate.latitude
            longitude = location.coordinate.longitude
            altitude = location.altitude
            horizontalAccuracy = location.horizontalAccuracy
            verticalAccuracy = location.verticalAccuracy
            course = location.course
            speed = location.speed
            timestamp = location.timestamp
        }

        var location: CLLocation {
            CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
                altitude: altitude,
                horizontalAccuracy: horizontalAccuracy,
                verticalAccuracy: verticalAccuracy,
                course: course,
                speed: speed,
                timestamp: timestamp
            )
        }
    }

    /// Set once, before the first walk, and only read afterwards.
    var onEvent: (@Sendable (Event) -> Void)?

    private let store = HKHealthStore()
    private let lock = NSLock()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var routeBuilder: HKWorkoutRouteBuilder?
    private var isWrappingUp = false
    private var keepsWorkout = true

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    var isActive: Bool { lock.withLock { session != nil } }

    /// Asks to save walking workouts and their routes. Reading them back is
    /// what route history asks for separately.
    func requestAccess() async throws {
        guard Self.isAvailable else { throw Failure.healthUnavailable }
        try await store.requestAuthorization(
            toShare: [HKObjectType.workoutType(), HKSeriesType.workoutRoute()],
            read: [HKObjectType.workoutType(), HKSeriesType.workoutRoute(), HKQuantityType(.activeEnergyBurned)]
        )
    }

    /// Starts an outdoor walking workout and returns the moment it began.
    func start() async throws -> Date {
        guard Self.isAvailable else { throw Failure.healthUnavailable }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .walking
        configuration.locationType = .outdoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        let source = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        // The phone already counts its own steps. Stride never writes step
        // samples, so the workout leaves them out.
        source.disableCollection(for: HKQuantityType(.stepCount))
        builder.dataSource = source
        session.delegate = self
        builder.delegate = self
        // Made from the workout builder, so finishing the workout saves the
        // route with it (Apple's advice for routes that end while locked).
        let route = builder.seriesBuilder(for: HKSeriesType.workoutRoute()) as? HKWorkoutRouteBuilder
        lock.withLock {
            self.session = session
            self.builder = builder
            self.routeBuilder = route
            isWrappingUp = false
            keepsWorkout = true
        }
        session.prepare()
        let start = Date()
        session.startActivity(with: start)
        do {
            try await builder.beginCollection(at: start)
        } catch {
            lock.withLock { isWrappingUp = true }
            session.end()
            builder.discardWorkout()
            clear()
            throw error
        }
        return start
    }

    /// Picks up a walk that was running when Stride was closed or crashed.
    /// Returns the start date, or nil when there's nothing to recover.
    func recover() async -> Date? {
        guard Self.isAvailable else { return nil }
        // Throws when no walk was running, which is the usual case.
        guard let session = try? await store.recoverActiveWorkoutSession() else { return nil }
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: session.workoutConfiguration)
        session.delegate = self
        builder.delegate = self
        let route = builder.seriesBuilder(for: HKSeriesType.workoutRoute()) as? HKWorkoutRouteBuilder
        lock.withLock {
            self.session = session
            self.builder = builder
            self.routeBuilder = route
            isWrappingUp = false
            keepsWorkout = true
        }
        return builder.startDate ?? session.startDate
    }

    func pause() {
        lock.withLock { session }?.pause()
    }

    func resume() {
        lock.withLock { session }?.resume()
    }

    /// Adds location fixes to the route. Fixes that HealthKit refuses (the
    /// phone is locked and Health is protected) are dropped; the summary in
    /// Stride still has them.
    func addRoute(_ fixes: [Fix]) async {
        guard !fixes.isEmpty, let route = lock.withLock({ routeBuilder }) else { return }
        try? await route.insertRouteData(fixes.map(\.location))
    }

    /// Ends the walk and saves it. The session moves to stopped, and the
    /// delegate then saves the workout and sends `.finished`.
    func finish() {
        lock.withLock { session }?.stopActivity(with: .now)
    }

    /// Ends the walk without saving anything to Health.
    func discard() {
        let session: HKWorkoutSession? = lock.withLock {
            keepsWorkout = false
            return self.session
        }
        session?.stopActivity(with: .now)
    }

    // MARK: HKWorkoutSessionDelegate

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        switch toState {
        case .paused: onEvent?(.paused)
        case .running where fromState == .paused: onEvent?(.resumed)
        case .stopped, .ended: Task { await self.wrapUp(at: date) }
        default: break
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        onEvent?(.failed)
    }

    // MARK: HKLiveWorkoutBuilderDelegate

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {}

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    // MARK: Ending

    private func wrapUp(at date: Date) async {
        let claimed: (HKWorkoutSession, HKLiveWorkoutBuilder, Bool)? = lock.withLock {
            guard !isWrappingUp, let session, let builder else { return nil }
            isWrappingUp = true
            return (session, builder, keepsWorkout)
        }
        guard let claimed else { return }
        let (session, builder, keep) = claimed
        var saved = false
        if keep {
            do {
                try await builder.endCollection(at: date)
                saved = try await builder.finishWorkout() != nil
            } catch {
                builder.discardWorkout()
            }
        } else {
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
            routeBuilder = nil
            isWrappingUp = false
        }
    }
}
