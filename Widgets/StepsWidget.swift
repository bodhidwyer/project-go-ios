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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content
            .widgetTheme(scheme) { $0.activity }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .systemMedium: StepsAndWaterMedium(entry: entry)
        default: StepsSmall(entry: entry)
        }
    }

    private var stepsText: String {
        entry.steps.map { Int($0).formatted() } ?? "–"
    }

    private var circular: some View {
        Gauge(value: entry.stepProgress.fraction) {
            Image(systemName: "figure.walk")
        } currentValueLabel: {
            Text(entry.steps.map(WidgetFormat.compact) ?? "–")
                .contentTransition(.numericText())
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
}

private struct StepsSmall: View {
    let entry: GoEntry
    @Environment(\.theme) private var theme

    var body: some View {
        let progress = entry.stepProgress
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                WidgetHeader(title: "Steps", symbol: "figure.walk", tint: theme.activity)
                Spacer(minLength: 4)
                if entry.snapshot.streak > 0 {
                    StreakBadge(days: entry.snapshot.streak, atRisk: entry.snapshot.streakAtRisk)
                }
            }
            Spacer(minLength: 4)
            Text(entry.steps.map { Int($0).formatted() } ?? "–")
                .font(Typography.hero(34))
                .foregroundStyle(theme.primaryText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
            ProgressCapsule(fraction: progress.fraction, tint: theme.activity, height: 7)
                .widgetAccentable()
                .padding(.top, 6)
            Text(progress.isComplete ? "Goal reached" : "\(progress.percent)% of \(entry.snapshot.stepGoal.formatted())")
                .font(Typography.caption)
                .foregroundStyle(progress.isComplete ? theme.success : theme.secondaryText)
                .padding(.top, 6)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Steps")
        .accessibilityValue("\(entry.steps.map { Int($0).formatted() } ?? "none yet") of \(entry.snapshot.stepGoal.formatted())")
    }
}

/// Steps on the left, water on the right, split by a hairline.
private struct StepsAndWaterMedium: View {
    let entry: GoEntry
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            StepsSmall(entry: entry)
            Rectangle()
                .fill(theme.rule)
                .frame(width: 1)
            VStack(alignment: .leading, spacing: 0) {
                WidgetHeader(title: "Water", symbol: "drop.fill", tint: theme.hydration)
                Spacer(minLength: 4)
                Text(VolumeFormat.short(entry.snapshot.waterMillilitres, entry.snapshot.volumeUnit))
                    .font(Typography.hero(28))
                    .foregroundStyle(theme.primaryText)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                ProgressCapsule(fraction: entry.waterProgress.fraction, tint: theme.hydration, height: 7)
                    .widgetAccentable()
                    .padding(.top, 6)
                Text(entry.waterProgress.isComplete
                     ? "Goal reached"
                     : "of \(VolumeFormat.short(entry.snapshot.waterGoal, entry.snapshot.volumeUnit))")
                    .font(Typography.caption)
                    .foregroundStyle(entry.waterProgress.isComplete ? theme.success : theme.secondaryText)
                    .padding(.top, 6)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Water")
            .accessibilityValue("\(VolumeFormat.spoken(entry.snapshot.waterMillilitres, entry.snapshot.volumeUnit)) of \(VolumeFormat.spoken(entry.snapshot.waterGoal, entry.snapshot.volumeUnit))")
        }
    }
}

/// The streak count in a small tinted capsule. Grey while today's goal is
/// still open and the streak could end.
private struct StreakBadge: View {
    let days: Int
    let atRisk: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        let tint = atRisk ? theme.secondaryText : theme.highlight
        HStack(spacing: 2) {
            Image(systemName: "flame.fill")
            Text("\(days)")
                .monospacedDigit()
        }
        .font(.system(.caption2, design: .rounded, weight: .bold))
        .foregroundStyle(tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(tint.opacity(0.16), in: Capsule())
        .accessibilityLabel("\(days)-day streak")
    }
}
