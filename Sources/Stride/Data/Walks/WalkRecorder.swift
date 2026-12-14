import ActivityKit
import AVFoundation
import CoreLocation
import Foundation
import Observation
import ProjectGoKit
import StrideShared

/// Records a walk on the iPhone: GPS route, distance, splits, a spoken cue
/// at each kilometre or mile, the Lock Screen Live Activity, and a walking
/// workout saved to Apple Health when it ends.
///
/// The route rules (which fixes count, where splits fall) live in
/// `WalkTrack` in ProjectGoKit, with tests. This class only wires the
/// system services together.
@MainActor
@Observable
final class WalkRecorder: NSObject {
    enum Phase: Equatable {
        case idle
        /// 3, 2, 1 before the walk starts.
        case countdown(Int)
        case running
        case paused
        case saving
        case finished
    }

    /// What's left on screen after a walk ends.
    struct Summary: Equatable {
        var startedAt: Date
        var seconds: TimeInterval
        var metres: Double
        var splits: [WalkSplit]
        var route: [RouteSample]
        var unit: DistanceUnit
        /// False when Health didn't take the workout (no permission, or no
        /// Health on this device). The walk still shows here.
        var savedToHealth: Bool
    }

    private(set) var phase: Phase = .idle
    private(set) var track = WalkTrack(unit: .kilometres)
    private(set) var summary: Summary?
    private(set) var lastSplit: WalkSplit?
    private(set) var startedAt: Date?
    /// Location is off for Stride, or set to approximate.
    private(set) var locationProblem: LocationProblem?
    /// Health said no to the workout session. GPS recording still works.
    private(set) var healthUnavailable = false

    enum LocationProblem: Equatable {
        case denied
        case approximate
    }

    /// Speak each finished kilometre or mile. Remembered between walks.
    var speaksSplits: Bool {
        didSet { UserDefaults.standard.set(speaksSplits, forKey: Self.speakKey) }
    }

    @ObservationIgnored private let workout = PhoneWalkWorkout()
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let speech = AVSpeechSynthesizer()
    @ObservationIgnored private var backgroundSession: CLBackgroundActivitySession?
    @ObservationIgnored private var countdownTask: Task<Void, Never>?
    /// Looked up by id each time rather than holding the `Activity`, so no
    /// activity object is shared across actors (as in LiveActivityService).
    @ObservationIgnored private var activityID: String?
    @ObservationIgnored private var lastActivityUpdate = Date.distantPast
    @ObservationIgnored private var pendingRoute: [PhoneWalkWorkout.Fix] = []
    @ObservationIgnored private var onFinish: ((Summary) -> Void)?

    /// Active seconds banked before the current running stretch.
    private var banked: TimeInterval = 0
    /// When the current running stretch began; nil while paused.
    private var runningSince: Date?

    private static let speakKey = "walk.speakSplits"
    private static let inProgressKey = "walk.inProgress"

    override init() {
        speaksSplits = UserDefaults.standard.object(forKey: Self.speakKey) as? Bool ?? true
        super.init()
        speech.delegate = self
        manager.delegate = self
        manager.activityType = .fitness
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.pausesLocationUpdatesAutomatically = false
        workout.onEvent = { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }
    }

    var isRecording: Bool {
        switch phase {
        case .countdown, .running, .paused: true
        default: false
        }
    }

