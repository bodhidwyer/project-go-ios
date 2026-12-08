import SwiftUI
import ProjectGoKit

/// A recap drawn as a 4:5 card for sharing. Drawn at a fixed point size and
/// rendered at 3x, giving a 1080 × 1350 image, the shape most feeds expect.
/// No glass here: the image renderer can't draw it, so the card uses plain
/// fills and soft colour pools that look the same in the app and the image.
struct ShareCard: View {
    static let size = CGSize(width: 360, height: 450)

    let recap: Recap
    let theme: Theme
    let volumeUnit: VolumeUnit
    let distanceText: String?
    /// Today's step goal, for the ring on a single-day card.
    let stepGoal: Int
    /// The day's scores, or the period's averages. Empty leaves the row out.
    var scores: [ScoreKind: Int] = [:]
    /// The streak as it stands today. Recaps always cover the period that
    /// contains today, so this is the number people want to share.
    var currentStreak: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 12)
            if isDay {
                dayHero
            } else {
                Text(headline)
                    .font(.system(size: 58, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(theme.primaryText)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(headlineCaption)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(theme.secondaryText)
                bars
                    .frame(height: 92)
                    .padding(.top, 16)
            }
            Spacer(minLength: 12)
            if !scores.isEmpty {
                scoreRow
                    .padding(.bottom, 14)
            }
            statRow
        }
        .padding(26)
        .frame(width: Self.size.width, height: Self.size.height)
        .background { backdrop }
        .environment(\.theme, theme)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().stroke(theme.activity.opacity(0.25), lineWidth: 2.5)
                RingArc(progress: 0.72, tint: theme.activity, lineWidth: 2.5)
            }
            .frame(width: 15, height: 15)
            Text(AppConfiguration.productName)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(theme.primaryText)
            Spacer()
            Text(periodLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.secondaryText)
        }
    }

    private var backdrop: some View {
        ZStack {
            theme.canvas
            RadialGradient(colors: [theme.activity.opacity(theme.colorScheme == .dark ? 0.32 : 0.2), .clear],
                           center: UnitPoint(x: 0.1, y: 0.05), startRadius: 0, endRadius: 300)
            RadialGradient(colors: [theme.recovery.opacity(theme.colorScheme == .dark ? 0.22 : 0.14), .clear],
                           center: UnitPoint(x: 1, y: 0.55), startRadius: 0, endRadius: 280)
            RadialGradient(colors: [theme.sleep.opacity(theme.colorScheme == .dark ? 0.2 : 0.12), .clear],
                           center: UnitPoint(x: 0.2, y: 1), startRadius: 0, endRadius: 260)
        }
    }

    /// One day: the steps inside a ring that shows how much of the goal
    /// they covered.
    private var dayHero: some View {
        let progress = GoalProgress(value: recap.steps.total, goal: Double(stepGoal))
        return HStack(spacing: 18) {
            ZStack {
                Circle().stroke(theme.activity.opacity(theme.colorScheme == .dark ? 0.18 : 0.15), lineWidth: 14)
                RingArc(progress: progress.fraction, tint: theme.activity, lineWidth: 14)
                VStack(spacing: 0) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.activity)
                    Text("\(progress.percent)%")
                        .font(.system(size: 24, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.primaryText)
                }
            }
            .padding(7)
            .frame(width: 128, height: 128)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.system(size: 40, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(theme.primaryText)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("steps of \(stepGoal.formatted())")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private var scoreRow: some View {
        HStack(spacing: 10) {
            ForEach(ScoreKind.allCases) { kind in
                HStack(spacing: 8) {
                    ScoreRing(value: scores[kind], tint: kind.tint(theme), lineWidth: 4.5, valueSize: 13, unit: nil, animated: false)
                        .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(kind.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.primaryText)
                        Text(isDay ? "today" : "average")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(theme.secondaryText)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var statRow: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(stats, id: \.label) { stat in
                VStack(alignment: .leading, spacing: 2) {
                    Text(stat.value)
                        .font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(theme.primaryText)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(stat.label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.card.opacity(theme.colorScheme == .dark ? 0.75 : 0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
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
        "steps across \(recap.steps.recordedDays) \(recap.steps.recordedDays == 1 ? "day" : "days")"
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
        } else if !isDay, currentStreak >= 2 {
            result.append(Stat(value: "\(currentStreak) days", label: "Current streak"))
        } else if !isDay, recap.longestStreakInPeriod >= 2 {
            result.append(Stat(value: "\(recap.longestStreakInPeriod) days", label: "Best streak"))
        } else {
            result.append(Stat(value: recap.waterAverage.map { VolumeFormat.short($0, volumeUnit) } ?? "–", label: isDay ? "Water" : "Water a day"))
        }
        return result
    }

    private var bars: some View {
        let values = recap.buckets.map { $0.value ?? 0 }
        let peak = max(values.max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: isYear ? 6 : 10) {
            ForEach(Array(recap.buckets.enumerated()), id: \.offset) { _, bucket in
                VStack(spacing: 6) {
                    if let value = bucket.value, value > 0 {
                        UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 5, style: .continuous)
                            .fill(LinearGradient(colors: [theme.activity, theme.activity.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                            .frame(height: max(6, 70 * value / peak))
                    } else {
                        Capsule()
                            .fill(theme.primaryText.opacity(0.14))
                            .frame(height: 4)
                    }
                    Text(bucket.start.startDate().formatted(isYear ? .dateTime.month(.narrow) : .dateTime.weekday(.narrow)))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
