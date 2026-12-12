import SwiftUI
import Charts
import ProjectGoKit

struct YearOverYearView: View {
    private enum Metric: String, CaseIterable, Identifiable {
        case steps, water
        var id: Self { self }
        var title: String { self == .steps ? "Steps" : "Water" }
        var symbol: String { self == .steps ? "figure.walk" : "drop.fill" }
    }

    @Environment(FeatureServices.self) private var services
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(Preferences.self) private var preferences
    @Environment(\.theme) private var theme
    @State private var metric: Metric = .steps
    @State private var seasonal = false

    private let calendar = Calendar.current
    private var today: DayKey { activity.today }
    private var currentStart: DayKey {
        if seasonal {
            let month = ((today.month - 1) / 3) * 3 + 1
            return DayKey(year: today.year, month: month, day: 1)
        }
        return DayKey(year: today.year, month: 1, day: 1)
    }
    private var previousStart: DayKey {
        DayKey(year: currentStart.year - 1, month: currentStart.month, day: 1)
    }
    private var currentRange: ClosedRange<DayKey> { currentStart...today }
    private var previousRange: ClosedRange<DayKey> {
        previousStart...previousStart.adding(days: currentStart.days(until: today, calendar: calendar), calendar: calendar)
    }
    private var values: [DayKey: Double] {
        switch metric {
        case .steps: activity.dailySteps
        case .water: hydration.dailyTotals(in: previousRange.lowerBound...currentRange.upperBound)
        }
    }
    private var currentValues: [Double] { currentRange.days(calendar: calendar).compactMap { values[$0] } }
    private var previousValues: [Double] { previousRange.days(calendar: calendar).compactMap { values[$0] } }
    private var currentTotal: Double { currentValues.reduce(0, +) }
    private var previousTotal: Double { previousValues.reduce(0, +) }
    private var change: Double? {
        guard previousTotal > 0 else { return nil }
        return currentTotal / previousTotal - 1
    }
    private var ready: Bool { services.plus.isUnlocked }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Label("Your history, compared with you", systemImage: "calendar.badge.clock")
                            .font(Typography.sectionTitle)
                        Text("Compare the same dates this year with last year, or compare this season with its match last year. Only your own Health and water-log records are used.")
                            .font(Typography.label).foregroundStyle(theme.secondaryText)
                        if !ready {
                            NavigationLink { StoreView(feature: .yearOverYear) } label: {
                                Label("Unlock long-range comparisons · Plus", systemImage: "lock.fill")
                            }
                        }
                    }
                }
                if ready {
                    Picker("Metric", selection: $metric) {
                        ForEach(Metric.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Compare this season", isOn: $seasonal)
                    comparisonCard
                    Text("Only dates with recorded data contribute to the totals. A missing prior-year baseline is shown as unavailable, not as zero.")
                        .font(Typography.caption).foregroundStyle(theme.tertiaryText)
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.hydration, theme.sleep]) }
        .navigationTitle("Personal comparisons")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await services.purchases.load()
            await activity.refresh()
        }
    }

    private var comparisonCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack {
                    Label(metric.title, systemImage: metric.symbol).font(Typography.sectionTitle)
                    Spacer()
                    if let change {
                        Text(change.formatted(.percent.precision(.fractionLength(0))))
                            .font(Typography.label.weight(.bold))
                            .foregroundStyle(change >= 0 ? theme.success : theme.warning)
                    }
                }
                Text("\(currentStart.startDate(in: calendar).formatted(date: .abbreviated, time: .omitted)) – \(today.startDate(in: calendar).formatted(date: .abbreviated, time: .omitted))")
                    .font(Typography.caption).foregroundStyle(theme.secondaryText)
                Chart {
                    BarMark(x: .value("Period", "This year"), y: .value(metric.title, currentTotal))
                        .foregroundStyle(theme.activity.gradient)
                        .cornerRadius(6)
                    BarMark(x: .value("Period", "Last year"), y: .value(metric.title, previousTotal))
                        .foregroundStyle(theme.hydration.gradient)
                        .cornerRadius(6)
                }
                .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) }
                .frame(height: 170)
                HStack {
                    comparisonValue("This year", currentTotal, days: currentValues.count)
                    Spacer()
                    comparisonValue("Last year", previousTotal, days: previousValues.count)
                }
            }
        }
    }

    @ViewBuilder
    private func comparisonValue(_ title: String, _ value: Double, days: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(Typography.caption).foregroundStyle(theme.secondaryText)
            Text(format(value)).font(Typography.metric).monospacedDigit().foregroundStyle(theme.primaryText)
            Text("\(days) recorded days").font(Typography.caption).foregroundStyle(theme.tertiaryText)
        }
    }

    private func format(_ value: Double) -> String {
        switch metric {
        case .steps: Int(value).formatted()
        case .water: VolumeFormat.short(value, preferences.snapshot.volumeUnit)
        }
    }
}
