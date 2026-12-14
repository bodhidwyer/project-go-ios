import ActivityKit
import AppIntents
import StrideShared
import SwiftUI
import WidgetKit

private struct WidgetLogWaterIntent: AppIntent {
    static var title: LocalizedStringResource { "Log a glass of water" }
    static var description: IntentDescription { "Adds 250 ml to today's water log." }
    func perform() async throws -> some IntentResult & ProvidesDialog {
        StridePendingWater.enqueue(millilitres: 250)
        WidgetCenter.shared.reloadAllTimelines()
        return .result(dialog: "Logged 250 ml of water.")
    }
}

/// The widget extension: a small Home Screen widget and the walk Live
/// Activity (Lock Screen + Dynamic Island).
/// Pulls in OpenStrideIntent from the shared framework (see StrideSharedIntents).
struct StrideWidgetIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [StrideSharedIntents.self] }
}

@main
struct StrideWidgetBundle: WidgetBundle {
    init() {
        // Geist lives in the app bundle; the extension registers it from there.
        StrideFonts.register()
    }

    var body: some Widget {
        StrideStatusWidget()
        StrideStepsWidget()
        StrideWaterWidget()
        StrideWeekWidget()
        StrideWalkLiveActivity()
        StrideWaterControl()
        StrideRecordWalkControl()
    }
}

// MARK: - Control Center

/// Logs a glass of water from Control Center, the Lock Screen or the
/// Action button, without opening Stride.
struct StrideWaterControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "dev.projectgo.stride.control.water") {
            ControlWidgetButton(action: WidgetLogWaterIntent()) {
                Label("Log water", systemImage: "drop.fill")
            }
        }
        .displayName("Log water")
        .description("Adds a 250 ml glass to today's water log.")
    }
}

/// Opens Stride's walk recorder.
struct StrideRecordWalkControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "dev.projectgo.stride.control.walk") {
            ControlWidgetButton(action: RecordWalkIntent()) {
                Label("Record a walk", systemImage: "figure.walk.motion")
            }
        }
        .displayName("Record a walk")
        .description("Opens Stride ready to record a walk with GPS.")
    }
}

// MARK: - Home Screen widget

struct StrideStatusEntry: TimelineEntry {
    let date: Date
    let state: StrideWidgetState
}

struct StrideStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> StrideStatusEntry {
        StrideStatusEntry(date: .now, state: StrideWidgetState(steps: 6_400, stepGoal: 8_000, waterMillilitres: 1_250, waterGoal: 2_000, streak: 4, updatedAt: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (StrideStatusEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : StrideStatusEntry(date: .now, state: StrideWidgetState.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StrideStatusEntry>) -> Void) {
        let entry = StrideStatusEntry(date: .now, state: StrideWidgetState.load())
        // The app reloads the widget whenever its numbers change; this is a fallback.
        let minutes = StrideShared.defaults?.integer(forKey: StrideShared.widgetRefreshMinutesKey) ?? 30
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(Double(max(15, min(60, minutes))) * 60))))
    }
}

