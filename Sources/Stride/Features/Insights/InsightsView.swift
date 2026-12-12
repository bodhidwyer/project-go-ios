import SwiftUI
import Charts
import ProjectGoKit

/// History by week, month or year for everything the app tracks. Every
/// figure comes from recorded days only; when a period is too thin to say
/// anything useful, the screen says that instead of guessing.
struct InsightsView: View {
    enum Measure: String, CaseIterable, Identifiable {
        case steps, water, sleep, deep, rem, sleepDuration, recovery, strain, hrv, resting
        var id: Self { self }

        var title: String {
            switch self {
            case .steps: "Steps"
            case .water: "Water"
            case .sleep: "Sleep"
            case .deep: "Deep sleep"
            case .rem: "REM sleep"
            case .sleepDuration: "Sleep time"
            case .recovery: "Recovery"
            case .strain: "Strain"
            case .hrv: "HRV"
            case .resting: "Resting HR"
            }
        }

        var symbol: String {
            switch self {
            case .steps: "figure.walk"
            case .water: "drop.fill"
            case .sleep: "moon.fill"
            case .deep: "moon.zzz.fill"
            case .rem: "sparkles"
            case .sleepDuration: "bed.double.fill"
            case .recovery: "bolt.heart.fill"
            case .strain: "flame.fill"
            case .hrv: "waveform.path.ecg"
            case .resting: "heart.fill"
            }
        }

        func tint(_ theme: Theme) -> Color {
            switch self {
            case .steps: theme.activity
            case .water: theme.hydration
            case .sleep, .deep, .rem, .sleepDuration: theme.sleep
            case .recovery, .hrv: theme.recovery
            case .strain, .resting: theme.strain
            }
        }

        /// Steps and water have goals; the rest are compared with themselves.
        var hasGoal: Bool { self == .steps || self == .water }
        /// Vitals move a little around a level, so they read better as a line.
        var drawsLine: Bool { self == .hrv || self == .resting }
        var isScore: Bool { self == .sleep || self == .recovery || self == .strain }
        /// Steps, water and strain keep adding up until midnight.
        var buildsThroughTheDay: Bool { self == .steps || self == .water || self == .strain }
    }

    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var metric: Measure = .steps
    @State private var kind: PeriodKind = .week
    @State private var period: Period = .containing(DayKey(.now), kind: .week)
    @State private var selection: Date?
    /// Which side the next period's chart slides in from. `nil` fades
    /// instead, for switching between week, month and year.
    @State private var travel: Edge?

    private let calendar = Calendar.current
    private var today: DayKey { DayKey(.now, calendar: calendar) }

