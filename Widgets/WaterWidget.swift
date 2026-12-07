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

    /// One glass. Matches the middle default serving in the app.
    private var serving: Int {
        entry.snapshot.volumeUnit == .fluidOunces ? 237 : 250
    }

    var body: some View {
        let theme = entry.theme
        Group {
            if family == .accessoryCircular {
                Gauge(value: entry.waterProgress.fraction) {
                    Image(systemName: "drop.fill")
                } currentValueLabel: {
                    Text("\(entry.waterProgress.percent)%")
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .widgetAccentable()
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Water", systemImage: "drop.fill")
                        .font(Typography.micro)
                        .foregroundStyle(theme.canvasSecondaryText)
                    Text(VolumeFormat.short(entry.snapshot.waterMillilitres, entry.snapshot.volumeUnit))
                        .font(Typography.hero(28))
                        .foregroundStyle(theme.canvasText)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    TrackBar(fraction: entry.waterProgress.fraction, tint: theme.hydration, track: theme.rule, segments: 10, height: 6)
                    Spacer(minLength: 0)
                    Button(intent: LogWaterIntent(millilitres: serving)) {
                        Label(VolumeFormat.short(Double(serving), entry.snapshot.volumeUnit), systemImage: "plus")
                            .font(.system(.footnote, weight: .bold).monospacedDigit())
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(theme.onAccent)
                    .background(theme.hydration, in: Capsule())
                    .accessibilityLabel("Log \(VolumeFormat.spoken(Double(serving), entry.snapshot.volumeUnit))")
                }
            }
        }
        .containerBackground(for: .widget) { theme.canvas }
    }
}