struct StrideStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StrideStatus", provider: StrideStatusProvider()) { entry in
            StrideStatusView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackdrop() }
        }
        .configurationDisplayName("Stride")
        .description("Today's steps and water.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

struct StrideStatusView: View {
    let entry: StrideStatusEntry
    @Environment(\.widgetFamily) private var family

    private var state: StrideWidgetState {
        entry.state.current()
    }
    private var largeMetrics: [WidgetMetricValue] {
        let all = [
            WidgetMetricValue(key: "averageSteps", title: "7-day avg", value: state.averageSteps.map { $0.formatted() } ?? "—", symbol: "chart.bar.fill"),
            WidgetMetricValue(key: "distance", title: "Distance", value: state.distanceMetres.map(WidgetUnits.distance) ?? "—", symbol: "point.bottomleft.forward.to.point.topright.scurvepath"),
            WidgetMetricValue(key: "energy", title: "Energy", value: state.activeEnergyKilocalories.map { "\($0) kcal" } ?? "—", symbol: "flame"),
            WidgetMetricValue(key: "flights", title: "Flights", value: state.flights.map(String.init) ?? "—", symbol: "stairs")
        ]
        let selected = StrideShared.defaults?.stringArray(forKey: StrideShared.widgetMetricsKey)
        let keys = selected?.isEmpty == false ? selected! : all.map(\.key)
        let ordered = keys.compactMap { key in all.first { $0.key == key } }
        return ordered.isEmpty ? Array(all.prefix(2)) : Array(ordered.prefix(4))
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            case .systemLarge: large
            case .accessoryInline: Text("\(state.steps.map { $0.formatted() } ?? "—") steps · \(WidgetUnits.volume(state.waterMillilitres))")
            case .accessoryCircular:
                Gauge(value: state.stepFraction) {
                    Image(systemName: "figure.walk")
                } currentValueLabel: {
                    Text("\(Int(state.stepFraction * 100))%")
                }
                .gaugeStyle(.accessoryCircular)
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 4) {
                    Label("\(state.steps.map { $0.formatted() } ?? "—") steps", systemImage: "figure.walk")
                    ProgressView(value: state.stepFraction)
                    Label(WidgetUnits.volume(state.waterMillilitres), systemImage: "drop.fill")
                    Button(intent: WidgetLogWaterIntent()) {
                        Label("Log 250 ml", systemImage: "plus.circle.fill")
                    }
                }
                .font(.caption2)
            default: small
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Stride")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                Spacer()
                // Tap to open the app (App Intent). The whole widget also
                // opens it through widgetURL below.
                Button(intent: OpenStrideIntent()) {
                    Image(systemName: "arrow.up.forward.app")
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.white.opacity(0.7))

            Spacer(minLength: 0)

            Text(state.steps.map { $0.formatted() } ?? "–")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text("of \(state.stepGoal.formatted()) steps")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))

            ProgressView(value: state.stepFraction)
                .tint(.white)
                .animation(.snappy(duration: 0.4), value: state.stepFraction)

            HStack(spacing: 4) {
                Label("\(WidgetUnits.volume(state.waterMillilitres)) / \(WidgetUnits.volume(state.waterGoal))", systemImage: "drop.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(WidgetPalette.water)
                Spacer(minLength: 0)
                Button(intent: WidgetLogWaterIntent()) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(WidgetPalette.water)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Log 250 millilitres of water")
            }
        }
        .padding(12)
        .background(.ultraThinMaterial.opacity(0.45), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.08)))
        .widgetURL(StrideShared.url("today"))
    }

    private var medium: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label("Steps", systemImage: "figure.walk").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                Text(state.steps.map { $0.formatted() } ?? "—")
                    .font(.system(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
                Text("of \(state.stepGoal.formatted())").font(.caption2).foregroundStyle(.white.opacity(0.7))
                ProgressView(value: state.stepFraction).tint(.white)
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(.ultraThinMaterial.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.09)))
            VStack(alignment: .leading, spacing: 6) {
                Label("Water", systemImage: "drop.fill").font(.caption.weight(.semibold)).foregroundStyle(WidgetPalette.water)
                Text(WidgetUnits.volumeValue(state.waterMillilitres))
                    .font(.system(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
                Text("of \(WidgetUnits.volume(state.waterGoal))").font(.caption2).foregroundStyle(.white.opacity(0.7))
                Button(intent: WidgetLogWaterIntent()) {
                    Label("+250 ml", systemImage: "plus.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WidgetPalette.water)
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(.ultraThinMaterial.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.09)))
        }
        .foregroundStyle(.white)
        .padding(10)
        .background(.ultraThinMaterial.opacity(0.35), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.08)))
        .widgetURL(StrideShared.url("today"))
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("STRIDE").font(.system(.caption2, design: .rounded, weight: .bold)).tracking(1.4).foregroundStyle(.white.opacity(0.62))
                    Text(Date.now, format: .dateTime.weekday(.wide).month(.abbreviated).day()).font(.system(.headline, design: .rounded, weight: .bold))
                }
                Spacer()
                if state.streak > 0 { Label("\(state.streak) day streak", systemImage: "flame.fill").font(.caption.bold()).foregroundStyle(.orange) }
            }
            HStack(spacing: 12) {
                MetricWidgetTile(title: "Steps", symbol: "figure.walk", amount: state.steps?.formatted() ?? "—", detail: "of \(state.stepGoal.formatted()) steps", fraction: state.stepFraction, tint: WidgetPalette.steps)
                MetricWidgetTile(title: "Water", symbol: "drop.fill", amount: WidgetUnits.volumeValue(state.waterMillilitres), detail: "of \(WidgetUnits.volume(state.waterGoal))", fraction: state.waterGoal > 0 ? min(Double(state.waterMillilitres) / Double(state.waterGoal), 1) : 0, tint: WidgetPalette.water) {
                    Button(intent: WidgetLogWaterIntent()) { Label("Log a glass", systemImage: "plus.circle.fill").font(.caption.bold()).foregroundStyle(WidgetPalette.water) }
                        .buttonStyle(.plain)
                }
            }
            HStack(spacing: 6) {
                ForEach(largeMetrics) { metric in
                    WidgetMiniMetric(title: metric.title, value: metric.value, symbol: metric.symbol)
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "sparkles").foregroundStyle(.mint)
                Text(state.steps == nil ? "Open Stride to sync today's activity." : state.stepFraction >= 1 ? "Daily step goal reached. Keep your pace comfortable." : "\(max(0, state.stepGoal - (state.steps ?? 0)).formatted()) steps to your daily goal.")
                    .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.82)).lineLimit(2)
            }
        }
        .foregroundStyle(.white)
        .widgetURL(StrideShared.url("today"))
    }
}

