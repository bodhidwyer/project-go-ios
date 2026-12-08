import SwiftUI
import Charts
import ProjectGoKit

/// Detail for one of the three scores: the big ring, two weeks of history,
/// what went into today's number, and how it's worked out.
struct ScoreDetailView: View {
    let kind: ScoreKind
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 188

    var body: some View {
        let today = scores.todayScores
        ScrollView {
            VStack(spacing: Space.s) {
                ScoreRing(value: value(for: today), tint: kind.tint(theme), lineWidth: 14, valueSize: ringSize * 0.26)
                    .frame(width: ringSize, height: ringSize)
                    .padding(.top, Space.m)
                    .accessibilityLabel("\(kind.title) score")
                    .accessibilityValue(value(for: today).map { "\($0) percent" } ?? "No data")
                Text(caption(for: today))
                    .font(.system(.headline, weight: .semibold))
                    .foregroundStyle(kind.tint(theme))
                    .padding(.bottom, Space.s)

                switch kind {
                case .sleep: SleepSection(night: today.night, score: today.sleep)
                case .recovery: RecoverySection(score: today.recovery)
                case .strain: StrainSection(strain: today.strain)
                }

                HistoryCard(kind: kind)

                if let contributors = contributors(for: today), !contributors.isEmpty {
                    ContributorsCard(contributors: contributors, tint: kind.tint(theme))
                }

                Card {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("How it's worked out")
                            .font(Typography.cardTitle)
                            .foregroundStyle(theme.primaryText)
                        Text(method)
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [kind.tint(theme), kind.tint(theme).opacity(0.6), theme.canvas]) }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func value(for day: ScoresStore.Day) -> Int? {
        switch kind {
        case .sleep: day.sleep?.value
        case .recovery: day.recovery?.value
        case .strain: day.strain?.value
        }
    }

    private func caption(for day: ScoresStore.Day) -> String {
        switch kind {
        case .sleep: ScoreCopy.sleepCaption(day.sleep?.value)
        case .recovery: ScoreCopy.recoveryCaption(scores.recoveryState)
        case .strain: ScoreCopy.strainCaption(day.strain?.value)
        }
    }

    private func contributors(for day: ScoresStore.Day) -> [ScoreContributor]? {
        switch kind {
        case .sleep: day.sleep?.contributors
        case .recovery: day.recovery?.contributors
        case .strain: nil
        }
    }

    private var method: String {
        switch kind {
        case .sleep:
            "Half the score is how long you slept against your sleep need. The rest is how much of the night you were actually asleep, how much of it was deep or REM sleep, and how close bedtime was to your usual one. Parts without data, like stages from an iPhone-only night, are left out."
        case .recovery:
            "Each morning your heart rate variability and resting heart rate are compared with your own last 30 days, not with other people. Higher HRV and a lower resting rate than usual mean a higher score. Last night's sleep adds a little. It needs \(RecoveryScore.minimumBaselineDays) mornings of data before the first score."
        case .strain:
            "Every minute of the day is weighted by how hard your heart was working between resting and maximum, and hard minutes count for much more than easy ones. Time spent sitting adds nothing. Long, hard days get close to 100 but never pass it."
                + (scores.maxHeartRateIsGuess ? " Your maximum heart rate is estimated at \(Int(scores.maxHeartRate)) bpm. Add your birth year in Settings to make it more accurate." : "")
        }
    }
}

private struct SleepSection: View {
    let night: SleepNight?
    let score: SleepScore?
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: "Last night", symbol: "moon.stars.fill", tint: theme.sleep) {
                    if let night, let bed = night.bedtime, let wake = night.wakeTime {
                        Text("\(bed.formatted(date: .omitted, time: .shortened)) to \(wake.formatted(date: .omitted, time: .shortened))")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                if let night {
                    HStack(alignment: .firstTextBaseline) {
                        Text(ScoreCopy.duration(night.asleep))
                            .font(Typography.metric)
                            .foregroundStyle(theme.primaryText)
                        if let score {
                            Text("of \(ScoreCopy.duration(score.need)) needed")
                                .font(Typography.label)
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                    StageTimeline(night: night)
                        .frame(height: 96)
                    if night.hasStages {
                        StageBreakdown(night: night)
                    }
                } else {
                    Text("No sleep recorded last night. Wear your Apple Watch to bed or turn on Sleep Focus with a sleep schedule in the Health app.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
    }
}

extension SleepStage {
    var label: String {
        switch self {
        case .awake: "Awake"
        case .rem: "REM"
        case .core: "Core"
        case .deep: "Deep"
        case .asleep: "Asleep"
        case .inBed: "In bed"
        }
    }
}

/// The night drawn as lanes (awake, REM, core, deep), like a hypnogram.
/// Drawn by hand rather than with Charts so each block fills its lane.
private struct StageTimeline: View {
    let night: SleepNight
    @Environment(\.theme) private var theme

    var body: some View {
        let lanes: [SleepStage] = night.hasStages ? [.awake, .rem, .core, .deep] : [.awake, .asleep]
        let segments = night.segments.filter { $0.stage != .inBed }
        let start = segments.first?.start ?? .now
        let end = segments.last?.end ?? .now
        let span = max(end.timeIntervalSince(start), 1)
        VStack(spacing: 4) {
            HStack(spacing: Space.xs) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lanes, id: \.self) { lane in
                        Text(lane.label)
                            .font(Typography.micro)
                            .foregroundStyle(theme.secondaryText)
                            .frame(maxHeight: .infinity)
                    }
                }
                .frame(width: 44, alignment: .leading)
                GeometryReader { proxy in
                    let laneHeight = proxy.size.height / CGFloat(lanes.count)
                    ZStack(alignment: .topLeading) {
                        ForEach(lanes.indices, id: \.self) { index in
                            Rectangle()
                                .fill(theme.rule.opacity(0.5))
                                .frame(height: 1)
                                .offset(y: laneHeight * (CGFloat(index) + 0.5))
                        }
                        ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                            let lane = lanes.firstIndex(of: segment.stage == .asleep && night.hasStages ? .core : segment.stage) ?? 0
                            let x = proxy.size.width * segment.start.timeIntervalSince(start) / span
                            let width = max(2, proxy.size.width * segment.duration / span)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(color(for: segment.stage))
                                .frame(width: width, height: laneHeight * 0.7)
                                .offset(x: x, y: laneHeight * (CGFloat(lane) + 0.15))
                        }
                    }
                }
            }
            HStack {
                Text(start, format: .dateTime.hour().minute())
                Spacer()
                Text(end, format: .dateTime.hour().minute())
            }
            .font(Typography.micro)
            .foregroundStyle(theme.tertiaryText)
            .padding(.leading, 44 + Space.xs)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep stages through the night")
    }

    private func color(for stage: SleepStage) -> Color {
        switch stage {
        case .awake, .inBed: theme.warning
        case .rem: theme.sleep.opacity(0.6)
        case .core, .asleep: theme.sleep.opacity(0.85)
        case .deep: theme.sleep
        }
    }
}

private struct StageBreakdown: View {
    let night: SleepNight
    @Environment(\.theme) private var theme

    var body: some View {
        let stages: [SleepStage] = [.deep, .rem, .core, .awake]
        let total = max(night.asleep + night.awake, 1)
        VStack(spacing: Space.xs) {
            ForEach(stages, id: \.self) { stage in
                let duration = night.duration(of: stage)
                HStack {
                    Text(stage.label)
                        .font(Typography.label)
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 64, alignment: .leading)
                    ProgressCapsule(fraction: duration / total, tint: stage == .awake ? theme.warning : theme.sleep)
                    Text(ScoreCopy.duration(duration))
                        .font(.system(.subheadline, design: .rounded, weight: .medium).monospacedDigit())
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 64, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct RecoverySection: View {
    let score: RecoveryScore?
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        let today = scores.todayScores
        HStack(spacing: Space.s) {
            VitalTile(
                title: "HRV", symbol: "waveform.path.ecg", tint: theme.recovery,
                value: today.hrv.map { "\(Int($0.rounded()))" }, unit: "ms",
                note: scores.hrvBaseline.map { "Usual \(Int($0.rounded())) ms" }
            )
            VitalTile(
                title: "Resting HR", symbol: "heart.fill", tint: theme.strain,
                value: today.restingHeartRate.map { "\(Int($0.rounded()))" }, unit: "bpm",
                note: scores.restingBaseline.map { "Usual \(Int($0.rounded())) bpm" }
            )
        }
        if case .learning(let days) = scores.recoveryState {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Learning your normal")
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    ProgressCapsule(fraction: Double(days) / Double(RecoveryScore.minimumBaselineDays), tint: theme.recovery)
                    Text("\(days) of \(RecoveryScore.minimumBaselineDays) mornings so far. Wear your Watch to bed and your first score arrives after that.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        if let value = score?.value {
            let range = DailyBrief.targetStrain(recovery: value)
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Today's strain target")
                            .font(Typography.cardTitle)
                            .foregroundStyle(theme.primaryText)
                        Text("Based on this recovery")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    Spacer()
                    Text("\(range.lowerBound) to \(range.upperBound)%")
                        .font(Typography.metricSmall)
                        .foregroundStyle(theme.strain)
                }
            }
        }
    }
}

private struct StrainSection: View {
    let strain: StrainScore?
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: "Heart rate today", symbol: "heart.fill", tint: theme.strain)
                if scores.heartRateToday.isEmpty {
                    Text("No heart rate yet today. Strain needs an Apple Watch.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Chart(Array(scores.heartRateToday.enumerated()), id: \.offset) { _, point in
                        LineMark(x: .value("Time", point.date), y: .value("BPM", point.bpm))
                            .foregroundStyle(theme.strain)
                            .interpolationMethod(.monotone)
                    }
                    .chartYScale(domain: 40...(max(scores.heartRateToday.map(\.bpm).max() ?? 120, 120) + 10))
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                            AxisValueLabel(format: .dateTime.hour()).foregroundStyle(theme.tertiaryText)
                        }
                    }
                    .chartYAxis {
                        AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                            AxisGridLine().foregroundStyle(theme.rule)
                            AxisValueLabel().foregroundStyle(theme.tertiaryText)
                        }
                    }
                    .frame(height: 140)
                    .accessibilityLabel("Heart rate through the day")
                }
                if let strain {
                    ZoneList(minutes: strain.zoneMinutes)
                }
            }
        }
    }
}