    var body: some View {
        @Bindable var router = router
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    MeasurePicker(selection: Binding(get: { metric }, set: { show($0) }))
                    Picker("Range", selection: $kind) {
                        Text("Week").tag(PeriodKind.week)
                        Text("Month").tag(PeriodKind.month)
                        Text("Year").tag(PeriodKind.year)
                    }
                    .pickerStyle(.segmented)
                    Card {
                        VStack(alignment: .leading, spacing: Space.m) {
                            periodHeader
                            InsightsChart(
                                bars: bars,
                                domain: chartDomain,
                                unit: kind == .year ? .month : .day,
                                goal: metric.hasGoal ? goalLine : nil,
                                tint: metric.tint(theme),
                                drawsLine: metric.drawsLine,
                                isPercent: metric.isScore,
                                isLoading: isLoading,
                                valueLabel: format,
                                selection: $selection
                            )
                            .id(ChartKey(period: period, metric: metric))
                            .transition(reduceMotion ? AnyTransition.opacity : travel.map { AnyTransition.push(from: $0) } ?? AnyTransition.opacity)
                            .frame(height: 220)
                            .clipped()
                            selectionDetail
                            if let note = coverageNote {
                                Text(note)
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    statsCard
                    NavigationLink {
                        WeeklyAIRecapView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "sparkles").foregroundStyle(theme.highlight)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("On-device Coach recaps").font(Typography.label.weight(.semibold))
                                    Text("Weekly and monthly summaries of movement, water and recovery")
                                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        CorrelationExplorerView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "chart.xyaxis.line").foregroundStyle(theme.recovery)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Personal correlations · Plus").font(Typography.label.weight(.semibold))
                                    Text("Explore your sleep, movement and recovery patterns")
                                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        WeeklyHabitExperimentView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "sparkles.rectangle.stack").foregroundStyle(theme.highlight)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Weekly habit experiment · Plus").font(Typography.label.weight(.semibold))
                                    Text("Try one measured, manageable change")
                                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        ChallengesView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "person.2").foregroundStyle(theme.strain)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Challenges with friends · Plus").font(Typography.label.weight(.semibold))
                                    Text("Private step challenges, shared by link")
                                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        RouteHistoryView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "map").foregroundStyle(theme.activity)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Routes and pace · Plus").font(Typography.label.weight(.semibold))
                                    Text("Your recorded walks on a map, and how your pace is changing")
                                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        YearOverYearView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "calendar.badge.clock").foregroundStyle(theme.hydration)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Your seasonal baseline · Plus").font(Typography.label.weight(.semibold))
                                    Text("Compare the same stretch last year")
                                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(theme.tertiaryText)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, Space.m)
                .padding(.bottom, Space.xxl)
            }
            .scrollIndicators(.hidden)
            .fixtureScrollAnchor()
            .navigationDestination(isPresented: $router.showChallenges) { ChallengesView() }
            .background { AmbientBackdrop(tints: [metric.tint(theme), theme.recovery, theme.sleep]) }
            .navigationTitle("Trends")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ProgressCalendarView()
                    } label: {
                        Image(systemName: "calendar")
                    }
                    .accessibilityLabel("Monthly activity calendar")
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ReportExportView()
                    } label: {
                        Image(systemName: "doc.text")
                    }
                    .accessibilityLabel("Reports and exports")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        RecapView()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share a recap")
                }
            }
            .onChange(of: kind) { _, newKind in
                travel = nil
                withAnimation(Motion.resolve(Motion.swap, reduceMotion)) {
                    period = .containing(today, kind: newKind, calendar: calendar)
                    selection = nil
                }
            }
            .onChange(of: metric) { _, _ in
                Haptics.tick()
                selection = nil
            }
            .task { await playDemo() }
        }
    }

    // MARK: Data

    private var values: [DayKey: Double] {
        switch metric {
        case .steps:
            return activity.dailySteps
        case .water:
            let start = today.adding(days: -activity.historyDays, calendar: calendar)
            return hydration.dailyTotals(in: start...today)
        case .sleep: return scores.series(.sleep)
        case .deep:
            return scores.days.compactMapValues { day in day.night.map { $0.duration(of: .deep) / 3_600 } }
        case .rem:
            return scores.days.compactMapValues { day in day.night.map { $0.duration(of: .rem) / 3_600 } }
        case .sleepDuration:
            return scores.days.compactMapValues { day in day.night.map { $0.asleep / 3_600 } }
        case .recovery: return scores.series(.recovery)
        case .strain: return scores.series(.strain)
        case .hrv: return scores.hrvByDay
        case .resting: return scores.restingByDay
        }
    }

    /// Straight after launch the first load may still be running. An empty
    /// chart then means "not yet", so it shouldn't say there's no data.
    private var isLoading: Bool {
        switch metric {
        case .steps: activity.isFirstLoadPending
        case .water: false
        case .sleep, .deep, .rem, .sleepDuration, .recovery, .strain, .hrv, .resting: scores.isFirstLoadPending(access: activity.access)
        }
    }

    private var goals: GoalHistory {
        switch metric {
        case .steps: preferences.stepGoalHistory(from: period.days.lowerBound, through: today)
        case .water: preferences.snapshot.waterGoals
        default: GoalHistory(fallback: 0)
        }
    }

    private var summary: PeriodSummary {
        PeriodSummary(period: period, values: values, goals: goals, today: today, calendar: calendar)
    }

    private var previousSummary: PeriodSummary {
        PeriodSummary(period: period.previous(calendar: calendar), values: values, goals: goals, today: today, calendar: calendar)
    }

    /// What the comparison line uses. A total that's still adding up would
    /// make every morning look like a slump, so it leaves today out.
    private var finishedDaysSummary: PeriodSummary {
        guard metric.buildsThroughTheDay else { return summary }
        return PeriodSummary(period: period, values: values, goals: goals, today: today.adding(days: -1, calendar: calendar), calendar: calendar)
    }

    /// Days in a week or month; monthly daily averages in a year. A year of
    /// 365 thin bars says less than twelve honest ones.
    private var bars: [InsightsChart.Bar] {
        let values = self.values
        if kind == .year {
            var totals: [Date: Double] = [:]
            var counts: [Date: Int] = [:]
            for day in period.days.days(calendar: calendar) where day <= today {
                guard let value = values[day],
                      let month = calendar.dateInterval(of: .month, for: day.startDate(in: calendar))?.start else { continue }
                totals[month, default: 0] += value
                counts[month, default: 0] += 1
            }
            return totals.map { month, total in
                InsightsChart.Bar(date: month, value: total / Double(counts[month] ?? 1), metGoal: false)
            }
            .sorted { $0.date < $1.date }
        }
        return period.days.days(calendar: calendar).compactMap { day in
            guard day <= today, let value = values[day] else { return nil }
            let met = metric.hasGoal && GoalProgress(value: value, goal: goals.goal(on: day)).isComplete
            return .init(date: day.startDate(in: calendar), value: value, metGoal: met)
        }
    }

    /// The whole period, so a week with two days of data still draws seven
    /// slots instead of two fat bars.
    private var chartDomain: ClosedRange<Date> {
        let start = period.days.lowerBound.startDate(in: calendar)
        let end = period.days.upperBound.adding(days: 1, calendar: calendar).startDate(in: calendar)
        return start...end
    }

    private var goalLine: Double {
        goals.goal(on: min(period.days.upperBound, today))
    }

    private func format(_ value: Double) -> String {
        switch metric {
        case .steps: value.formatted(.number.precision(.fractionLength(0)))
        case .water: VolumeFormat.short(value, preferences.snapshot.volumeUnit)
        case .sleep, .recovery, .strain: "\(Int(value.rounded()))%"
        case .deep, .rem, .sleepDuration: ScoreCopy.duration(value * 3_600)
        case .hrv: "\(Int(value.rounded())) ms"
        case .resting: "\(Int(value.rounded())) bpm"
        }
    }

    /// Scores are worked out from detailed Health data, so they cover a
    /// shorter stretch than steps and water.
    private var coverageNote: String? {
        switch metric {
        case .strain: "Strain covers the last \(scores.historyDays) days."
        case .sleep, .deep, .rem, .sleepDuration, .recovery: kind == .year ? "Sleep stages and recovery cover the last \(scores.trendDays) days." : nil
        default: nil
        }
    }

    // MARK: Header

    private var periodHeader: some View {
        let canGoForward = period.days.upperBound < today
        return HStack {
            Button {
                move(to: period.previous(calendar: calendar))
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(.subheadline, weight: .bold))
                    .frame(width: 36, height: 36)
                    .glassSurface(in: Circle(), interactive: true, fallback: theme.cardRaised)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Previous \(kind.rawValue)")
            Spacer()
            VStack(spacing: 2) {
                Text(periodTitle)
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Text(periodRange)
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button {
                move(to: period.next(calendar: calendar))
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(.subheadline, weight: .bold))
                    .frame(width: 36, height: 36)
                    .glassSurface(in: Circle(), interactive: true, fallback: theme.cardRaised)
                    .frame(width: 44, height: 44)
            }
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)
            .accessibilityLabel("Next \(kind.rawValue)")
        }
        .foregroundStyle(theme.primaryText)
        .buttonStyle(CardButtonStyle())
    }

    /// Motion recordings only (`-PGDemo trends` in a Debug build).
    private func playDemo() async {
        #if DEBUG
        guard DemoScript.name == "trends" else { return }
        guard await DemoScript.wait(2.6) else { return }
        show(.sleep)
        guard await DemoScript.wait(2.2) else { return }
        move(to: period.previous(calendar: calendar))
        guard await DemoScript.wait(2.2) else { return }
        move(to: period.next(calendar: calendar))
        guard await DemoScript.wait(2.2) else { return }
        show(.hrv)
        #endif
    }

    /// The chart is rebuilt for each period and each measure.
    private struct ChartKey: Hashable {
        let period: Period
        let metric: Measure
    }

    /// Switches measure. The old chart fades out while the new one fades in
    /// and grows, because Swift Charts can't blend one measure's colours
    /// into another's: morphing the bars left the old colour on screen
    /// until the heights had settled, then snapped.
    private func show(_ measure: Measure) {
        guard measure != metric else { return }
        guard travel != nil else {
            withAnimation(Motion.resolve(Motion.glide, reduceMotion)) {
                metric = measure
                selection = nil
            }
            return
        }
        // After a slide, clear the direction a frame ahead, as `move(to:)`
        // sets it, so the outgoing chart fades instead of sliding off the
        // way the last period came in.
        travel = nil
        Task {
            withAnimation(Motion.resolve(Motion.glide, reduceMotion)) {
                metric = measure
                selection = nil
            }
        }
    }

    /// Earlier periods slide in from the left and later ones from the
    /// right, like turning pages.
    private func move(to newPeriod: Period) {
        Haptics.tick()
        // Set the direction a frame ahead, so the outgoing chart leaves
        // the same way the new one comes in.
        travel = newPeriod.days.lowerBound < period.days.lowerBound ? .leading : .trailing
        Task {
            withAnimation(Motion.resolve(Motion.glide, reduceMotion)) {
                period = newPeriod
                selection = nil
            }
        }
    }

    private var periodTitle: String {
        let current = Period.containing(today, kind: kind, calendar: calendar)
        if period == current {
            switch kind {
            case .week: return "This week"
            case .month: return "This month"
            case .year: return "This year"
            case .day: return "Today"
            }
        }
        if period == current.previous(calendar: calendar) {
            switch kind {
            case .week: return "Last week"
            case .month: return "Last month"
            case .year: return "Last year"
            case .day: return "Yesterday"
            }
        }
        let start = period.days.lowerBound.startDate(in: calendar)
        switch kind {
        case .year: return start.formatted(.dateTime.year())
        case .month: return start.formatted(.dateTime.month(.wide).year())
        default: return "Week of \(start.formatted(.dateTime.day().month(.abbreviated)))"
        }
    }

    private var periodRange: String {
        let start = period.days.lowerBound.startDate(in: calendar)
        let end = period.days.upperBound.startDate(in: calendar)
        return (start..<end.addingTimeInterval(1)).formatted(.interval.day().month(.abbreviated).year())
    }

    // MARK: Selection and stats

    @ViewBuilder
    private var selectionDetail: some View {
        if let selection, let bar = bars.first(where: {
            calendar.isDate($0.date, equalTo: selection, toGranularity: kind == .year ? .month : .day)
        }) {
            HStack(alignment: .firstTextBaseline) {
                Text(bar.date, format: kind == .year ? .dateTime.month(.wide) : .dateTime.weekday(.wide).day().month())
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                Spacer()
                Text(kind == .year ? "\(format(bar.value)) a day" : format(bar.value))
                    .font(Typography.metric)
                    .foregroundStyle(theme.primaryText)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var statsCard: some View {
        let summary = self.summary
        return Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.l) {
                Grid(alignment: .leading, horizontalSpacing: Space.m, verticalSpacing: Space.l) {
                    GridRow {
                        if metric.hasGoal {
                            Metric(value: summary.recordedDays > 0 ? format(summary.total) : nil, unit: nil, label: "Total")
                        } else {
                            Metric(value: summary.lowest.map { format($0.value) }, unit: nil, label: metric == .resting ? "Best (lowest)" : "Lowest")
                        }
                        Metric(value: summary.average.map(format), unit: nil, label: "Daily average")
                    }
                    GridRow {
                        if metric == .resting {
                            Metric(value: summary.best.map { format($0.value) }, unit: nil, label: "Highest")
                        } else {
                            Metric(value: summary.best.map { format($0.value) }, unit: nil,
                                   label: summary.best.map { "Best, \($0.day.startDate(in: calendar).formatted(.dateTime.day().month(.abbreviated)))" } ?? "Best day")
                        }
                        if metric.hasGoal {
                            Metric(value: summary.recordedDays > 0 ? "\(summary.goalDays) of \(summary.recordedDays)" : nil, unit: nil, label: "Goal days")
                        } else {
                            Metric(value: summary.recordedDays > 0 ? "\(summary.recordedDays)" : nil, unit: nil, label: "Days recorded")
                        }
                    }
                }
                Divider().overlay(theme.rule)
                comparison(summary: finishedDaysSummary)
                if metric == .steps {
                    Divider().overlay(theme.rule)
                    records
                }
            }
        }
    }

    /// Compares finished days only for totals that build through the day.
    @ViewBuilder
    private func comparison(summary: PeriodSummary) -> some View {
        let previous = previousSummary
        let span = kind == .week ? "week" : kind == .month ? "month" : "year"
        if summary.hasEnoughData, previous.hasEnoughData, let mine = summary.average, let theirs = previous.average {
            let up = mine >= theirs
            let good = metric == .resting ? !up : up
            HStack(spacing: Space.xs) {
                Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(good ? theme.success : theme.warning)
                Text(changeText(mine: mine, theirs: theirs, span: span))
                    .font(Typography.label)
                    .foregroundStyle(theme.primaryText)
            }
            .accessibilityElement(children: .combine)
        } else {
            Text(summary.hasEnoughData
                 ? "Not enough data in the previous \(span) to compare."
                 : metric.buildsThroughTheDay
                 ? "Comparisons start after \(PeriodSummary.minimumDays(for: kind)) full days this \(span)."
                 : "Comparisons appear once \(PeriodSummary.minimumDays(for: kind)) days in this \(span) have data.")
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
        }
    }

    private func changeText(mine: Double, theirs: Double, span: String) -> String {
        switch metric {
        case .steps, .water:
            let change = theirs > 0 ? (mine - theirs) / theirs : 0
            return "\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(mine >= theirs ? "more" : "less") per day than the \(span) before"
        case .sleep, .recovery, .strain:
            let points = Int((mine - theirs).rounded())
            return points == 0 ? "Level with the \(span) before" : "\(abs(points)) points \(points > 0 ? "higher" : "lower") on average than the \(span) before"
        case .deep, .rem, .sleepDuration:
            let minutes = Int(((mine - theirs) * 60).rounded())
            return minutes == 0 ? "Level with the \(span) before" : "\(ScoreCopy.duration(Double(abs(minutes) * 60))) \(minutes > 0 ? "more" : "less") on average than the \(span) before"
        case .hrv, .resting:
            let delta = Int((mine - theirs).rounded())
            let unit = metric == .hrv ? "ms" : "bpm"
            return delta == 0 ? "Level with the \(span) before" : "\(abs(delta)) \(unit) \(delta > 0 ? "higher" : "lower") on average than the \(span) before"
        }
    }

    private var records: some View {
        let records = PersonalRecords(values: activity.dailySteps, calendar: calendar)
        return VStack(alignment: .leading, spacing: Space.s) {
            Text("Personal records").font(Typography.caption).foregroundStyle(theme.secondaryText)
            HStack(alignment: .top) {
                Metric(value: records.bestDay.map { format($0.value) }, unit: nil,
                       label: records.bestDay.map { "Best day, \($0.day.startDate(in: calendar).formatted(date: .abbreviated, time: .omitted))" } ?? "Best day")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Metric(value: records.bestWeekTotal.map(format), unit: nil,
                       label: records.bestWeekStart.map { "Best week, from \($0.startDate(in: calendar).formatted(.dateTime.day().month(.abbreviated)))" } ?? "Best week")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// A row of glass chips, one per measure. The tinted fill glides to the
/// chip you pick and takes on its colour on the way.
private struct MeasurePicker: View {
    @Binding var selection: InsightsView.Measure
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pill

    var body: some View {
        ScrollView(.horizontal) {
            GlassGroup(spacing: Space.xs) {
                HStack(spacing: Space.xs) {
                    ForEach(InsightsView.Measure.allCases) { measure in
                        let isSelected = measure == selection
                        Button {
                            withAnimation(Motion.resolve(Motion.glide, reduceMotion)) { selection = measure }
                        } label: {
                            Label(measure.title, systemImage: measure.symbol)
                                .font(.app(.subheadline, weight: .semibold))
                                .foregroundStyle(isSelected ? theme.primaryText : theme.secondaryText)
                                .padding(.horizontal, Space.s)
                                .frame(minHeight: 40)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(measure.tint(theme).opacity(0.32))
                                            .matchedGeometryEffect(id: "measure", in: pill)
                                    }
                                }
                                .glassSurface(in: Capsule(), interactive: true, fallback: theme.card)
                        }
                        .buttonStyle(CardButtonStyle())
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .scrollIndicators(.hidden)
        .padding(.top, Space.xs)
    }
}

/// Bars (or a line for vitals) with an optional dashed goal line. Bars that
/// met the goal use the measure's colour; the rest stay neutral, so good
/// days stand out without a legend.
struct InsightsChart: View {
    struct Bar: Identifiable, Equatable {
        var id: Date { date }
        let date: Date
        let value: Double
        let metGoal: Bool
    }

    let bars: [Bar]
    let domain: ClosedRange<Date>
    let unit: Calendar.Component
    let goal: Double?
    let tint: Color
    var drawsLine = false
    var isPercent = false
    /// Holds back "No data for this period" while the first load runs.
    var isLoading = false
    let valueLabel: (Double) -> String
    @Binding var selection: Date?

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Bars start flat and grow to their values when the chart appears.
    /// The y scale is fixed from the real values, so they grow rather than
    /// the axis shrinking.
    @State private var grown = false

    var body: some View {
        Chart {
            if drawsLine {
                ForEach(bars) { bar in
                    LineMark(x: .value("Date", bar.date, unit: unit), y: .value("Value", bar.value))
                        .foregroundStyle(tint)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Date", bar.date, unit: unit), y: .value("Value", bar.value))
                        .foregroundStyle(isSelected(bar) ? tint : theme.card)
                        .symbolSize(isSelected(bar) ? 80 : 24)
                        .accessibilityLabel(bar.date.formatted(unit == .month ? .dateTime.month(.wide) : .dateTime.weekday(.wide).day().month()))
                        .accessibilityValue(valueLabel(bar.value))
                }
            } else {
                ForEach(bars) { bar in
                    BarMark(x: .value("Date", bar.date, unit: unit), y: .value("Value", grown ? bar.value : 0), width: .ratio(0.62))
                        .foregroundStyle(barStyle(bar))
                        .cornerRadius(5)
                        .accessibilityLabel(bar.date.formatted(unit == .month ? .dateTime.month(.wide) : .dateTime.weekday(.wide).day().month()))
                        .accessibilityValue(valueLabel(bar.value))
                }
            }
            if let goal, unit == .day, !bars.isEmpty {
                RuleMark(y: .value("Goal", goal))
                    .foregroundStyle(theme.secondaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("Goal").font(Typography.micro).foregroundStyle(theme.secondaryText)
                    }
            }
        }
        .chartXSelection(value: $selection)
        .chartXScale(domain: domain)
        .chartYScale(domain: yDomain)
        .chartXAxis {
            AxisMarks(values: axisValues) { _ in
                AxisValueLabel(format: axisFormat, centered: true)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(theme.rule.opacity(0.7))
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(valueLabel(number)).foregroundStyle(theme.secondaryText)
                    }
                }
            }
        }
        .overlay {
            if bars.isEmpty && !isLoading {
                Text("No data for this period.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .modifier(LineDrawOn(enabled: drawsLine))
        .onAppear { grow() }
        // Data can land after the chart is up (Trends opened straight after
        // launch). Grow then, instead of the bars popping in at full height.
        .onChange(of: bars.isEmpty) { _, _ in grow() }
    }

    private func grow() {
        guard !grown, !bars.isEmpty else { return }
        withAnimation(Motion.resolve(Motion.rise.delay(0.12), reduceMotion)) { grown = true }
    }

    private var yDomain: ClosedRange<Double> {
        if isPercent { return 0...100 }
        let values = bars.map(\.value) + [goal].compactMap { $0 }
        guard let high = values.max() else { return 0...1 }
        if drawsLine, let low = values.min() {
            let pad = max((high - low) * 0.25, 2)
            return max(0, low - pad)...(high + pad)
        }
        return 0...(high * 1.1)
    }

    private var dayCount: Int {
        Calendar.current.dateComponents([.day], from: domain.lowerBound, to: domain.upperBound).day ?? 7
    }

    private var axisValues: AxisMarkValues {
        if unit == .month { return .stride(by: .month) }
        return dayCount <= 7 ? .stride(by: .day) : .stride(by: .day, count: 7)
    }

    private var axisFormat: Date.FormatStyle {
        if unit == .month { return .dateTime.month(.narrow) }
        return dayCount <= 7 ? .dateTime.weekday(.narrow) : .dateTime.day()
    }

    private func isSelected(_ bar: Bar) -> Bool {
        guard let selection else { return false }
        return Calendar.current.isDate(bar.date, equalTo: selection, toGranularity: unit)
    }

    private func barStyle(_ bar: Bar) -> LinearGradient {
        // Fading by opacity washes a colour out towards grey on a white
        // card, so light mode fades far less than dark.
        let strong = LinearGradient(colors: [tint, tint.opacity(theme.colorScheme == .dark ? 0.7 : 0.82)], startPoint: .top, endPoint: .bottom)
        if isSelected(bar) { return strong }
        if goal != nil, unit == .day, !bar.metGoal, Calendar.current.isDateInToday(bar.date) {
            // Today isn't over, so it hasn't missed anything yet.
            return LinearGradient(colors: [tint.opacity(0.5), tint.opacity(0.3)], startPoint: .top, endPoint: .bottom)
        }
        if goal != nil, unit == .day, !bar.metGoal {
            let neutral = theme.primaryText.opacity(theme.colorScheme == .dark ? 0.22 : 0.16)
            return LinearGradient(colors: [neutral, neutral], startPoint: .top, endPoint: .bottom)
        }
        if goal == nil || unit == .month {
            return LinearGradient(colors: [tint.opacity(0.9), tint.opacity(0.55)], startPoint: .top, endPoint: .bottom)
        }
        return strong
    }
}

/// Draws a line chart's plot across from the left when it appears. Bar
/// charts grow instead, so this does nothing for them.
private struct LineDrawOn: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.plotDrawsOn(delay: 0.1, duration: 0.8)
        } else {
            content
        }
    }
}