private struct WidgetMetricValue: Identifiable {
    let key: String
    let title: String
    let value: String
    let symbol: String
    var id: String { key }
}

struct WidgetBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: WidgetPalette.background, startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [WidgetPalette.water.opacity(0.30), .clear], center: .topTrailing, startRadius: 2, endRadius: 180)
            RadialGradient(colors: [WidgetPalette.steps.opacity(0.19), .clear], center: .bottomLeading, startRadius: 2, endRadius: 150)
        }
    }
}

private struct WidgetMiniMetric: View {
    let title: String
    let value: String
    let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(.caption2).foregroundStyle(.white.opacity(0.62))
            Text(value).font(.system(.caption, design: .rounded, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.65).privacySensitive()
            Text(title).font(.system(size: 8, weight: .medium)).foregroundStyle(.white.opacity(0.62)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
        .padding(.horizontal, 8)
        .background(.ultraThinMaterial.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

enum WidgetPalette {
    private static var appearance: String {
        StrideShared.defaults?.string(forKey: StrideShared.widgetAppearanceKey) ?? "stride"
    }
    static var steps: Color {
        switch appearance {
        case "ocean": Color(red: 0.43, green: 0.82, blue: 1.0)
        case "sunset": Color(red: 1.0, green: 0.62, blue: 0.39)
        case "forest": Color(red: 0.48, green: 0.91, blue: 0.61)
        default: Color(red: 0.98, green: 0.80, blue: 0.34)
        }
    }
    static var water: Color {
        switch appearance {
        case "ocean": Color(red: 0.35, green: 0.65, blue: 1.0)
        case "sunset": Color(red: 1.0, green: 0.43, blue: 0.53)
        case "forest": Color(red: 0.31, green: 0.78, blue: 0.72)
        default: Color(red: 0.33, green: 0.78, blue: 1.0)
        }
    }
    static var background: [Color] {
        switch appearance {
        case "ocean": [Color(red: 0.025, green: 0.06, blue: 0.16), Color(red: 0.035, green: 0.17, blue: 0.27), Color(red: 0.035, green: 0.07, blue: 0.17)]
        case "sunset": [Color(red: 0.16, green: 0.045, blue: 0.09), Color(red: 0.27, green: 0.08, blue: 0.12), Color(red: 0.13, green: 0.045, blue: 0.11)]
        case "forest": [Color(red: 0.025, green: 0.10, blue: 0.08), Color(red: 0.035, green: 0.17, blue: 0.13), Color(red: 0.025, green: 0.08, blue: 0.08)]
        default: [Color(red: 0.035, green: 0.055, blue: 0.12), Color(red: 0.055, green: 0.10, blue: 0.18), Color(red: 0.06, green: 0.065, blue: 0.13)]
        }
    }
}

private enum WidgetUnits {
    private static var usesFluidOunces: Bool {
        StrideShared.defaults?.string(forKey: StrideShared.widgetVolumeUnitKey) == "fluidOunces"
    }
    private static var usesMiles: Bool {
        StrideShared.defaults?.string(forKey: StrideShared.widgetDistanceUnitKey) == "miles"
    }
    static func volumeValue(_ millilitres: Int) -> String {
        usesFluidOunces
            ? (Double(millilitres) / 29.5735295625).formatted(.number.precision(.fractionLength(0...1)))
            : millilitres.formatted()
    }
    static func volume(_ millilitres: Int) -> String {
        "\(volumeValue(millilitres)) \(usesFluidOunces ? "fl oz" : "ml")"
    }
    static func distance(_ metres: Int) -> String {
        usesMiles
            ? "\((Double(metres) / 1_609.344).formatted(.number.precision(.fractionLength(0...1)))) mi"
            : "\((Double(metres) / 1_000).formatted(.number.precision(.fractionLength(0...1)))) km"
    }
}

private struct MetricWidgetTile<Accessory: View>: View {
    let title: String
    let symbol: String
    let amount: String
    let detail: String
    let fraction: Double
    let tint: Color
    @ViewBuilder var accessory: Accessory
    init(title: String, symbol: String, amount: String, detail: String, fraction: Double, tint: Color, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.title = title; self.symbol = symbol; self.amount = amount; self.detail = detail
        self.fraction = fraction; self.tint = tint; self.accessory = accessory()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: symbol).font(.system(.caption, design: .rounded, weight: .semibold)).foregroundStyle(tint)
            Text(amount).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.65).lineLimit(1).foregroundStyle(.white).privacySensitive()
            Text(detail).font(.caption2).foregroundStyle(.white.opacity(0.68)).lineLimit(1)
            ProgressView(value: min(max(fraction, 0), 1)).tint(tint)
            accessory
        }
        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.ultraThinMaterial.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.09)))
    }
}

