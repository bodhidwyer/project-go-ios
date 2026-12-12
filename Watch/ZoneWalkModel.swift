import Foundation
import Observation
import WatchKit
import ProjectGoKit

/// A zone walk as the Watch screen sees it: the target zone, live heart
/// rate, time in zone, and the taps on the wrist when you drift out.
@MainActor
@Observable
final class ZoneWalkModel {
    enum Phase: Equatable {
        case ready, starting, walking, saving
        case finished(Summary)
        case failed(String)
    }

    struct Summary: Equatable {
        var duration: TimeInterval
        var inZone: TimeInterval
        var zone: Int
        var saved: Bool
    }

    var targetZone: Int {
        didSet { UserDefaults.standard.set(targetZone, forKey: Self.targetKey) }
    }
    private(set) var phase: Phase = .ready
    private(set) var startedAt: Date?
    private(set) var heartRate: Double?
    private(set) var zone: Int?
    private(set) var drift: ZoneDrift = .inZone
    private(set) var tally = ZoneTally()

    @ObservationIgnored private var coach: ZoneCoach?
    @ObservationIgnored private let workout = ZoneWalkWorkout()
    private static let targetKey = "zoneWalk.target"

    init() {
        let saved = UserDefaults.standard.integer(forKey: Self.targetKey)
        targetZone = HeartRateZones.zoneNumbers.contains(saved) ? saved : 2
        workout.onEvent = { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }
    }

    var isBusy: Bool {
        switch phase {
        case .starting, .walking, .saving: true
        case .ready, .finished, .failed: false
        }
    }

    func start(zones: HeartRateZones) async {
        guard !isBusy else { return }
        phase = .starting
        do {
            try await workout.requestAccess()
            coach = ZoneCoach(zones: zones, target: targetZone)
            tally = ZoneTally()
            heartRate = nil
            zone = nil
            drift = .inZone
            startedAt = try await workout.start(indoor: false)
            phase = .walking
            WKInterfaceDevice.current().play(.start)
        } catch {
            startedAt = nil
            phase = .failed("Couldn't start the walk. Check Stride can use Health in the Watch app on your iPhone.")
        }
    }

    func end() {
        guard phase == .walking else { return }
        phase = .saving
        workout.stop()
        WKInterfaceDevice.current().play(.stop)
        // If HealthKit never reports back, don't leave the screen stuck.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            self?.giveUpSaving()
        }
    }

    func reset() {
        guard !isBusy else { return }
        phase = .ready
        startedAt = nil
        heartRate = nil
        zone = nil
        drift = .inZone
    }

    private func handle(_ event: ZoneWalkWorkout.Event) {
        switch event {
        case .heartRate(let bpm, let date):
            guard phase == .walking, var coach else { return }
            let current = coach.zones.zone(for: bpm)
            heartRate = bpm
            zone = current
            tally.add(zone: current, at: date)
            let cue = coach.update(bpm: bpm, at: date)
            drift = coach.drift
            self.coach = coach
            if let cue { play(cue) }
        case .finished(let saved):
            guard phase == .walking || phase == .saving else { return }
            finish(saved: saved)
        case .failed:
            guard isBusy else { return }
            phase = .failed("The workout stopped. Your Watch may have ended it to start another.")
        }
    }

    private func finish(saved: Bool) {
        let duration = startedAt.map { Date().timeIntervalSince($0) } ?? 0
        phase = .finished(Summary(duration: duration, inZone: tally.seconds(in: targetZone), zone: targetZone, saved: saved))
    }

    private func giveUpSaving() {
        guard phase == .saving else { return }
        finish(saved: false)
    }

    private func play(_ cue: ZoneCue) {
        let haptic: WKHapticType = switch cue {
        case .speedUp: .directionUp
        case .easeOff: .directionDown
        case .backInZone: .success
        }
        WKInterfaceDevice.current().play(haptic)
    }
}
