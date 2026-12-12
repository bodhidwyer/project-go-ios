import SwiftUI
import WidgetKit
import AppIntents
import ProjectGoKit

@main
struct ProjectGoComplications: WidgetBundle {
    var body: some Widget {
        ScoresComplication()
        StepsComplication()
        WaterComplication()
    }
}

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let steps: Double?
    let water: Double?
    let settings: WatchSettings

    var stepProgress: GoalProgress { GoalProgress(value: steps ?? 0, goal: Double(settings.stepGoal)) }
    var waterProgress: GoalProgress { GoalProgress(value: water ?? 0, goal: settings.waterGoal) }

    /// Scores from the iPhone, only on the day they were worked out.
    private var scoresAreCurrent: Bool { settings.scoresAreFor(DayKey(date)) }
    var sleep: Int? { scoresAreCurrent ? settings.sleepScore : nil }
    var recovery: Int? { scoresAreCurrent ? settings.recoveryScore : nil }
    var strain: Int? { scoresAreCurrent ? settings.strainScore : nil }
    var brief: String? { scoresAreCurrent ? settings.brief : nil }
}

struct ComplicationConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "PROJECT GO" }
    static var description: IntentDescription { IntentDescription("Today's progress.") }
}

struct ComplicationProvider: AppIntentTimelineProvider {
    let label: String

    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: .now, steps: nil, water: nil, settings: WatchSettings())
    }

    func snapshot(for configuration: ComplicationConfiguration, in context: Context) async -> ComplicationEntry {
        await entry()
    }

    func timeline(for configuration: ComplicationConfiguration, in context: Context) async -> Timeline<ComplicationEntry> {
        let entry = await entry()
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: entry.date) ?? entry.date.addingTimeInterval(900)
        let midnight = Calendar.current.startOfDay(for: entry.date).addingTimeInterval(86_400)
        return Timeline(entries: [entry], policy: .after(min(next, midnight)))
    }

    /// watchOS only lists intent-configured complications that recommend
    /// at least one configuration.
    func recommendations() -> [AppIntentRecommendation<ComplicationConfiguration>] {
        [AppIntentRecommendation(intent: ComplicationConfiguration(), description: label)]
    }

    private func entry() async -> ComplicationEntry {
        let settings = Self.settings()
        async let steps = TodayStepsReader.read()
        async let water = TodayWaterReader.read()
        return ComplicationEntry(date: .now, steps: await steps, water: await water, settings: settings)
    }

    private static func settings() -> WatchSettings {
        guard let data = UserDefaults(suiteName: AppConfiguration.appGroup)?.data(forKey: "watch.settings.v1"),
              let decoded = try? JSONDecoder().decode(WatchSettings.self, from: data) else { return WatchSettings() }
        return decoded
    }
}

