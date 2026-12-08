import SwiftUI
import WidgetKit
import ProjectGoKit

/// Sleep, recovery and strain as the app last worked them out today.
/// Scores come from the app, which reads the night's data from Apple
/// Health, so a new day starts blank until the app has been opened.
struct ScoresWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dev.projectgo.scores", intent: GoWidgetConfiguration.self, provider: GoProvider()) { entry in
            ScoresWidgetView(entry: entry)
        }
        .configurationDisplayName("Scores")
        .description("Today's sleep, recovery and strain.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct ScoresWidgetView: View {
    let entry: GoEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content
            .widgetTheme(scheme) { $0.recovery }
            .widgetURL(link.url)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .systemMedium: ScoresMedium(entry: entry)
        default: ScoresSmall(entry: entry)
        }
    }

    private var link: AppConfiguration.DeepLink {
        entry.snapshot.recoveryScore == nil ? .today : .recovery
    }

    private var recovery: Int? { entry.snapshot.recoveryScore }

    private var circular: some View {
        Gauge(value: Double(recovery ?? 0), in: 0...100) {
            Image(systemName: ScoreKind.recovery.symbol)
        } currentValueLabel: {
            Text(WidgetFormat.score(recovery))
                .contentTransition(.numericText())
                .privacySensitive()
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
        .accessibilityLabel("Recovery")
        .accessibilityValue(recovery.map { "\($0) percent" } ?? "No score yet")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.snapshot.brief ?? "Today")
                .font(.headline)
                .lineLimit(1)
                .widgetAccentable()
            HStack(spacing: 10) {
                ForEach(ScoreKind.allCases) { kind in
                    HStack(spacing: 3) {
                        Image(systemName: kind.symbol)
                            .font(.caption2)
                        Text(WidgetFormat.score(value(kind)))
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(kind.title)
                    .accessibilityValue(value(kind).map { "\($0) percent" } ?? "No score yet")
                }
            }
            .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var inline: some View {
        if let recovery {
            Label("Recovery \(recovery)%", systemImage: ScoreKind.recovery.symbol)
        } else {
            Label("No scores yet", systemImage: ScoreKind.recovery.symbol)
        }
    }

    private func value(_ kind: ScoreKind) -> Int? {
        entry.snapshot.score(kind)
    }
}

/// Recovery as the big ring, with sleep and strain underneath.
private struct ScoresSmall: View {
    let entry: GoEntry
    @Environment(\.theme) private var theme

    var body: some View {
        let snapshot = entry.snapshot
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(title: "Recovery", symbol: ScoreKind.recovery.symbol, tint: theme.recovery)
            Spacer(minLength: 2)
            ScoreRing(value: snapshot.recoveryScore, tint: theme.recovery, lineWidth: 8, valueSize: 22, animated: false)
                .frame(width: 78, height: 78)
                .frame(maxWidth: .infinity)
                .widgetAccentable()
                .privacySensitive()
            Spacer(minLength: 2)
            if snapshot.hasAnyScore || entry.scoresAreCurrent {
                HStack {
                    MiniScore(kind: .sleep, value: snapshot.sleepScore)
                    Spacer(minLength: 4)
                    MiniScore(kind: .strain, value: snapshot.strainScore)
                }
            } else {
                Text("Open the app to update")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ScoresSummary.spoken(snapshot))
    }
}

/// The day's read across the top and all three rings in a row.
private struct ScoresMedium: View {
    let entry: GoEntry
    @Environment(\.theme) private var theme

    var body: some View {
        let snapshot = entry.snapshot
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: 6) {
                Text(headline)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(entry.date, format: .dateTime.weekday(.wide))
                    .font(Typography.micro)
                    .foregroundStyle(theme.secondaryText)
            }
            HStack(spacing: 0) {
                ForEach(ScoreKind.allCases) { kind in
                    VStack(spacing: 5) {
                        ScoreRing(value: snapshot.score(kind), tint: kind.tint(theme), lineWidth: 7, valueSize: 17, animated: false)
                            .frame(width: 66, height: 66)
                            .widgetAccentable()
                            .privacySensitive()
                        HStack(spacing: 3) {
                            Image(systemName: kind.symbol)
                                .foregroundStyle(kind.tint(theme))
                            Text(kind.title)
                                .foregroundStyle(theme.secondaryText)
                        }
                        .font(Typography.micro)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ScoresSummary.spoken(snapshot))
    }

    private var headline: String {
        if let brief = entry.snapshot.brief { return brief }
        return entry.scoresAreCurrent ? "Today" : "Open the app to update today"
    }
}

/// A symbol and a number, for the two smaller scores on the small widget.
private struct MiniScore: View {
    let kind: ScoreKind
    let value: Int?
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: kind.symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(kind.tint(theme))
                .widgetAccentable()
            Text(WidgetFormat.score(value))
                .font(Typography.metricSmall)
                .foregroundStyle(value == nil ? theme.tertiaryText : theme.primaryText)
                .contentTransition(.numericText())
                .privacySensitive()
        }
    }
}

enum ScoresSummary {
    /// One sentence for VoiceOver, e.g. "Recovery 72 percent. Sleep 84
    /// percent. Strain 31 percent."
    static func spoken(_ snapshot: WidgetSnapshot) -> String {
        [ScoreKind.recovery, .sleep, .strain]
            .map { kind in
                snapshot.score(kind).map { "\(kind.title) \($0) percent" } ?? "\(kind.title), no score yet"
            }
            .joined(separator: ". ")
    }
}

extension WidgetSnapshot {
    func score(_ kind: ScoreKind) -> Int? {
        switch kind {
        case .sleep: sleepScore
        case .recovery: recoveryScore
        case .strain: strainScore
        }
    }

    var hasAnyScore: Bool {
        sleepScore != nil || recoveryScore != nil || strainScore != nil
    }
}
