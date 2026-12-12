import SwiftUI
import ProjectGoKit

/// Stride Plus: walk in a heart-rate zone, with a tap on the wrist when you
/// drift out of it. The zones come from the iPhone and match the strain
/// score; the walk saves to Apple Health as a workout.
struct ZoneWalkPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let walk = model.zoneWalk
        Group {
            switch walk.phase {
            case .walking, .saving:
                ZoneLiveView(walk: walk, zones: model.heartZones)
            case .finished(let summary):
                ZoneSummaryView(summary: summary) { walk.reset() }
            case .ready, .starting, .failed:
                if model.isPlus {
                    ZoneSetupView(walk: walk, zones: model.heartZones, estimated: model.heartZonesAreEstimated)
                } else {
                    locked
                }
            }
        }
        .pageBackground(theme.strain)
    }

    private var locked: some View {
        VStack(spacing: 6) {
            Image(systemName: "heart.circle")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(theme.strain)
            Text("Zone walks")
                .font(.app(.headline, weight: .semibold))
            Text("Walk in a heart-rate zone and get a tap when you drift out. It's part of Stride Plus, which you can unlock in Stride on your iPhone.")
                .font(.app(.caption2))
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ZoneSetupView: View {
    @Bindable var walk: ZoneWalkModel
    let zones: HeartRateZones
    let estimated: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        let range = zones.displayRange(of: walk.targetZone)
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(theme.strain)
                Text("Zone walk")
            }
            .font(.app(.headline, weight: .semibold))
            Stepper(value: $walk.targetZone, in: HeartRateZones.zoneNumbers) {
                VStack(spacing: 0) {
                    Text("Zone \(walk.targetZone) · \(HeartRateZones.name(of: walk.targetZone))")
                        .font(.app(.footnote, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(range.lowerBound)–\(range.upperBound) bpm")
                        .font(.app(.caption2).monospacedDigit())
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .disabled(walk.phase == .starting)
            .accessibilityValue("Zone \(walk.targetZone), \(range.lowerBound) to \(range.upperBound) beats per minute")
            if case .failed(let message) = walk.phase {
                Text(message)
                    .font(.app(.caption2))
                    .foregroundStyle(theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
            } else if estimated {
                Text("Estimated zones. Open Stride on your iPhone to bring yours across.")
                    .font(.app(.caption2))
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(walk.phase == .starting ? "Starting" : "Start", systemImage: "play.fill") {
                Task { await walk.start(zones: zones) }
            }
            .tint(theme.strain)
            .buttonStyle(.borderedProminent)
            .disabled(walk.phase == .starting)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ZoneLiveView: View {
    let walk: ZoneWalkModel
    let zones: HeartRateZones
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let elapsed = walk.startedAt.map { max(0, Int(timeline.date.timeIntervalSince($0))) } ?? 0
            VStack(spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(theme.strain)
                        .symbolEffect(.pulse, options: .repeating, isActive: walk.heartRate != nil && !reduceMotion)
                    Text(walk.heartRate.map { "\(Int($0.rounded()))" } ?? "–")
                        .font(.app(size: 40, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText(value: walk.heartRate ?? 0))
                    Text("bpm")
                        .font(.app(.caption2, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heart rate")
                .accessibilityValue(walk.heartRate.map { "\(Int($0.rounded())) beats per minute" } ?? "Waiting for a reading")
                ZoneBar(current: walk.zone, target: walk.targetZone)
                    .frame(height: 8)
                Text(status)
                    .font(.app(.footnote, weight: .semibold))
                    .foregroundStyle(statusTint)
                    .contentTransition(.opacity)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: walk.drift)
                Text("\(Duration.seconds(Int(walk.tally.seconds(in: walk.targetZone))).formatted(.time(pattern: .minuteSecond))) in zone · \(Duration.seconds(elapsed).formatted(.time(pattern: .hourMinuteSecond)))")
                    .font(.app(.caption2).monospacedDigit())
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Button(walk.phase == .saving ? "Saving" : "End", systemImage: "stop.fill") {
                    walk.end()
                }
                .tint(theme.secondaryText)
                .buttonStyle(.borderedProminent)
                .disabled(walk.phase == .saving)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var status: String {
        guard walk.heartRate != nil else { return "Finding your heart rate" }
        switch walk.drift {
        case .inZone: return "In zone \(walk.targetZone)"
        case .below: return "Pick up the pace"
        case .above: return "Ease off a little"
        }
    }

    private var statusTint: Color {
        guard walk.heartRate != nil else { return theme.secondaryText }
        return walk.drift == .inZone ? theme.success : theme.warning
    }
}

/// Five segments, one per zone. The target zone is outlined and the zone
/// you're in now is filled.
private struct ZoneBar: View {
    let current: Int?
    let target: Int
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(HeartRateZones.zoneNumbers), id: \.self) { zone in
                Capsule()
                    .fill(zone == current ? theme.strain : theme.strain.opacity(0.22))
                    .overlay {
                        if zone == target {
                            Capsule().strokeBorder(theme.primaryText, lineWidth: 1.5)
                        }
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct ZoneSummaryView: View {
    let summary: ZoneWalkModel.Summary
    let onDone: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        let minutes = Int((summary.duration / 60).rounded())
        let inZone = Int((summary.inZone / 60).rounded())
        VStack(spacing: 6) {
            Image(systemName: summary.saved ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(summary.saved ? theme.success : theme.warning)
            Text(summary.saved ? "Walk saved" : "Walk ended")
                .font(.app(.headline, weight: .semibold))
            Text("\(minutes) min, \(inZone) in zone \(summary.zone)")
                .font(.app(.footnote).monospacedDigit())
            Text(summary.saved ? "It's in Apple Health as a walk." : "Stride couldn't save it to Apple Health.")
                .font(.app(.caption2))
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
            Button("Done", action: onDone)
                .tint(theme.strain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
