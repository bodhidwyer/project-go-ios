import SwiftUI
import Charts
import ProjectGoKit

struct CorrelationExplorerView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @State private var measure: CorrelationMeasure = .stepsSleep

    private var isPlus: Bool { services.plus.isUnlocked }
    private var points: [CorrelationPoint] {
        let today = activity.today
        let range = today.adding(days: -89)...today.adding(days: -1)
        let xValues = measure.xValues(activity: activity, scores: scores)
        let yValues = measure.yValues(activity: activity, scores: scores)
        return range.days().compactMap { day in
            guard let x = xValues[day], let y = yValues[day] else { return nil }
            return CorrelationPoint(day: day, x: x, y: y)
        }
    }

    private var coefficient: Double? {
        guard points.count >= 8 else { return nil }
        let meanX = points.map(\.x).average
        let meanY = points.map(\.y).average
        let covariance = points.reduce(0) { $0 + ($1.x - meanX) * ($1.y - meanY) }
        let varianceX = points.reduce(0) { $0 + pow($1.x - meanX, 2) }
        let varianceY = points.reduce(0) { $0 + pow($1.y - meanY, 2) }
        let denominator = sqrt(varianceX * varianceY)
        return denominator > 0 ? covariance / denominator : nil
    }

    private var regression: [(Double, Double)]? {
        guard points.count >= 2 else { return nil }
        let meanX = points.map(\.x).average
        let meanY = points.map(\.y).average
        let variance = points.reduce(0) { $0 + pow($1.x - meanX, 2) }
        guard variance > 0, let minX = points.map(\.x).min(), let maxX = points.map(\.x).max() else { return nil }
        let slope = points.reduce(0) { $0 + ($1.x - meanX) * ($1.y - meanY) } / variance
        return [(minX, meanY + slope * (minX - meanX)), (maxX, meanY + slope * (maxX - meanX))]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.m) {
                if isPlus {
                    Card {
                        VStack(alignment: .leading, spacing: Space.m) {
                            Picker("Compare", selection: $measure) {
                                ForEach(CorrelationMeasure.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.menu)
                            if points.count >= 8 {
                                Chart {
                                    ForEach(points) { point in
                                        PointMark(x: .value(measure.xTitle, point.x), y: .value(measure.yTitle, point.y))
                                            .foregroundStyle(measure.tint(theme))
                                            .opacity(0.78)
                                    }
                                    if let regression {
                                        ForEach(Array(regression.enumerated()), id: \.offset) { _, point in
                                            LineMark(x: .value(measure.xTitle, point.0), y: .value(measure.yTitle, point.1), series: .value("Fit", "Linear trend"))
                                                .foregroundStyle(theme.secondaryText.opacity(0.7))
                                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                                        }
                                    }
                                }
                                .chartXAxisLabel(measure.xTitle)
                                .chartYAxisLabel(measure.yTitle)
                                .frame(height: 260)
                                Text(coefficient.map { "Correlation r = \($0.formatted(.number.precision(.fractionLength(2)))) · \(points.count) matched days" } ?? "Not enough variation to calculate a correlation")
                                    .font(Typography.label.weight(.semibold))
                            } else {
                                ContentUnavailableView("Not enough matched days", systemImage: "chart.xyaxis.line", description: Text("This comparison needs at least eight days with both measures available."))
                            }
                        }
                    }
                    Card {
                        Text("This shows association in your own recorded history. It cannot establish that one measure caused another, and missing Health data is left out.")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: Space.s) {
                            Label("Personal correlations · Plus", systemImage: "lock.fill").font(Typography.sectionTitle)
                            Text("Explore how your recorded sleep, steps and recovery scores move together across up to 90 days.")
                                .font(Typography.label).foregroundStyle(theme.secondaryText)
                            NavigationLink { StoreView(feature: .correlations) } label: { Label("See Stride Plus", systemImage: "sparkles") }
                        }
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m)
        }
        .background { AmbientBackdrop(tints: [theme.recovery, theme.sleep, theme.activity]) }
        .navigationTitle("Personal correlations")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
    }
}

private struct CorrelationPoint: Identifiable {
    let day: DayKey
    let x: Double
    let y: Double
    var id: DayKey { day }
}

@MainActor
private enum CorrelationMeasure: String, CaseIterable {
    case stepsSleep, stepsRecovery, sleepRecovery
    var title: String {
        switch self {
        case .stepsSleep: "Steps and sleep"
        case .stepsRecovery: "Steps and recovery"
        case .sleepRecovery: "Sleep and recovery"
        }
    }
    var xTitle: String { self == .sleepRecovery ? "Sleep score" : "Steps" }
    var yTitle: String { self == .stepsSleep ? "Sleep score" : "Recovery score" }
    func tint(_ theme: Theme) -> Color { self == .stepsSleep ? theme.sleep : theme.recovery }
    func xValues(activity: ActivityStore, scores: ScoresStore) -> [DayKey: Double] {
        switch self {
        case .stepsSleep, .stepsRecovery: activity.dailySteps
        case .sleepRecovery: scores.series(.sleep)
        }
    }
    func yValues(activity: ActivityStore, scores: ScoresStore) -> [DayKey: Double] {
        switch self {
        case .stepsSleep: scores.series(.sleep)
        case .stepsRecovery, .sleepRecovery: scores.series(.recovery)
        }
    }
}

private extension Collection where Element == Double {
    var average: Double { isEmpty ? 0 : reduce(0, +) / Double(count) }
}
