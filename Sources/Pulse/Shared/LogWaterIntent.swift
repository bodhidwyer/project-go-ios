import AppIntents
import WidgetKit
import ProjectGoKit

/// Logs a drink without opening the app. Used by the water widget's button,
/// Siri and Shortcuts. The entry waits in the app group until the app next
/// opens, then goes through the normal store (and on to Apple Health).
struct LogWaterIntent: AppIntent {
    static var title: LocalizedStringResource { "Log Water" }
    static var description: IntentDescription { IntentDescription("Adds a drink to today's water.") }

    @Parameter(title: "Amount (ml)", default: 250, inclusiveRange: (10, 2000))
    var millilitres: Int

    init() {}

    init(millilitres: Int) {
        self.millilitres = millilitres
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$millilitres) ml of water")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let amount = min(max(Double(millilitres), HydrationLimits.minimumSingleEntryMillilitres), HydrationLimits.maximumSingleEntryMillilitres)
        SharedStore.enqueueWater(millilitres: amount)

        let today = DayKey(.now)
        var snapshot = (SharedStore.loadSnapshot() ?? .placeholder).rolled(to: today)
        snapshot.waterMillilitres += amount
        snapshot.updatedAt = .now
        SharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        let total = VolumeFormat.short(snapshot.waterMillilitres, snapshot.volumeUnit)
        let goal = VolumeFormat.short(snapshot.waterGoal, snapshot.volumeUnit)
        return .result(dialog: "Logged \(VolumeFormat.short(amount, snapshot.volumeUnit)). That's \(total) of \(goal) today.")
    }
}