    /// Seconds of walking, pauses left out.
    func activeSeconds(at date: Date = .now) -> TimeInterval {
        banked + (runningSince.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    var paceText: String? {
        let pace = WalkPace.secondsPerUnit(metres: track.distanceMetres, seconds: activeSeconds(), unit: track.unit)
        return WalkPace.clock(pace).map { "\($0) /\(track.unit.symbol)" }
    }

    var distanceText: String { Self.distance(track.distanceMetres, unit: track.unit) }

    static func distance(_ metres: Double, unit: DistanceUnit) -> String {
        unit.fromMetres(metres).formatted(.number.precision(.fractionLength(2))) + " " + unit.symbol
    }

    // MARK: Starting

    /// Asks for location and Health, then counts down and starts.
    /// `onFinish` runs once with the summary when the walk is saved.
    func begin(unit: DistanceUnit, onFinish: @escaping (Summary) -> Void) {
        guard phase == .idle || phase == .finished else { return }
        self.onFinish = onFinish
        summary = nil
        lastSplit = nil
        track = WalkTrack(unit: unit)
        locationProblem = nil
        switch manager.authorizationStatus {
        case .denied, .restricted:
            locationProblem = .denied
            return
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            break
        }
        countdownTask?.cancel()
        countdownTask = Task { [weak self] in
            // Health's sheet shows once; after that this returns straight away.
            try? await self?.workout.requestAccess()
            for count in stride(from: 3, through: 1, by: -1) {
                guard let self, !Task.isCancelled else { return }
                self.phase = .countdown(count)
                try? await Task.sleep(for: .seconds(1))
            }
            guard let self, !Task.isCancelled else { return }
            await self.startRecording()
        }
    }

    func cancelCountdown() {
        countdownTask?.cancel()
        countdownTask = nil
        if case .countdown = phase { phase = .idle }
    }

    private func startRecording() async {
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            locationProblem = .denied
            phase = .idle
            return
        }
        let start: Date
        do {
            start = try await workout.start()
            healthUnavailable = false
        } catch {
            // No Health, or the session was refused: record GPS only.
            start = .now
            healthUnavailable = true
        }
        startedAt = start
        banked = 0
        runningSince = start
        phase = .running
        UserDefaults.standard.set(start.timeIntervalSince1970, forKey: Self.inProgressKey)
        startLocation()
        startActivity()
    }

    /// After Stride was closed mid-walk, picks the workout back up so it can
    /// be ended and saved. The route before the restart stays in Health.
    func recoverIfNeeded(unit: DistanceUnit) async {
        guard phase == .idle, UserDefaults.standard.object(forKey: Self.inProgressKey) != nil else { return }
        guard let start = await workout.recover() else {
            UserDefaults.standard.removeObject(forKey: Self.inProgressKey)
            return
        }
        track = WalkTrack(unit: unit)
        startedAt = start
        banked = 0
        runningSince = start
        phase = .running
        startLocation()
        startActivity()
    }

    // MARK: During

    func pause() {
        guard phase == .running else { return }
        banked = activeSeconds()
        runningSince = nil
        phase = .paused
        workout.pause()
        updateActivity(force: true)
    }

    func resume() {
        guard phase == .paused else { return }
        runningSince = .now
        track.resume()
        phase = .running
        workout.resume()
        updateActivity(force: true)
    }

    /// Ends and saves the walk.
    func finish() {
        guard phase == .running || phase == .paused else { return }
        banked = activeSeconds()
        runningSince = nil
        phase = .saving
        stopLocation()
        if workout.isActive {
            let route = pendingRoute
            pendingRoute = []
            Task {
                await workout.addRoute(route)
                workout.finish()
            }
        } else {
            complete(saved: false)
        }
    }

    /// Ends the walk and throws it away.
    func discard() {
        guard isRecording else { return }
        cancelCountdown()
        stopLocation()
        pendingRoute = []
        if workout.isActive { workout.discard() }
        reset()
    }

    /// Back to the start screen after looking at a summary.
    func close() {
        guard phase == .finished else { return }
        summary = nil
        phase = .idle
    }

    private func handle(_ event: PhoneWalkWorkout.Event) {
        switch event {
        case .paused:
            // Paused from the Lock Screen or Siri rather than in Stride.
            if phase == .running { pause() }
        case .resumed:
            if phase == .paused { resume() }
        case .finished(let saved):
            if phase == .saving || isRecording { complete(saved: saved) }
        case .failed:
            healthUnavailable = true
        }
    }

    private func complete(saved: Bool) {
        let result = Summary(
            startedAt: startedAt ?? .now,
            seconds: banked,
            metres: track.distanceMetres,
            splits: track.splits,
            route: track.route,
            unit: track.unit,
            savedToHealth: saved
        )
        endActivity()
        UserDefaults.standard.removeObject(forKey: Self.inProgressKey)
        summary = result
        phase = .finished
        onFinish?(result)
        onFinish = nil
    }

    private func reset() {
        endActivity()
        UserDefaults.standard.removeObject(forKey: Self.inProgressKey)
        banked = 0
        runningSince = nil
        startedAt = nil
        track = WalkTrack(unit: track.unit)
        phase = .idle
    }

    // MARK: Location

    private func startLocation() {
        // Keeps updates coming with the phone locked, under When In Use,
        // and shows the blue location pill while the walk runs.
        backgroundSession = CLBackgroundActivitySession()
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        if manager.accuracyAuthorization == .reducedAccuracy { locationProblem = .approximate }
    }

    private func stopLocation() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        backgroundSession?.invalidate()
        backgroundSession = nil
    }

