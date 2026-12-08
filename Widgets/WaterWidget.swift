import SwiftUI
import WidgetKit
import AppIntents
import ProjectGoKit

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dev.projectgo.water", intent: GoWidgetConfiguration.self, provider: GoProvider()) { entry in
            WaterWidgetView(entry: entry)
                .widgetURL(AppConfiguration.DeepLink.water.url)
        }
        .configurationDisplayName("Water")
        .description("Today's water, with a button to log a glass.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct WaterWidgetView: View {
    let entry: GoEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if family == .accessoryCircular {
                Gauge(value: entry.waterProgress.fraction) {
                    Image(systemName: "drop.fill")
                } currentValueLabel: {
                    Text("\(entry.waterProgress.percent)%")
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .widgetAccentable()
                .accessibilityLabel("Water, \(entry.waterProgress.percent) percent of goal")
            } else {
                WaterSmall(entry: entry)
            }
        }
        .widgetTheme(scheme) { $0.hydration }
    }
}

private struct WaterSmall: View {
    let entry: GoEntry
    @Environment(\.theme) private var theme

    /// One glass. Matches the middle default serving in the app.
    private var serving: Int {
        entry.snapshot.volumeUnit == .fluidOunces ? 237 : 250
    }

    var body: some View {
        let unit = entry.snapshot.volumeUnit
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(title: "Water", symbol: "drop.fill", tint: theme.hydration)
            Spacer(minLength: 4)
            Text(VolumeFormat.short(entry.snapshot.waterMillilitres, unit))
                .font(Typography.hero(30))
                .foregroundStyle(theme.primaryText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
                .accessibilityLabel("Water")
                .accessibilityValue("\(VolumeFormat.spoken(entry.snapshot.waterMillilitres, unit)) of \(VolumeFormat.spoken(entry.snapshot.waterGoal, unit))")
            ProgressCapsule(fraction: entry.waterProgress.fraction, tint: theme.hydration, height: 7)
                .widgetAccentable()
                .padding(.top, 6)
            Spacer(minLength: 6)
            Button(intent: LogWaterIntent(millilitres: serving)) {
                Label(VolumeFormat.short(Double(serving), unit), systemImage: "plus")
                    .font(.system(.footnote, design: .rounded, weight: .bold).monospacedDigit())
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.onAccent)
            .background(
                LinearGradient(colors: [theme.hydration.opacity(0.85), theme.hydration], startPoint: .top, endPoint: .bottom),
                in: Capsule()
            )
            .widgetAccentable()
            .accessibilityLabel("Log \(VolumeFormat.spoken(Double(serving), unit))")
        }
    }
}
