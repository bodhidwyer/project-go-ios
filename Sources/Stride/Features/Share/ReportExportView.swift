import SwiftUI
import UIKit
import ProjectGoKit

struct ReportExportView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @State private var csvURL: URL?
    @State private var pdfURL: URL?
    @State private var errorMessage: String?

    private var isPlus: Bool { services.plus.isUnlocked }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Label("Advanced reports · Plus", systemImage: "sparkles")
                            .font(Typography.sectionTitle)
                        Text("Export your own activity history as CSV or create a shareable PDF summary. Files are generated on this iPhone.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                        if isPlus {
                            Button("Create CSV data export", systemImage: "tablecells") { createCSV() }
                                .buttonStyle(.borderedProminent)
                            if let csvURL {
                                ShareLink(item: csvURL) { Label("Share CSV file…", systemImage: "square.and.arrow.up") }
                            }
                            Button("Create PDF report", systemImage: "doc.richtext") { createPDF() }
                                .buttonStyle(.bordered)
                            if let pdfURL {
                                ShareLink(item: pdfURL) { Label("Share PDF report…", systemImage: "square.and.arrow.up") }
                            }
                        } else {
                            NavigationLink {
                                StoreView(feature: .pdfReports)
                            } label: {
                                Label("See Stride Plus", systemImage: "lock.fill")
                            }
                        }
                    }
                }
                if isPlus { baselineCard }
                if let errorMessage {
                    Text(errorMessage)
                        .font(Typography.caption)
                        .foregroundStyle(theme.warning)
                }
                Text("Reports may include step counts, water logs, and sleep and recovery scores. Review a file before sharing it.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.tertiaryText)
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
        .navigationTitle("Reports and exports")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
    }

    private func rows() -> [(DayKey, Double?, Double, Int?, Int?, Int?)] {
        let today = activity.today
        let start = today.adding(days: -89)
        let water = hydration.dailyTotals(in: start...today)
        let sleep = scores.series(.sleep)
        let recovery = scores.series(.recovery)
        let strain = scores.series(.strain)
        return (start...today).days().map { day -> (DayKey, Double?, Double, Int?, Int?, Int?) in
            return (day, activity.dailySteps[day], water[day] ?? 0, sleep[day].map { Int($0.rounded()) }, recovery[day].map { Int($0.rounded()) }, strain[day].map { Int($0.rounded()) })
        }
    }

    private var baselineCard: some View {
        let recent = rows()
        let steps = recent.compactMap { $0.1 }
        let water = recent.map { $0.2 }.filter { $0 > 0 }
        let sleep = recent.compactMap { $0.3 }
        let recovery = recent.compactMap { $0.4 }
        return Card {
            VStack(alignment: .leading, spacing: Space.s) {
                Label("Your 90-day baseline", systemImage: "chart.xyaxis.line")
                    .font(Typography.sectionTitle)
                Text("Personal averages from the recorded days in your own history.")
                    .font(Typography.caption).foregroundStyle(theme.secondaryText)
                Grid(alignment: .leading, horizontalSpacing: Space.m, verticalSpacing: Space.s) {
                    GridRow {
                        Metric(value: steps.isEmpty ? nil : Int(steps.average).formatted(), unit: nil, label: "Steps per day")
                        Metric(value: water.isEmpty ? nil : VolumeFormat.short(water.average, preferences.snapshot.volumeUnit), unit: nil, label: "Water per logged day")
                    }
                    GridRow {
                        Metric(value: sleep.isEmpty ? nil : "\(Int(sleep.average.rounded()))%", unit: nil, label: "Sleep score")
                        Metric(value: recovery.isEmpty ? nil : "\(Int(recovery.average.rounded()))%", unit: nil, label: "Recovery score")
                    }
                }
            }
        }
    }

    private func createCSV() {
        let header = "date,steps,step_goal,water_ml,water_goal_ml,sleep_score,recovery_score,strain_score"
        let body = rows().map { day, steps, water, sleep, recovery, strain in
            [day.description, steps.map { String(Int($0)) } ?? "", String(preferences.stepGoal(on: day)), String(Int(water)), String(Int(preferences.waterGoal(on: day))), sleep.map(String.init) ?? "", recovery.map(String.init) ?? "", strain.map(String.init) ?? ""].joined(separator: ",")
        }
        do {
            csvURL = try writeFile("Stride-90-day-report.csv", data: Data(([header] + body).joined(separator: "\n").utf8))
            errorMessage = nil
        } catch { errorMessage = "Couldn't create the CSV: \(error.localizedDescription)" }
    }

    private func createPDF() {
        do {
            let dataRows = rows().suffix(31)
            let title = "Stride · 31-day health and activity summary"
            let averageSteps = dataRows.compactMap { $0.1 }.average
            let averageWater = dataRows.map(\.2).average
            var lines = [
                title,
                "Generated on \(Date.now.formatted(date: .long, time: .omitted))",
                "",
                "Average recorded steps: \(Int(averageSteps).formatted())",
                "Average logged water: \(VolumeFormat.short(averageWater, preferences.snapshot.volumeUnit))",
                "",
                "Date                 Steps       Water       Sleep   Recovery   Strain"
            ]
            lines += dataRows.reversed().map { day, steps, water, sleep, recovery, strain in
                "\(day.description)       \(steps.map { String(Int($0)) } ?? "—")       \(Int(water)) ml       \(sleep.map(String.init) ?? "—")       \(recovery.map(String.init) ?? "—")       \(strain.map(String.init) ?? "—")"
            }
            let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
            let data = renderer.pdfData { context in
                for batch in stride(from: 0, to: lines.count, by: 34) {
                    context.beginPage()
                    let page = lines[batch..<min(batch + 34, lines.count)].joined(separator: "\n") as NSString
                    let font = UIFont.monospacedSystemFont(ofSize: 11, weight: .regular)
                    page.draw(in: CGRect(x: 42, y: 42, width: 528, height: 700), withAttributes: [.font: font, .foregroundColor: UIColor.darkGray])
                }
            }
            pdfURL = try writeFile("Stride-31-day-report.pdf", data: data)
            errorMessage = nil
        } catch { errorMessage = "Couldn't create the PDF: \(error.localizedDescription)" }
    }

    private func writeFile(_ name: String, data: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: name)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return url
    }
}

private extension Collection where Element == Double {
    var average: Double { isEmpty ? 0 : reduce(0, +) / Double(count) }
}

private extension Collection where Element == Int {
    var average: Double { isEmpty ? 0 : Double(reduce(0, +)) / Double(count) }
}
