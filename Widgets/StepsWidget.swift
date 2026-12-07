import SwiftUI
import WidgetKit
import ProjectGoKit

struct StepsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dev.projectgo.steps", intent: GoWidgetConfiguration.self, provider: GoProvider()) { entry in
            StepsWidgetView(entry: entry)
                .widgetURL(AppConfiguration.DeepLink.today.url)
        }
        .configurationDisplayName("Steps")
        .description("Today's steps against your goal.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct StepsWidgetView: View {
    let entry: GoEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let theme = entry.theme
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            case .systemMedium: medium(theme)
            default: small(theme)
            }
        }
        .containerBackground(for: .widget) { theme.canvas }
    }

    private var stepsText: String {
        entry.steps.map { Int($0).formatted() } ?? "–"
    }

    private func small(_ theme: Theme) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Steps", systemImage: "figure.walk")
                .font(Typography.micro)
                .foregroundStyle(theme.canvasSecondaryText)
            Spacer(minLength: 0)
            Text(stepsText)
                .font(Typography.hero(34))
                .foregroundStyle(theme.canvasText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
            TrackBar(fraction: entry.stepProgress.fraction, tint: theme.activity, track: theme.rule, segments: 12, height: 8)
            Text(entry.stepProgress.isComplete ? "Goal reached" : "of \(entry.snapshot.stepGoal.formatted())")
                .font(Typography.caption)
                .foregroundStyle(theme.canvasSecondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stepsText) steps of \(entry.snapshot.stepGoal)")
    }

    private func medium(_ theme: Theme) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            small(theme)
            VStack(alignment: .leading, spacing: Space.s) {
                Label("Water", systemImage: "drop.fill")
                    .font(Typography.micro)
                    .foregroundStyle(theme.canvasSecondaryText)
                Text(VolumeFormat.short(entry.snapshot.waterMillilitres, entry.snapshot.volumeUnit))
                    .font(Typography.metric)
                    .foregroundStyle(theme.canvasText)
                TrackBar(fraction: entry.waterProgress.fraction, tint: theme.hydration, track: theme.rule, segments: 8, height: 6)
                Spacer(minLength: 0)
                if entry.snapshot.streak > 0 {
                    Label("\(entry.snapshot.streak)-day streak", systemImage: "flame.fill")
                        .font(Typography.caption)
                        .foregroundStyle(entry.snapshot.streakAtRisk ? theme.canvasSecondaryText : theme.highlight)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var circular: some View {
        Gauge(value: entry.stepProgress.fraction) {
            Image(systemName: "figure.walk")
        } currentValueLabel: {
            Text(entry.steps.map(compact) ?? "–")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel("\(stepsText) steps")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("\(stepsText) steps", systemImage: "figure.walk")
                .font(.headline)
                .widgetAccentable()
            Gauge(value: entry.stepProgress.fraction) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
            Text(entry.stepProgress.isComplete ? "Goal reached" : "\(Int(entry.stepProgress.remaining).formatted()) to go")
                .font(.caption)
        }
    }

    private var inline: some View {
        Label("\(stepsText) of \(entry.snapshot.stepGoal.formatted())", systemImage: "figure.walk")
    }

    /// "7.8k" style for the small circular face.
    private func compact(_ value: Double) -> String {
        value >= 10_000
            ? "\((value / 1_000).formatted(.number.precision(.fractionLength(0))))k"
            : value >= 1_000 ? "\((value / 1_000).formatted(.number.precision(.fractionLength(1))))k" : "\(Int(value))"
    }
}