private struct ZoneList: View {
    let minutes: [Double]
    @Environment(\.theme) private var theme
    private let names = ["Zone 1, easy", "Zone 2, steady", "Zone 3, tempo", "Zone 4, threshold", "Zone 5, max"]

    var body: some View {
        let total = max(minutes.reduce(0, +), 1)
        VStack(spacing: Space.xs) {
            ForEach(minutes.indices.reversed(), id: \.self) { index in
                HStack {
                    Text(names[index])
                        .font(Typography.label)
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 136, alignment: .leading)
                    ProgressCapsule(fraction: minutes[index] / total, tint: theme.strain.opacity(0.45 + 0.11 * Double(index)))
                    Text("\(Int(minutes[index].rounded())) min")
                        .font(.system(.subheadline, design: .rounded, weight: .medium).monospacedDigit())
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 60, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct HistoryCard: View {
    let kind: ScoreKind
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        let keys = scores.historyKeys
        let calendar = Calendar.current
        let points: [(Date, Int)] = keys.compactMap { key in
            guard let day = scores.days[key] else { return nil }
            let value: Int? = switch kind {
            case .sleep: day.sleep?.value
            case .recovery: day.recovery?.value
            case .strain: day.strain?.value
            }
            return value.map { (key.startDate(in: calendar), $0) }
        }
        let average = points.isEmpty ? nil : points.map(\.1).reduce(0, +) / points.count
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: "Last two weeks", symbol: "calendar", tint: kind.tint(theme)) {
                    if let average {
                        Text("Average \(average)%")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                Chart {
                    ForEach(points, id: \.0) { date, value in
                        BarMark(x: .value("Day", date, unit: .day), y: .value("Score", value), width: .ratio(0.6))
                            .foregroundStyle(calendar.isDateInToday(date) ? kind.tint(theme) : kind.tint(theme).opacity(0.45))
                            .cornerRadius(4)
                    }
                }
                .chartYScale(domain: 0...100)
                .chartXScale(domain: (keys.first?.startDate(in: calendar) ?? .now)...(keys.last?.interval(in: calendar).end ?? .now))
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 3)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.narrow)).foregroundStyle(theme.tertiaryText)
                    }
                }
                .chartYAxis {
                    AxisMarks(values: [0, 50, 100]) { _ in
                        AxisGridLine().foregroundStyle(theme.rule)
                        AxisValueLabel().foregroundStyle(theme.tertiaryText)
                    }
                }
                .frame(height: 150)
                .overlay {
                    if points.isEmpty {
                        Text("Nothing to show yet.")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                .accessibilityLabel("\(kind.title) over the last two weeks")
            }
        }
    }
}

private struct ContributorsCard: View {
    let contributors: [ScoreContributor]
    let tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("What went into it")
                    .font(Typography.cardTitle)
                    .foregroundStyle(theme.primaryText)
                ForEach(contributors) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.kind.label)
                                .font(Typography.label)
                                .foregroundStyle(theme.primaryText)
                            Spacer()
                            Text(item.kind.verdict(item.quality))
                                .font(Typography.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                        ProgressCapsule(fraction: item.quality, tint: tint, height: 5)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

extension ScoreContributor.Kind {
    var label: String {
        switch self {
        case .sleepDuration: "Hours of sleep"
        case .sleepEfficiency: "Time asleep in bed"
        case .restorativeSleep: "Deep and REM sleep"
        case .sleepConsistency: "Usual bedtime"
        case .heartRateVariability: "Heart rate variability"
        case .restingHeartRate: "Resting heart rate"
        case .previousSleep: "Last night's sleep"
        }
    }

    func verdict(_ quality: Double) -> String {
        switch quality {
        case 0.85...: "Great"
        case 0.6..<0.85: "Good"
        case 0.35..<0.6: "Fair"
        default: "Low"
        }
    }
}
