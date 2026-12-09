import ActivityKit
import AppIntents
import PulseShared
import SwiftUI
import WidgetKit

/// The widget extension: a small Home Screen widget and the walk Live
/// Activity (Lock Screen + Dynamic Island).
@main
struct PulseWidgetBundle: WidgetBundle {
    var body: some Widget {
        PulseStatusWidget()
        PulseWalkLiveActivity()
    }
}

// MARK: - Home Screen widget

struct PulseStatusEntry: TimelineEntry {
    let date: Date
    let state: PulseWidgetState
}

struct PulseStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> PulseStatusEntry {
        PulseStatusEntry(date: .now, state: PulseWidgetState(steps: 6_400, stepGoal: 8_000, waterMillilitres: 1_250, waterGoal: 2_000, streak: 4, updatedAt: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (PulseStatusEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : PulseStatusEntry(date: .now, state: PulseWidgetState.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PulseStatusEntry>) -> Void) {
        let entry = PulseStatusEntry(date: .now, state: PulseWidgetState.load())
        // The app reloads the widget whenever its numbers change; this is a fallback.
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(30 * 60))))
    }
}

struct PulseStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PulseStatus", provider: PulseStatusProvider()) { entry in
            PulseStatusView(entry: entry)
                .containerBackground(for: .widget) { Color.black }
        }
        .configurationDisplayName("Pulse")
        .description("Today's steps and water.")
        .supportedFamilies([.systemSmall])
    }
}

struct PulseStatusView: View {
    let entry: PulseStatusEntry

    private var state: PulseWidgetState {
        entry.state.isFromToday() ? entry.state : PulseWidgetState(steps: nil, stepGoal: entry.state.stepGoal, waterMillilitres: 0, waterGoal: entry.state.waterGoal, streak: entry.state.streak, updatedAt: entry.state.updatedAt)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Pulse")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                Spacer()
                // Tap to open the app (App Intent). The whole widget also
                // opens it through widgetURL below.
                Button(intent: OpenPulseIntent()) {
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
        .widgetURL(PulseShared.url("today"))
    }
}

// MARK: - Live Activity

struct PulseWalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PulseActivityAttributes.self) { context in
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
            .widgetURL(PulseShared.url("today"))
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
            .widgetURL(PulseShared.url("today"))
        }
    }
}
