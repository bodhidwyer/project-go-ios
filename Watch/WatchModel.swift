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

    var theme: Theme { Theme.resolve(Theme.ID(rawValue: settings.themeID) ?? .system) }
    var stepProgress: GoalProgress { GoalProgress(value: steps ?? 0, goal: Double(settings.stepGoal)) }
    var waterProgress: GoalProgress { GoalProgress(value: waterMillilitres ?? 0, goal: settings.waterGoal) }

    func start() async {
        #if DEBUG
        // FIXTURE DATA for simulator screenshots only (-PGFixtures).
        if ProcessInfo.processInfo.arguments.contains("-PGFixtures") {
            steps = 6_482
            waterMillilitres = 1_300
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
