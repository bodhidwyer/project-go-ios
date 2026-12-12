import SwiftUI
import Charts
import ProjectGoKit

/// Detail for one of the three scores on one day: the big ring, the
/// charts behind it, two weeks of history, what went into the number and
/// how it's worked out.
struct ScoreDetailView: View {
    let kind: ScoreKind
    /// `nil` means today.
    var day: DayKey?
    @Environment(ScoresStore.self) private var scores
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 196

    private var shownDay: DayKey { day ?? scores.today }
    private var isToday: Bool { shownDay == scores.today }

    var body: some View {
        let entry = scores.days[shownDay] ?? ScoresStore.Day()
        // Opened before the first scores land (from a widget, say), the
        // screen holds just the empty ring. The cards rise in once there's
        // something true to put in them, rather than "no readings" first.
        let pending = scores.isFirstLoadPending(access: activity.access)
        ScrollView {
            // The ring fills as the zoom from Today settles, then the cards
            // below rise in one after another.
            VStack(spacing: Space.s) {
                ScoreRing(value: value(for: entry), tint: kind.tint(theme), lineWidth: 16, valueSize: ringSize * 0.25, delay: 0.2)
                    .frame(width: ringSize, height: ringSize)
                    .padding(.top, Space.m)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(kind.title) score")
                    .accessibilityValue(pending ? "Loading" : value(for: entry).map { "\($0) percent" } ?? "No data")
                VStack(spacing: 2) {
                    Text(pending ? " " : caption(for: entry))
                        .font(.app(.headline, weight: .semibold))
                        .foregroundStyle(kind.tint(theme))
                    if !isToday {
                        Text(shownDay.startDate(), format: .dateTime.weekday(.wide).day().month(.wide))
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                .padding(.bottom, Space.s)
                .entrance(1)

                if !pending {
                    switch kind {
                    case .sleep:
                        SleepSection(night: entry.night, score: entry.sleep, isToday: isToday)
                            .entrance(2)
                        BedtimeCard(highlight: shownDay)
                            .entrance(3)
                    case .recovery:
                        RecoverySection(day: shownDay, entry: entry)
                            .entrance(2)
                    case .strain:
                        StrainSection(day: shownDay, entry: entry)
                            .entrance(2)
                    }

                    HistoryCard(kind: kind, highlight: shownDay)
                        .entrance(4)

                    ScoreExplainCard(
                        kind: kind,
                        value: value(for: entry),
                        contributors: contributors(for: entry) ?? [],
                        extra: explainExtra(for: entry)
                    )
                    .entrance(5)

                    if let contributors = contributors(for: entry), !contributors.isEmpty {
                        ContributorsCard(contributors: contributors, tint: kind.tint(theme))
                            .entrance(5)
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
                    .entrance(6)
                }
            }
            // Full width even when only the ring is showing. A scroll view
            // as narrow as its content shrinks the backdrop to a stripe.
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .fixtureScrollAnchor()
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
        case .recovery: isToday ? ScoreCopy.recoveryCaption(scores.recoveryState) : ScoreCopy.recoveryCaption(value: day.recovery?.value)
        case .strain: ScoreCopy.strainCaption(day.strain?.value)
        }
    }

    /// Numbers the explanation needs beyond the contributors.
    private func explainExtra(for day: ScoresStore.Day) -> String {
        switch kind {
        case .sleep:
            guard let night = day.night else { return "" }
            return "Asleep \(ScoreCopy.duration(night.asleep)), awake \(ScoreCopy.duration(night.awake))"
        case .recovery:
            return ""
        case .strain:
            guard let strain = day.strain else { return "" }
            return "Minutes in heart-rate zones 1 to 5: \(strain.zoneMinutes.map { String(Int($0)) }.joined(separator: ", "))"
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

// MARK: Sleep

private struct SleepSection: View {
    let night: SleepNight?
    let score: SleepScore?
    let isToday: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: isToday ? "Last night" : "That night", symbol: "moon.stars.fill", tint: theme.sleep) {
                    // Asleep, not in bed: the chart below can run a few
                    // minutes past this when you lay awake before getting up.
                    if let night, let bed = night.bedtime, let wake = night.wakeTime {
                        Text("Asleep \(bed.formatted(date: .omitted, time: .shortened)) to \(wake.formatted(date: .omitted, time: .shortened))")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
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
                        .frame(height: 112)
                        .drawsOn(delay: 0.35, duration: 1.1)
                    if night.hasStages {
                        StageBreakdown(night: night)
                    }
                } else {
                    Text("No sleep recorded. Wear your Apple Watch to bed or turn on Sleep Focus with a sleep schedule in the Health app.")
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

    func color(_ theme: Theme) -> Color {
        switch self {
        case .awake, .inBed: theme.sleepAwake
        case .rem: theme.sleepREM
        case .core, .asleep: theme.sleepCore
        case .deep: theme.sleepDeep
        }
    }
}

/// The night drawn as lanes (awake, REM, core, deep), like a hypnogram,
/// with thin joins between stages so it reads as one line through the night.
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
                            .foregroundStyle(lane.color(theme))
                            .frame(maxHeight: .infinity)
                    }
                }
                .frame(width: 44, alignment: .leading)
                GeometryReader { proxy in
                    let laneHeight = proxy.size.height / CGFloat(lanes.count)
                    let blockHeight = laneHeight * 0.62
                    ZStack(alignment: .topLeading) {
                        ForEach(lanes.indices, id: \.self) { index in
                            Rectangle()
                                .fill(theme.rule.opacity(0.45))
                                .frame(height: 1)
                                .offset(y: laneHeight * (CGFloat(index) + 0.5))
                        }
                        ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                            let lane = laneIndex(segment.stage, lanes: lanes)
                            let x = proxy.size.width * segment.start.timeIntervalSince(start) / span
                            let width = max(2, proxy.size.width * segment.duration / span)
                            // A hairline from this block to the next one's lane.
                            if index + 1 < segments.count {
                                let next = laneIndex(segments[index + 1].stage, lanes: lanes)
                                let top = laneHeight * (CGFloat(min(lane, next)) + 0.5)
                                let height = laneHeight * CGFloat(abs(next - lane))
                                Rectangle()
                                    .fill(theme.secondaryText.opacity(0.35))
                                    .frame(width: 1, height: height)
                                    .offset(x: x + width - 0.5, y: top)
                            }
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(segment.stage.color(theme))
                                .frame(width: width, height: blockHeight)
                                .offset(x: x, y: laneHeight * (CGFloat(lane) + 0.5) - blockHeight / 2)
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
        .accessibilityValue(lanes.filter { $0 != .awake }.map { "\($0.label) \(ScoreCopy.duration(night.duration(of: $0)))" }.joined(separator: ", "))
    }

    private func laneIndex(_ stage: SleepStage, lanes: [SleepStage]) -> Int {
        let mapped: SleepStage = stage == .asleep && night.hasStages ? .core : stage
        return lanes.firstIndex(of: mapped) ?? 0
    }
}

private struct StageBreakdown: View {
    let night: SleepNight
    @Environment(\.theme) private var theme

    var body: some View {
        let stages: [SleepStage] = [.deep, .rem, .core, .awake]
        let total = max(night.asleep + night.awake, 1)
        VStack(spacing: Space.xs) {
            ForEach(Array(stages.enumerated()), id: \.element) { index, stage in
                let duration = night.duration(of: stage)
                HStack {
                    Circle()
                        .fill(stage.color(theme))
                        .frame(width: 8, height: 8)
                    Text(stage.label)
                        .font(Typography.label)
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 56, alignment: .leading)
                    ProgressCapsule(fraction: duration / total, tint: stage.color(theme), fillsOnAppear: true, delay: 0.45 + Double(index) * 0.08)
                    Text(ScoreCopy.duration(duration))
                        .font(.app(.subheadline, weight: .medium).monospacedDigit())
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 64, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// When you fell asleep and woke up over the last two weeks, as bars from
/// bedtime down to wake time, with your usual bedtime marked.
private struct BedtimeCard: View {
    let highlight: DayKey
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Bars start as a sliver at bedtime and grow down to wake time.
    @State private var grown = false

    private struct Night: Identifiable {
        let day: Date
        /// Minutes after 6 PM the evening before.
        let bed: Double
        let wake: Double
        let isHighlighted: Bool
        var id: Date { day }
    }

    var body: some View {
        let calendar = Calendar.current
        let nights: [Night] = scores.historyKeys.compactMap { key in
            guard let night = scores.days[key]?.night, let bed = night.bedtime, let wake = night.wakeTime else { return nil }
            let evening = key.startDate(in: calendar).addingTimeInterval(-6 * 3_600)
            return Night(
                day: key.startDate(in: calendar),
                bed: bed.timeIntervalSince(evening) / 60,
                wake: wake.timeIntervalSince(evening) / 60,
                isHighlighted: key == highlight
            )
        }
        let usualBed = median(nights.map(\.bed))
        let low = ((nights.map(\.bed).min() ?? 240) - 30).rounded(.down)
        let high = ((nights.map(\.wake).max() ?? 780) + 30).rounded(.up)
        let lowHour = floor(low / 60) * 60
        let highHour = ceil(high / 60) * 60
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: "Bedtime and wake time", symbol: "bed.double.fill", tint: theme.sleep) {
                    if let usualBed {
                        Text("Usually asleep by \(clock(usualBed))")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                if nights.isEmpty {
                    Text("Nothing to show yet.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Chart {
                        ForEach(nights) { night in
                            BarMark(
                                x: .value("Night", night.day, unit: .day),
                                yStart: .value("Asleep", -night.bed),
                                yEnd: .value("Awake", -(grown ? night.wake : min(night.bed + 10, night.wake))),
                                width: .ratio(0.55)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [theme.sleepDeep, theme.sleepREM].map { night.isHighlighted ? $0 : $0.opacity(0.55) },
                                    startPoint: .top, endPoint: .bottom
                                )
                            )
                            .cornerRadius(5)
                        }
                        if let usualBed {
                            RuleMark(y: .value("Usual", -usualBed))
                                .foregroundStyle(theme.secondaryText.opacity(0.6))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        }
                    }
                    .chartYScale(domain: -highHour...(-lowHour))
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: 3)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                                .foregroundStyle(theme.tertiaryText)
                        }
                    }
                    .chartYAxis {
                        AxisMarks(values: stride(from: -highHour, through: -lowHour, by: 120).map { $0 }) { value in
                            AxisGridLine().foregroundStyle(theme.rule.opacity(0.6))
                            AxisValueLabel {
                                if let minutes = value.as(Double.self) {
                                    Text(clock(-minutes)).foregroundStyle(theme.tertiaryText)
                                }
                            }
                        }
                    }
                    .frame(height: 180)
                    .onAppear {
                        guard !grown else { return }
                        withAnimation(Motion.resolve(Motion.fill.delay(0.4), reduceMotion)) { grown = true }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Bedtime and wake time over the last two weeks")
                    .accessibilityValue(usualBed.map { "Usually asleep by \(clock($0))" } ?? "")
                }
            }
        }
    }

    private func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// Minutes after 6 PM as a clock time.
    private func clock(_ minutes: Double) -> String {
        let base = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
        return base.addingTimeInterval(minutes * 60).formatted(date: .omitted, time: .shortened)
    }
}

// MARK: Recovery

private struct RecoverySection: View {
    let day: DayKey
    let entry: ScoresStore.Day
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        let isToday = day == scores.today
        if isToday, case .learning(let days) = scores.recoveryState {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Learning your normal")
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    ProgressCapsule(fraction: Double(days) / Double(RecoveryScore.minimumBaselineDays), tint: theme.recovery, fillsOnAppear: true, delay: 0.3)
                    Text("\(days) of \(RecoveryScore.minimumBaselineDays) mornings so far. Wear your Watch to bed and your first score arrives after that.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        if let value = entry.recovery?.value {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(isToday ? "Today's strain target" : "Strain target that day")
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    StrainTargetBar(target: DailyBrief.targetStrain(recovery: value), current: entry.strain?.value)
                }
            }
        }
        TrendLineCard(
            title: "Heart rate variability", symbol: "waveform.path.ecg", tint: theme.recovery, unit: "ms",
            values: scores.historyKeys.compactMap { key in scores.hrvByDay[key].map { (key, $0) } },
            usual: scores.hrvUsualRange, highlight: day, higherIsBetter: true
        )
        TrendLineCard(
            title: "Resting heart rate", symbol: "heart.fill", tint: theme.strain, unit: "bpm",
            values: scores.historyKeys.compactMap { key in scores.restingByDay[key].map { (key, $0) } },
            usual: scores.restingUsualRange, highlight: day, higherIsBetter: false
        )
    }
}

/// Two weeks of a daily vital as a line, over a band for the usual range
/// (the last 30 days, one standard deviation either side of the average).
private struct TrendLineCard: View {
    let title: String
    let symbol: String
    let tint: Color
    let unit: String
    let values: [(DayKey, Double)]
    let usual: ClosedRange<Double>?
    let highlight: DayKey
    let higherIsBetter: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        let calendar = Calendar.current
        let points = values.map { (date: $0.0.startDate(in: calendar), value: $0.1, isHighlighted: $0.0 == highlight) }
        let shown = values.first { $0.0 == highlight }?.1
        let all = points.map(\.value) + [usual?.lowerBound, usual?.upperBound].compactMap { $0 }
        let low = (all.min() ?? 0) - 4
        let high = (all.max() ?? 100) + 4
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: title, symbol: symbol, tint: tint) {
                    if let shown {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text("\(Int(shown.rounded()))")
                                .font(.app(.headline, weight: .semibold).monospacedDigit())
                                .foregroundStyle(theme.primaryText)
                            Text(unit)
                                .font(Typography.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                }
                if points.isEmpty {
                    Text("No readings in the last two weeks. HRV and resting heart rate come from an Apple Watch.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Chart {
                        if let usual, let first = points.first?.date, let last = points.last?.date {
                            RectangleMark(
                                xStart: .value("From", first),
                                xEnd: .value("To", last),
                                yStart: .value("Low", usual.lowerBound),
                                yEnd: .value("High", usual.upperBound)
                            )
                            .foregroundStyle(tint.opacity(0.12))
                        }
                        ForEach(points, id: \.date) { point in
                            LineMark(x: .value("Day", point.date), y: .value(unit, point.value))
                                .foregroundStyle(tint)
                                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                                .interpolationMethod(.monotone)
                            PointMark(x: .value("Day", point.date), y: .value(unit, point.value))
                                .foregroundStyle(point.isHighlighted ? tint : theme.card)
                                .symbolSize(point.isHighlighted ? 80 : 26)
                        }
                    }
                    .chartYScale(domain: low...high)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: 3)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                                .foregroundStyle(theme.tertiaryText)
                        }
                    }
                    .chartYAxis {
                        AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                            AxisGridLine().foregroundStyle(theme.rule.opacity(0.6))
                            AxisValueLabel().foregroundStyle(theme.tertiaryText)
                        }
                    }
                    .frame(height: 150)
                    .plotDrawsOn(delay: 0.4, duration: 0.9)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(title) over the last two weeks")
                    .accessibilityValue(note(shown: shown))
                    Text(note(shown: shown))
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func note(shown: Double?) -> String {
        guard let usual else { return "The shaded usual range appears after a few more mornings." }
        let range = "Usual range \(Int(usual.lowerBound.rounded())) to \(Int(usual.upperBound.rounded())) \(unit)."
        guard let shown else { return range }
        if usual.contains(shown) { return "\(range) This day sits inside it." }
        let better = (shown > usual.upperBound) == higherIsBetter
        return "\(range) This day is \(shown > usual.upperBound ? "above" : "below") it, which usually means \(better ? "you're well recovered" : "your body is under more stress than usual")."
    }
}

// MARK: Strain

private struct StrainSection: View {
    let day: DayKey
    let entry: ScoresStore.Day
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        let points = scores.heartByDay[day] ?? []
        let resting = scores.restingHeartRate(on: day)
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: "Heart rate", symbol: "heart.fill", tint: theme.strain) {
                    if let peak = points.map(\.bpm).max() {
                        Text("Peak \(Int(peak.rounded())) bpm")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                if points.isEmpty {
                    Text("No heart rate for this day. Strain needs an Apple Watch.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    ZonedHeartRateChart(points: points, day: day, resting: resting, maxHeartRate: scores.maxHeartRate)
                        .frame(height: 170)
                        .plotDrawsOn(delay: 0.35, duration: 1.2)
                }
                if let strain = entry.strain {
                    ZoneList(minutes: strain.zoneMinutes, resting: resting, maxHeartRate: scores.maxHeartRate)
                }
            }
        }
        SessionsCard(sessions: entry.sessions, resting: resting, maxHeartRate: scores.maxHeartRate)
    }
}

