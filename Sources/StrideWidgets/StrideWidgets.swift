import ActivityKit
import AppIntents
import StrideShared
import SwiftUI
import WidgetKit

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
        StrideWalkLiveActivity()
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
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(30 * 60))))
    }
}

struct StrideStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StrideStatus", provider: StrideStatusProvider()) { entry in
            StrideStatusView(entry: entry)
                .containerBackground(for: .widget) { Color.black }
        }
        .configurationDisplayName("Stride")
        .description("Today's steps and water.")
        .supportedFamilies([.systemSmall])
    }
}

struct StrideStatusView: View {
    let entry: StrideStatusEntry

    private var state: StrideWidgetState {
        entry.state.isFromToday() ? entry.state : StrideWidgetState(steps: nil, stepGoal: entry.state.stepGoal, waterMillilitres: 0, waterGoal: entry.state.waterGoal, streak: entry.state.streak, updatedAt: entry.state.updatedAt)
    }

    var body: some View {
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
            Text("of \(state.stepGoal.formatted()) steps")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))

            ProgressView(value: state.stepFraction)
                .tint(.white)

            Label("\(state.waterMillilitres) / \(state.waterGoal) ml", systemImage: "drop.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.cyan)
        }
        .widgetURL(StrideShared.url("today"))
    }
}

// MARK: - Live Activity

struct StrideWalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StrideActivityAttributes.self) { context in
            // Lock Screen / banner.
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(.white.opacity(0.2), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: context.state.fraction)
                        .stroke(.green, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "figure.walk").font(.headline)
                }
                .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(context.state.steps.formatted()) steps")
                        .font(.headline.monospacedDigit())
                    Text("Goal \(context.state.stepGoal.formatted()) · \(context.state.waterMillilitres) ml water")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(context.state.startedAt, style: .timer)
                    .font(.headline.monospacedDigit())
                    .frame(maxWidth: 70)
                    .multilineTextAlignment(.trailing)
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(StrideShared.url("today"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(context.state.steps.formatted())", systemImage: "figure.walk")
                        .font(.headline.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.startedAt, style: .timer)
                        .font(.headline.monospacedDigit())
                        .frame(maxWidth: 64)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: context.state.fraction) {
                        Text("\(Int(context.state.fraction * 100))% of \(context.state.stepGoal.formatted()) steps")
                            .font(.caption)
                    }
                    .tint(.green)
                }
            } compactLeading: {
                Image(systemName: "figure.walk").foregroundStyle(.green)
            } compactTrailing: {
                Text("\(Int(context.state.fraction * 100))%")
                    .font(.caption.monospacedDigit())
            } minimal: {
                Image(systemName: "figure.walk").foregroundStyle(.green)
            }
            .widgetURL(StrideShared.url("today"))
        }
    }
}