struct StrideStepsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StrideSteps", provider: StrideStatusProvider()) { entry in
            StepsWidgetView(state: entry.state).containerBackground(for: .widget) { WidgetBackdrop() }
        }
        .configurationDisplayName("Stride Steps")
        .description("A focused ring for today's steps and goal.")
        .supportedFamilies([.systemSmall, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

private struct StepsWidgetView: View {
    let state: StrideWidgetState
    @Environment(\.widgetFamily) private var family
    private var fraction: Double { state.isFromToday() ? state.stepFraction : 0 }
    var body: some View {
        switch family {
        case .accessoryInline: Text("\(state.steps?.formatted() ?? "—") steps")
        case .accessoryCircular:
            Gauge(value: fraction) { Image(systemName: "figure.walk") } currentValueLabel: { Text("\(Int(fraction * 100))%") }.gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading) { Label("\(state.steps?.formatted() ?? "—") steps", systemImage: "figure.walk"); ProgressView(value: fraction); Text("Goal \(state.stepGoal.formatted())") }.font(.caption2)
        default:
            VStack(alignment: .leading, spacing: 8) {
                Label("STEPS", systemImage: "figure.walk").font(.system(.caption2, design: .rounded, weight: .bold)).tracking(1).foregroundStyle(WidgetPalette.steps)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    ZStack {
                        Circle().stroke(.white.opacity(0.16), lineWidth: 8)
                        Circle().trim(from: 0, to: fraction).stroke(WidgetPalette.steps, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                        Image(systemName: "figure.walk").font(.headline).foregroundStyle(WidgetPalette.steps)
                    }.frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.isFromToday() ? state.steps?.formatted() ?? "—" : "—").font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white).minimumScaleFactor(0.6).lineLimit(1).privacySensitive().contentTransition(.numericText())
                        Text("of \(state.stepGoal.formatted())").font(.caption2).foregroundStyle(.white.opacity(0.72))
                    }
                }
                ProgressView(value: fraction).tint(WidgetPalette.steps)
            }.padding(14).widgetURL(StrideShared.url("today"))
        }
    }
}

