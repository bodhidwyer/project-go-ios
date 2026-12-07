import SwiftUI
import ProjectGoKit

/// A recap drawn as a 4:5 card for sharing. Drawn at a fixed point size and
/// rendered at 3x, giving a 1080 × 1350 image, the shape most feeds expect.
struct ShareCard: View {
    static let size = CGSize(width: 360, height: 450)

    let recap: Recap
    let theme: Theme
    let volumeUnit: VolumeUnit
    let distanceText: String?
    /// Today's step goal, for the progress track on a single-day card.
    let stepGoal: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(AppConfiguration.productName)
                    .font(.system(size: 13, weight: .heavy).width(.expanded))
                    .tracking(1.5)
                Spacer()
                Text(periodLabel)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(theme.canvasSecondaryText)

            Spacer(minLength: 18)

            Text(headline)
                .font(.system(size: 64, weight: .heavy).width(.expanded).monospacedDigit())
                .foregroundStyle(theme.canvasText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(headlineCaption)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.canvasSecondaryText)

            bars
                .frame(height: 96)
                .padding(.vertical, 22)

            HStack(alignment: .top, spacing: 12) {
                ForEach(stats, id: \.label) { stat in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stat.value)
                            .font(.system(size: 20, weight: .bold).width(.expanded).monospacedDigit())
                            .foregroundStyle(theme.canvasText)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Text(stat.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.canvasSecondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(theme.canvas)
    }

    // MARK: Content

    private var isYear: Bool { recap.period.kind == .year }
    private var isDay: Bool { recap.period.kind == .day }

    private var periodLabel: String {
        let start = recap.period.days.lowerBound.startDate()
        switch recap.period.kind {
        case .day: return start.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        case .week: return "Week of \(start.formatted(.dateTime.day().month(.abbreviated)))"
        case .month: return start.formatted(.dateTime.month(.wide).year())
        case .year: return start.formatted(.dateTime.year())
        }
    }

    private var headline: String {
        recap.steps.recordedDays > 0 ? Int(recap.steps.total).formatted() : "–"
    }

    private var headlineCaption: String {
        isDay ? "steps" : "steps across \(recap.steps.recordedDays) days"
    }

    private struct Stat { let value: String; let label: String }

    private var stats: [Stat] {
        let summary = recap.steps
        var result: [Stat] = []
        if isDay {
            result.append(Stat(value: distanceText ?? "–", label: "Distance"))
        } else {
            result.append(Stat(value: summary.average.map { Int($0).formatted() } ?? "–", label: "Daily average"))
        }
        result.append(Stat(value: isDay ? (summary.goalDays == 1 ? "Done" : "Not yet") : "\(summary.goalDays)", label: isDay ? "Step goal" : "Goal days"))
        if isYear, let best = recap.bestMonth {
            result.append(Stat(value: best.start.startDate().formatted(.dateTime.month(.abbreviated)), label: "Best month"))
        } else if !isDay, recap.longestStreakInPeriod >= 2 {
            result.append(Stat(value: "\(recap.longestStreakInPeriod)", label: "Longest streak"))
        } else {
            result.append(Stat(value: recap.waterAverage.map { VolumeFormat.short($0, volumeUnit) } ?? "–", label: isDay ? "Water" : "Water a day"))
        }
        return result
    }

    @ViewBuilder
    private var bars: some View {
        let values = recap.buckets.map { $0.value ?? 0 }
        let peak = max(values.max() ?? 0, 1)
        if isDay {
            // A single day gets a progress track instead of one lonely bar.
            let fraction = GoalProgress(value: recap.steps.total, goal: Double(stepGoal)).fraction
            VStack(alignment: .leading) {
                Spacer()
                TrackBar(fraction: fraction, tint: theme.activity, track: theme.rule, segments: 20, height: 14)
            }
        } else {
            HStack(alignment: .bottom, spacing: isYear ? 6 : 10) {
                ForEach(Array(recap.buckets.enumerated()), id: \.offset) { _, bucket in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(bucket.value == nil ? theme.rule : theme.activity)
                            .frame(height: max(4, 72 * (bucket.value ?? 0) / peak))
                        Text(bucket.start.startDate().formatted(isYear ? .dateTime.month(.narrow) : .dateTime.weekday(.narrow)))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.canvasSecondaryText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
