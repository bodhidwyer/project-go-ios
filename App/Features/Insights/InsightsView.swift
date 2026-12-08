import SwiftUI
import Charts
import ProjectGoKit

/// History for steps and water by week, month or year. Every figure on this
/// screen comes from recorded days only; when a period is too thin to say
/// anything useful, the screen says that instead of guessing.
struct InsightsView: View {
    enum Measure: String, CaseIterable, Identifiable {
        case steps, water
        var id: Self { self }
        var title: String { self == .steps ? "Steps" : "Water" }
    }

    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var metric: Measure = .steps
    @State private var kind: PeriodKind = .week
    @State private var period: Period = .containing(DayKey(.now), kind: .week)
    @State private var selection: Date?

    private let calendar = Calendar.current
    private var today: DayKey { DayKey(.now, calendar: calendar) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    controls
                    periodHeader
                    InsightsChart(
                        bars: bars,
                        domain: chartDomain,
                        unit: kind == .year ? .month : .day,
                        goal: goalLine,
                        tint: metric == .steps ? theme.activity : theme.hydration,
                        valueLabel: format,
                        selection: $selection
                    )
                    .frame(height: 220)
                    .id(period)
                    .transition(.opacity)
                    selectionDetail
                    statsSheet
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, Space.xxl)
            }
            .scrollIndicators(.hidden)
            .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
            .navigationTitle("Trends")
            .toolbarBackground(theme.canvas, for: .navigationBar)
            .toolbar {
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
                withAnimation(Motion.resolve(Motion.swap, reduceMotion)) {
                    period = .containing(today, kind: newKind, calendar: calendar)
                    selection = nil
                }
            }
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
        }
    }

    private var goals: GoalHistory {
        metric == .steps ? preferences.snapshot.stepGoals : preferences.snapshot.waterGoals
    }

    private var summary: PeriodSummary {
        PeriodSummary(period: period, values: values, goals: goals, today: today, calendar: calendar)
    }

    private var previousSummary: PeriodSummary {
        PeriodSummary(period: period.previous(calendar: calendar), values: values, goals: goals, today: today, calendar: calendar)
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
            let met = GoalProgress(value: value, goal: goals.goal(on: day)).isComplete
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
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: Space.s) {
            Picker("Metric", selection: $metric) {
                ForEach(Measure.allCases) { Text($0.title).tag($0) }
            }
            Picker("Range", selection: $kind) {
                Text("Week").tag(PeriodKind.week)
                Text("Month").tag(PeriodKind.month)
                Text("Year").tag(PeriodKind.year)
            }
        }
        .pickerStyle(.segmented)
        .padding(.top, Space.xs)
    }

    private var periodHeader: some View {
        let canGoForward = period.days.upperBound < today
        return HStack {
            Button {
                move(to: period.previous(calendar: calendar))
            } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Previous \(kind.rawValue)")
            Spacer()
            VStack(spacing: 2) {
                Text(periodTitle)
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.canvasText)
                Text(periodRange)
                    .font(Typography.caption)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button {
                move(to: period.next(calendar: calendar))
            } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .disabled(!canGoForward)
            .accessibilityLabel("Next \(kind.rawValue)")
        }
        .foregroundStyle(theme.canvasText)
    }

    private func move(to newPeriod: Period) {
        Haptics.tick()
        withAnimation(Motion.resolve(Motion.swap, reduceMotion)) {
            period = newPeriod
            selection = nil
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
                    .foregroundStyle(theme.canvasSecondaryText)
                Spacer()
                Text(kind == .year ? "\(format(bar.value)) a day" : format(bar.value))
                    .font(Typography.metric)
                    .foregroundStyle(theme.canvasText)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var statsSheet: some View {
        let summary = self.summary
        let change = summary.change(comparedTo: previousSummary)
        return VStack(alignment: .leading, spacing: Space.l) {
            Grid(alignment: .leading, horizontalSpacing: Space.m, verticalSpacing: Space.l) {
                GridRow {
                    Metric(value: summary.recordedDays > 0 ? format(summary.total) : nil, unit: nil, label: "Total")
                    Metric(value: summary.average.map(format), unit: nil, label: "Daily average")
                }
                GridRow {
                    Metric(value: summary.best.map { format($0.value) }, unit: nil,
                           label: summary.best.map { "Best, \($0.day.startDate(in: calendar).formatted(.dateTime.day().month(.abbreviated)))" } ?? "Best day")
                    Metric(value: summary.recordedDays > 0 ? "\(summary.goalDays) of \(summary.recordedDays)" : nil, unit: nil, label: "Goal days")
                }
            }
            Divider().overlay(theme.sheetRule)
            comparison(change: change, summary: summary)
            if metric == .steps {
                Divider().overlay(theme.sheetRule)
                records
            }
        }
        .padding(Space.page)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.sheet, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
    }

    @ViewBuilder
    private func comparison(change: Double?, summary: PeriodSummary) -> some View {
        if let change {
            let up = change >= 0
            HStack(spacing: Space.xs) {
                Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
                    .foregroundStyle(up ? theme.success : theme.warning)
                Text("\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(up ? "more" : "less") per day than the \(kind == .week ? "week" : kind == .month ? "month" : "year") before")
                    .font(Typography.label)
                    .foregroundStyle(theme.primaryText)
            }
            .accessibilityElement(children: .combine)
        } else {
            Text(summary.hasEnoughData
                 ? "Not enough data in the \(kind == .week ? "previous week" : kind == .month ? "previous month" : "previous year") to compare."
                 : "Comparisons appear once \(PeriodSummary.minimumDays(for: kind)) days in this \(kind.rawValue) have data.")
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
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

/// Bars with a dashed goal line. Bars that met the goal use the full accent;
/// the rest are dimmed, so good days stand out without a legend.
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
    let goal: Double
    let tint: Color
    let valueLabel: (Double) -> String
    @Binding var selection: Date?

    @Environment(\.theme) private var theme

    var body: some View {
        Chart {
            ForEach(bars) { bar in
                BarMark(x: .value("Date", bar.date, unit: unit), y: .value("Value", bar.value))
                    .foregroundStyle(barColor(bar))
                    .cornerRadius(4)
                    .accessibilityLabel(bar.date.formatted(unit == .month ? .dateTime.month(.wide) : .dateTime.weekday(.wide).day().month()))
                    .accessibilityValue(valueLabel(bar.value))
            }
            if unit == .day, !bars.isEmpty {
                RuleMark(y: .value("Goal", goal))
                    .foregroundStyle(theme.canvasSecondaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("Goal").font(Typography.micro).foregroundStyle(theme.canvasSecondaryText)
                    }
            }
        }
        .chartXSelection(value: $selection)
        .chartXScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: axisValues) { _ in
                AxisValueLabel(format: axisFormat, centered: true)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(theme.rule)
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(valueLabel(number)).foregroundStyle(theme.canvasSecondaryText)
                    }
                }
            }
        }
        .overlay {
            if bars.isEmpty {
                Text("No data for this period.")
                    .font(Typography.label)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
        }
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

    private func barColor(_ bar: Bar) -> Color {
        if let selection, Calendar.current.isDate(bar.date, equalTo: selection, toGranularity: unit) {
            return tint
        }
        if unit == .month { return tint.opacity(0.8) }
        return bar.metGoal ? tint : tint.opacity(0.4)
    }
}
