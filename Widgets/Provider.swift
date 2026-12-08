import AppIntents
import WidgetKit
import ProjectGoKit

struct GoEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    /// Steps for today: live from Health when readable, else the app's last
    /// figure for today, else nil (shown as a dash).
    let steps: Double?
    /// False when the app hasn't run yet today, so the scores it last
    /// worked out belong to an earlier day and have been cleared.
    var scoresAreCurrent = true

    var stepProgress: GoalProgress { GoalProgress(value: steps ?? 0, goal: Double(snapshot.stepGoal)) }
    var waterProgress: GoalProgress { GoalProgress(value: snapshot.waterMillilitres, goal: snapshot.waterGoal) }
}

/// No options yet. Kept as an intent configuration so options (such as which
/// goal to show) can be added later without breaking placed widgets.
struct GoWidgetConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "PROJECT GO" }
    static var description: IntentDescription { IntentDescription("Today's progress.") }
}

struct GoProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> GoEntry {
        GoEntry(date: .now, snapshot: .placeholder, steps: nil, scoresAreCurrent: false)
    }

    func snapshot(for configuration: GoWidgetConfiguration, in context: Context) async -> GoEntry {
        await entry()
    }

    func timeline(for configuration: GoWidgetConfiguration, in context: Context) async -> Timeline<GoEntry> {
        let entry = await entry()
        // Health has no push to widgets, so re-read every 15 minutes. WidgetKit
        // treats this as a hint and budgets the real rate.
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: entry.date) ?? entry.date.addingTimeInterval(900)
        let midnight = Calendar.current.startOfDay(for: entry.date).addingTimeInterval(86_400)
        return Timeline(entries: [entry], policy: .after(min(next, midnight)))
    }

    private func entry() async -> GoEntry {
        let now = Date.now
        let today = DayKey(now)
        let stored = SharedStore.loadSnapshot()
        let snapshot = (stored ?? .placeholder).rolled(to: today)
        let live = await TodayStepsReader.read(now: now)
        return GoEntry(date: now, snapshot: snapshot, steps: live ?? snapshot.steps, scoresAreCurrent: stored?.day == today)
    }
}
