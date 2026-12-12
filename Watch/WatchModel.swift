import Foundation
import Observation
import WidgetKit
import ProjectGoKit

/// Settings the iPhone sends over, plus today's numbers read on the Watch.
@MainActor
@Observable
final class WatchModel {
    private(set) var settings: WatchSettings
    private(set) var steps: Double?
    private(set) var waterMillilitres: Double?
    private(set) var message: String?

    /// Stride Plus zone walks. Kept here so a walk survives page swipes.
    let zoneWalk = ZoneWalkModel()
    private let health = WatchHealth()
    private let link = WatchLink()
    static let settingsKey = "watch.settings.v1"
    /// Shared with the complications, which read goals from here.
    static var defaults: UserDefaults { UserDefaults(suiteName: AppConfiguration.appGroup) ?? .standard }

    init() {
        settings = WatchModel.loadSettings()
        link.onSettings = { [weak self] data in
            Task { @MainActor in self?.apply(data) }
        }
        link.activate()
    }

    /// watchOS is always dark, whatever the iPhone app is set to.
    var theme: Theme { .dark }
    /// Scores only count on the day the iPhone worked them out.
    var hasScoresToday: Bool { settings.scoresAreFor(DayKey(.now)) }
    var sleepScore: Int? { hasScoresToday ? settings.sleepScore : nil }
    var recoveryScore: Int? { hasScoresToday ? settings.recoveryScore : nil }
    var strainScore: Int? { hasScoresToday ? settings.strainScore : nil }
    var brief: String? { hasScoresToday ? settings.brief : nil }
    var stepProgress: GoalProgress { GoalProgress(value: steps ?? 0, goal: Double(settings.stepGoal)) }
    var waterProgress: GoalProgress { GoalProgress(value: waterMillilitres ?? 0, goal: settings.waterGoal) }
    var isPlus: Bool { settings.isPlus ?? false }
    /// The iPhone's zones, or a fair estimate until it has sent them.
    var heartZones: HeartRateZones { settings.heartZones ?? .estimate }
    var heartZonesAreEstimated: Bool { settings.heartZones == nil || settings.heartRateIsEstimated == true }

    func start() async {
        #if DEBUG
        // FIXTURE DATA for simulator screenshots only (-PGFixtures).
        if ProcessInfo.processInfo.arguments.contains("-PGFixtures") {
            steps = 6_482
            waterMillilitres = 1_300
            settings.scoresDay = DayKey(.now)
            settings.sleepScore = 84
            settings.recoveryScore = 72
            settings.strainScore = 31
            settings.brief = "Well recovered"
            settings.isPlus = true
            settings.restingHeartRate = 58
            settings.maxHeartRate = 186
            settings.heartRateIsEstimated = false
            return
        }
        #endif
        do {
            try await health.requestAccess()
        } catch {
            message = "Apple Health isn't available."
        }
        await refresh()
    }

    func refresh() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-PGFixtures") { return }
        #endif
        steps = await health.todaySteps()
        waterMillilitres = await health.todayWaterMillilitres()
    }

    func logWater(_ millilitres: Double) async {
        do {
            try await health.logWater(millilitres: millilitres)
            waterMillilitres = (waterMillilitres ?? 0) + millilitres
            message = nil
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            message = "Couldn't save to Apple Health."
        }
    }

    /// Picks up what the iPhone sent while the Watch app was closed, so the
    /// complications show the morning's scores without opening anything.
    func refreshInBackground() async {
        if let data = await link.latestSettings(timeout: .seconds(5)) {
            apply(data)
        }
    }

    private func apply(_ data: Data) {
        guard let decoded = try? JSONDecoder().decode(WatchSettings.self, from: data), decoded != settings else { return }
        settings = decoded
        Self.defaults.set(data, forKey: Self.settingsKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func loadSettings() -> WatchSettings {
        guard let data = defaults.data(forKey: settingsKey),
              let decoded = try? JSONDecoder().decode(WatchSettings.self, from: data) else { return WatchSettings() }
        return decoded
    }
}