/// Heart rate through the day, with the line coloured by zone over faint
/// zone bands.
private struct ZonedHeartRateChart: View {
    let points: [HeartRatePoint]
    let day: DayKey
    let resting: Double
    let maxHeartRate: Double
    @Environment(\.theme) private var theme

    private struct Piece: Identifiable {
        let id: Int
        let segment: Int
        let zone: Int
        let date: Date
        let bpm: Double
    }

    private struct Band: Identifiable {
        let zone: Int
        let low: Double
        let high: Double
        var id: Int { zone }
    }

    var body: some View {
        let interval = day.interval(in: .current)
        let peak = points.map(\.bpm).max() ?? 120
        let top = max(peak, resting + 0.85 * (maxHeartRate - resting)) + 6
        let bottom = max(30, (points.map(\.bpm).min() ?? resting) - 8)
        Chart {
            ForEach(bands) { band in
                RectangleMark(
                    xStart: .value("Start", interval.start),
                    xEnd: .value("End", interval.end),
                    yStart: .value("Low", band.low),
                    yEnd: .value("High", min(band.high, top))
                )
                .foregroundStyle(theme.zone(band.zone).opacity(0.07))
            }
            ForEach(pieces) { piece in
                LineMark(
                    x: .value("Time", piece.date),
                    y: .value("BPM", piece.bpm),
                    series: .value("Segment", piece.segment)
                )
                .foregroundStyle(theme.zone(piece.zone))
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)
            }
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartYScale(domain: bottom...top)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisValueLabel(format: .dateTime.hour()).foregroundStyle(theme.tertiaryText)
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(theme.rule.opacity(0.5))
                AxisValueLabel().foregroundStyle(theme.tertiaryText)
            }
        }
        .chartLegend(.hidden)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heart rate through the day, coloured by zone")
    }

    private var reserve: Double { max(maxHeartRate - resting, 1) }

    private var bands: [Band] {
        let bounds = StrainScore.zoneBounds
        return bounds.indices.map { index in
            let upper = index + 1 < bounds.count ? bounds[index + 1] : 1.1
            return Band(zone: index + 1, low: resting + bounds[index] * reserve, high: resting + upper * reserve)
        }
    }

    private func zone(for bpm: Double) -> Int {
        let fraction = (bpm - resting) / reserve
        return StrainScore.zoneBounds.lastIndex(where: { fraction >= $0 }).map { $0 + 1 } ?? 0
    }

    /// Splits the line wherever the zone changes (sharing the joining point
    /// so it stays continuous) and wherever readings stop for a while.
    private var pieces: [Piece] {
        var result: [Piece] = []
        var segment = 0
        var current: Int?
        var previous: Date?
        for point in points.sorted(by: { $0.date < $1.date }) {
            let pointZone = self.zone(for: point.bpm)
            if let previous, point.date.timeIntervalSince(previous) > 10 * 60 {
                segment += 1
            } else if let current, current != pointZone {
                result.append(Piece(id: result.count, segment: segment, zone: current, date: point.date, bpm: point.bpm))
                segment += 1
            }
            current = pointZone
            previous = point.date
            result.append(Piece(id: result.count, segment: segment, zone: pointZone, date: point.date, bpm: point.bpm))
        }
        return result
    }
}