struct ScoresComplication: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dev.projectgo.watch.scores", intent: ComplicationConfiguration.self, provider: ComplicationProvider(label: "Recovery")) { entry in
            ScoresComplicationView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Recovery")
        .description("This morning's recovery, with sleep and strain.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct StepsComplication: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dev.projectgo.watch.steps", intent: ComplicationConfiguration.self, provider: ComplicationProvider(label: "Steps")) { entry in
            StepsComplicationView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Steps")
        .description("Today's steps against your goal.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct WaterComplication: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dev.projectgo.watch.water", intent: ComplicationConfiguration.self, provider: ComplicationProvider(label: "Water")) { entry in
            WaterComplicationView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Water")
        .description("Today's water against your goal.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

private struct StepsComplicationView: View {
    let entry: ComplicationEntry
    @Environment(\.widgetFamily) private var family

    private var stepsText: String { entry.steps.map { Int($0).formatted() } ?? "–" }

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("\(stepsText) steps", systemImage: "figure.walk")
                    .font(.headline)
                    .widgetAccentable()
                Gauge(value: entry.stepProgress.fraction) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                Text(entry.stepProgress.isComplete ? "Goal reached" : "\(Int(entry.stepProgress.remaining).formatted()) to go")
                    .font(.caption)
            }
        case .accessoryInline:
            Label("\(stepsText) steps", systemImage: "figure.walk")
        case .accessoryCorner:
            Image(systemName: "figure.walk")
                .font(.title3)
                .widgetLabel {
                    Gauge(value: entry.stepProgress.fraction) { Text("Steps") }
                }
        default:
            Gauge(value: entry.stepProgress.fraction) {
                Image(systemName: "figure.walk")
            } currentValueLabel: {
                Text(entry.steps.map(Compact.format) ?? "–")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetAccentable()
        }
    }
}

private struct WaterComplicationView: View {
    let entry: ComplicationEntry
    @Environment(\.widgetFamily) private var family

    /// A dash, not "0 ml", until Health has answered.
    private var waterText: String {
        entry.water.map { VolumeFormat.short($0, entry.settings.volumeUnit) } ?? "–"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(waterText, systemImage: "drop.fill")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("\(waterText) water", systemImage: "drop.fill")
                    .font(.headline)
                    .widgetAccentable()
                Gauge(value: entry.waterProgress.fraction) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                Text("Goal \(VolumeFormat.short(entry.settings.waterGoal, entry.settings.volumeUnit))")
                    .font(.caption)
            }
        case .accessoryCorner:
            Image(systemName: "drop.fill")
                .font(.title3)
                .widgetLabel {
                    Gauge(value: entry.waterProgress.fraction) { Text("Water") }
                }
        default:
            Gauge(value: entry.waterProgress.fraction) {
                Image(systemName: "drop.fill")
            } currentValueLabel: {
                Text("\(entry.waterProgress.percent)%")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetAccentable()
        }
    }
}

private struct ScoresComplicationView: View {
    let entry: ComplicationEntry
    @Environment(\.widgetFamily) private var family
    private let theme = Theme.dark

    private var recoveryText: String { entry.recovery.map(String.init) ?? "–" }

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.brief ?? "Today")
                    .font(.headline)
                    .lineLimit(1)
                    .widgetAccentable()
                HStack(spacing: 8) {
                    score("moon.fill", entry.sleep, tint: theme.sleep, name: "Sleep")
                    score("bolt.heart.fill", entry.recovery, tint: theme.recovery, name: "Recovery")
                    score("flame.fill", entry.strain, tint: theme.strain, name: "Strain")
                }
                .privacySensitive()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Label(entry.recovery.map { "Recovery \($0)%" } ?? "No recovery yet", systemImage: "bolt.heart.fill")
        case .accessoryCorner:
            Text(recoveryText)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(theme.recovery)
                .privacySensitive()
                .widgetLabel {
                    Gauge(value: Double(entry.recovery ?? 0), in: 0...100) { Text("Recovery") }
                        .tint(theme.recovery)
                }
        default:
            Gauge(value: Double(entry.recovery ?? 0), in: 0...100) {
                Image(systemName: "bolt.heart.fill")
            } currentValueLabel: {
                Text(recoveryText)
                    .privacySensitive()
            }
            .gaugeStyle(.accessoryCircular)
            .tint(Gradient(colors: [theme.recovery.opacity(0.55), theme.recovery]))
            .widgetAccentable()
            .accessibilityLabel("Recovery")
            .accessibilityValue(entry.recovery.map { "\($0) percent" } ?? "No score yet")
        }
    }

    private func score(_ symbol: String, _ value: Int?, tint: Color, name: String) -> some View {
        HStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.caption2)
                .foregroundStyle(tint)
            Text(value.map(String.init) ?? "–")
                .font(.system(.body, design: .rounded, weight: .semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(value.map { "\($0) percent" } ?? "No score yet")
    }
}

enum Compact {
    /// "7.8k", "12k" for small faces.
    static func format(_ value: Double) -> String {
        if value >= 10_000 { return "\((value / 1_000).formatted(.number.precision(.fractionLength(0))))k" }
        if value >= 1_000 { return "\((value / 1_000).formatted(.number.precision(.fractionLength(1))))k" }
        return "\(Int(value))"
    }
}