struct StrideWaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StrideWater", provider: StrideStatusProvider()) { entry in
            WaterWidgetView(state: entry.state).containerBackground(for: .widget) { WidgetBackdrop() }
        }
        .configurationDisplayName("Stride Water")
        .description("See hydration progress and log a glass in one tap.")
        .supportedFamilies([.systemSmall, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

private struct WaterWidgetView: View {
    let state: StrideWidgetState
    @Environment(\.widgetFamily) private var family
    private var amount: Int { state.isFromToday() ? state.waterMillilitres : 0 }
    private var fraction: Double { state.waterGoal > 0 ? min(Double(amount) / Double(state.waterGoal), 1) : 0 }
    var body: some View {
        switch family {
        case .accessoryInline: Text("\(WidgetUnits.volume(amount)) water")
        case .accessoryCircular:
            Gauge(value: fraction) { Image(systemName: "drop.fill") } currentValueLabel: { Text("\(Int(fraction * 100))%") }.gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label("\(WidgetUnits.volume(amount)) water", systemImage: "drop.fill")
                ProgressView(value: fraction)
                Text("Goal \(WidgetUnits.volume(state.waterGoal))")
                Button(intent: WidgetLogWaterIntent()) { Label("Log 250 ml", systemImage: "plus.circle.fill") }
            }.font(.caption2)
        default:
            VStack(alignment: .leading, spacing: 8) {
                Label("HYDRATION", systemImage: "drop.fill").font(.system(.caption2, design: .rounded, weight: .bold)).tracking(1).foregroundStyle(WidgetPalette.water)
                Spacer(minLength: 0)
                Text(WidgetUnits.volumeValue(amount)).font(.system(size: 38, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white).privacySensitive().contentTransition(.numericText())
                Text("of \(WidgetUnits.volume(state.waterGoal))").font(.caption2).foregroundStyle(.white.opacity(0.72))
                ProgressView(value: fraction).tint(WidgetPalette.water).animation(.snappy(duration: 0.45), value: fraction)
                Button(intent: WidgetLogWaterIntent()) { Label("+250 ml", systemImage: "plus.circle.fill").font(.caption.bold()).foregroundStyle(WidgetPalette.water) }.buttonStyle(.plain)
            }.padding(14).widgetURL(StrideShared.url("water"))
        }
    }
}

// MARK: - Live Activity

struct StrideWalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StrideActivityAttributes.self) { context in
            // Lock Screen / banner.
            Group {
                if context.state.isRecordedWalk {
                    RecordedWalkBanner(state: context.state)
                } else {
                    StepProgressBanner(state: context.state)
                }
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(StrideShared.url(context.state.isRecordedWalk ? "walk" : "today"))
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if state.isRecordedWalk {
                        Label(state.walkDistance ?? "", systemImage: "figure.walk")
                            .font(.headline.monospacedDigit())
                    } else {
                        Label("\(state.steps.formatted())", systemImage: "figure.walk")
                            .font(.headline.monospacedDigit())
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    WalkClock(state: state)
                        .font(.headline.monospacedDigit())
                        .frame(maxWidth: 64)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if state.isRecordedWalk {
                        Text(state.walkPausedAt == nil ? "Pace \(state.walkPace ?? "--")" : "Paused")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ProgressView(value: state.fraction) {
                            Text("\(Int(state.fraction * 100))% of \(state.stepGoal.formatted()) steps")
                                .font(.caption)
                        }
                        .tint(.green)
                    }
                }
            } compactLeading: {
                Image(systemName: state.walkPausedAt == nil ? "figure.walk" : "pause.fill").foregroundStyle(.green)
            } compactTrailing: {
                if state.isRecordedWalk {
                    Text(state.walkDistance ?? "")
                        .font(.caption.monospacedDigit())
                } else {
                    Text("\(Int(state.fraction * 100))%")
                        .font(.caption.monospacedDigit())
                }
            } minimal: {
                Image(systemName: "figure.walk").foregroundStyle(.green)
            }
            .widgetURL(StrideShared.url(state.isRecordedWalk ? "walk" : "today"))
        }
    }
}

/// Elapsed time that stops while a recorded walk is paused.
private struct WalkClock: View {
    let state: StrideActivityAttributes.ContentState

    var body: some View {
        if let pausedAt = state.walkPausedAt {
            Text(timerInterval: state.startedAt...max(pausedAt, state.startedAt), pauseTime: pausedAt, countsDown: false)
                .multilineTextAlignment(.trailing)
        } else {
            Text(state.startedAt, style: .timer)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct StepProgressBanner: View {
    let state: StrideActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(.white.opacity(0.2), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: state.fraction)
                    .stroke(.green, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "figure.walk").font(.headline)
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(state.steps.formatted()) steps")
                    .font(.headline.monospacedDigit())
                Text("Goal \(state.stepGoal.formatted()) · \(WidgetUnits.volume(state.waterMillilitres)) water")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            WalkClock(state: state)
                .font(.headline.monospacedDigit())
                .frame(maxWidth: 70)
        }
    }
}

private struct RecordedWalkBanner: View {
    let state: StrideActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: state.walkPausedAt == nil ? "figure.walk" : "pause.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .frame(width: 48, height: 48)
                .background(.white.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(state.walkDistance ?? "")
                    .font(.title3.bold().monospacedDigit())
                Text(state.walkPausedAt == nil ? "Pace \(state.walkPace ?? "--")" : "Paused")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            WalkClock(state: state)
                .font(.title3.monospacedDigit())
                .frame(maxWidth: 90)
        }
        .accessibilityElement(children: .combine)
    }
}