    private func receive(_ locations: [CLLocation]) {
        guard phase == .running else { return }
        var kept: [PhoneWalkWorkout.Fix] = []
        for location in locations {
            let sample = RouteSample(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                horizontalAccuracy: location.horizontalAccuracy,
                timestamp: location.timestamp
            )
            let before = track.route.count
            let split = track.add(sample, elapsed: activeSeconds(at: location.timestamp))
            if track.route.count > before { kept.append(PhoneWalkWorkout.Fix(location)) }
            if let split { announce(split) }
        }
        pendingRoute.append(contentsOf: kept)
        // Hand the route to Health in batches rather than per fix.
        if pendingRoute.count >= 20, workout.isActive {
            let batch = pendingRoute
            pendingRoute = []
            Task { await workout.addRoute(batch) }
        }
        updateActivity(force: false)
    }

    // MARK: Splits

    private func announce(_ split: WalkSplit) {
        lastSplit = split
        Haptics.celebrate()
        guard speaksSplits else { return }
        let session = AVAudioSession.sharedInstance()
        // Lowers music or a podcast for the sentence, then gives it back.
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: WalkPace.announcement(for: split, unit: track.unit))
        speech.speak(utterance)
    }

    fileprivate func speechEnded() {
        guard !speech.isSpeaking else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: Live Activity

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // One walk activity at a time: end the Tools step-progress one.
        let older = Set(Activity<StrideActivityAttributes>.activities.map(\.id))
        if !older.isEmpty {
            Task {
                for running in Activity<StrideActivityAttributes>.activities where older.contains(running.id) {
                    await running.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
        activityID = (try? Activity.request(
            attributes: StrideActivityAttributes(title: "Walk"),
            content: ActivityContent(state: activityState(), staleDate: nil)
        ))?.id
        lastActivityUpdate = .now
    }

    private func updateActivity(force: Bool) {
        guard let activityID else { return }
        // Live Activities have an update budget; every 10 s is plenty for
        // distance, and the timer runs on its own.
        guard force || Date.now.timeIntervalSince(lastActivityUpdate) >= 10 else { return }
        lastActivityUpdate = .now
        let content = ActivityContent(state: activityState(), staleDate: nil)
        Task {
            for running in Activity<StrideActivityAttributes>.activities where running.id == activityID {
                await running.update(content)
            }
        }
    }

    private func endActivity() {
        guard let activityID else { return }
        self.activityID = nil
        let content = ActivityContent(state: activityState(), staleDate: nil)
        Task {
            for running in Activity<StrideActivityAttributes>.activities where running.id == activityID {
                await running.end(content, dismissalPolicy: .after(.now.addingTimeInterval(15 * 60)))
            }
        }
    }

    private func activityState() -> StrideActivityAttributes.ContentState {
        let now = Date.now
        // The timer counts from an effective start, so pauses don't count.
        let effectiveStart = now.addingTimeInterval(-activeSeconds(at: now))
        return StrideActivityAttributes.ContentState(
            steps: 0,
            stepGoal: 0,
            waterMillilitres: 0,
            startedAt: effectiveStart,
            walkDistance: distanceText,
            walkPace: paceText,
            walkPausedAt: phase == .paused ? now : nil
        )
    }
}

extension WalkRecorder: CLLocationManagerDelegate {
    // The manager was made on the main thread, so iOS calls back there.
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { receive(locations) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        let accuracy = manager.accuracyAuthorization
        MainActor.assumeIsolated {
            if status == .denied || status == .restricted {
                locationProblem = .denied
                if case .countdown = phase { cancelCountdown() }
            } else if accuracy == .reducedAccuracy {
                locationProblem = .approximate
            } else {
                locationProblem = nil
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
}

extension WalkRecorder: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.speechEnded() }
    }
}