private struct ZoneList: View {
    let minutes: [Double]
    let resting: Double
    let maxHeartRate: Double
    @Environment(\.theme) private var theme
    private let names = ["Easy", "Steady", "Tempo", "Threshold", "Max"]

    var body: some View {
        let total = max(minutes.reduce(0, +), 1)
        let reserve = maxHeartRate - resting
        let bounds = StrainScore.zoneBounds
        VStack(spacing: Space.xs) {
            ForEach(minutes.indices.reversed(), id: \.self) { index in
                let low = Int((resting + bounds[index] * reserve).rounded())
                let high = index + 1 < bounds.count ? Int((resting + bounds[index + 1] * reserve).rounded()) - 1 : nil
                HStack(spacing: Space.xs) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(theme.zone(index + 1))
                        .frame(width: 4, height: 28)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Zone \(index + 1), \(names[index].lowercased())")
                            .font(Typography.label)
                            .foregroundStyle(theme.primaryText)
                        Text(high.map { "\(low) to \($0) bpm" } ?? "\(low) bpm and up")
                            .font(Typography.micro)
                            .foregroundStyle(theme.tertiaryText)
                    }
                    .frame(width: 132, alignment: .leading)
                    ProgressCapsule(fraction: minutes[index] / total, tint: theme.zone(index + 1), fillsOnAppear: true, delay: 0.45 + Double(minutes.count - 1 - index) * 0.08)
                    Text("\(Int(minutes[index].rounded())) min")
                        .font(.app(.subheadline, weight: .medium).monospacedDigit())
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 60, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Walks, runs and workouts found in the day's heart rate.
private struct SessionsCard: View {
    let sessions: [ActivitySession]
    let resting: Double
    let maxHeartRate: Double
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Activity found", symbol: "figure.mixed.cardio", tint: theme.strain) {
                    if !sessions.isEmpty {
                        Text(ScoreCopy.duration(sessions.reduce(0) { $0 + $1.duration }))
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                if sessions.isEmpty {
                    Text("No walks or workouts found. Anything over eight minutes with a raised heart rate shows up here, whether or not you started a workout.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(sessions) { session in
                        let intensity = session.intensity(restingHeartRate: resting, maxHeartRate: maxHeartRate)
                        HStack(spacing: Space.s) {
                            Image(systemName: intensity.symbol)
                                .font(.system(.subheadline, weight: .bold))
                                .foregroundStyle(theme.strain)
                                .frame(width: 36, height: 36)
                                .background(theme.strain.opacity(0.16), in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text(intensity.title)
                                    .font(Typography.cardTitle)
                                    .foregroundStyle(theme.primaryText)
                                Text("\(session.start.formatted(date: .omitted, time: .shortened)) to \(session.end.formatted(date: .omitted, time: .shortened))")
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.secondaryText)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(ScoreCopy.duration(session.duration))
                                    .font(.app(.subheadline, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(theme.primaryText)
                                Text("\(Int(session.averageBPM.rounded())) bpm avg")
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.secondaryText)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

// MARK: Shared

private struct HistoryCard: View {
    let kind: ScoreKind
    let highlight: DayKey
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        let keys = scores.historyKeys
        let calendar = Calendar.current
        let points: [(date: Date, value: Int, isHighlighted: Bool)] = keys.compactMap { key in
            guard let day = scores.days[key] else { return nil }
            let value: Int? = switch kind {
            case .sleep: day.sleep?.value
            case .recovery: day.recovery?.value
            case .strain: day.strain?.value
            }
            return value.map { (date: key.startDate(in: calendar), value: $0, isHighlighted: key == highlight) }
        }
        let average = points.isEmpty ? nil : points.map(\.value).reduce(0, +) / points.count
        let tint = kind.tint(theme)
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                CardTitle(title: "Last two weeks", symbol: "calendar", tint: tint) {
                    if let average {
                        Text("Average \(average)%")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                Chart {
                    ForEach(points, id: \.date) { point in
                        BarMark(x: .value("Day", point.date, unit: .day), y: .value("Score", grown ? point.value : 0), width: .ratio(0.6))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: point.isHighlighted ? [tint, tint.opacity(0.7)] : [tint.opacity(0.5), tint.opacity(0.25)],
                                    startPoint: .top, endPoint: .bottom
                                )
                            )
                            .cornerRadius(5)
                    }
                    if let average {
                        RuleMark(y: .value("Average", average))
                            .foregroundStyle(theme.secondaryText.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartYScale(domain: 0...100)
                .chartXScale(domain: (keys.first?.startDate(in: calendar) ?? .now)...(keys.last?.interval(in: calendar).end ?? .now))
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 3)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(theme.tertiaryText)
                    }
                }
                .chartYAxis {
                    AxisMarks(values: [0, 50, 100]) { _ in
                        AxisGridLine().foregroundStyle(theme.rule.opacity(0.6))
                        AxisValueLabel().foregroundStyle(theme.tertiaryText)
                    }
                }
                .frame(height: 150)
                .onAppear {
                    guard !grown else { return }
                    withAnimation(Motion.resolve(Motion.rise.delay(0.45), reduceMotion)) { grown = true }
                }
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
                ForEach(Array(contributors.enumerated()), id: \.element.id) { index, item in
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
                        ProgressCapsule(fraction: item.quality, tint: tint, height: 5, fillsOnAppear: true, delay: 0.4 + Double(index) * 0.08)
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
