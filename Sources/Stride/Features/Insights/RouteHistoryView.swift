import Charts
import MapKit
import ProjectGoKit
import SwiftUI

/// Stride Plus: walks and hikes recorded with Apple Watch or the Fitness
/// app, with their routes on a map and pace over time. Everything is read
/// from Apple Health on this iPhone; Stride doesn't track location itself.
struct RouteHistoryView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(\.theme) private var theme

    @State private var walks: [WalkRecord] = []
    @State private var phase: Phase = .loading

    private enum Phase: Equatable { case loading, loaded, failed(String) }

    private var unit: DistanceUnit { preferences.snapshot.distanceUnit }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s) {
                if !services.plus.isUnlocked {
                    PlusLockedCard(feature: .routeHistory)
                } else {
                    switch phase {
                    case .loading:
                        Card { WritingShimmer() }
                    case .failed(let message):
                        Card {
                            VStack(alignment: .leading, spacing: Space.s) {
                                Label(message, systemImage: "exclamationmark.triangle.fill")
                                    .font(Typography.label)
                                    .foregroundStyle(theme.warning)
                                Button("Try again") { Task { await load() } }
                                    .buttonStyle(ChipButtonStyle(tint: theme.activity, isSelected: false))
                            }
                        }
                    case .loaded where walks.isEmpty:
                        emptyState
                    case .loaded:
                        if paced.count >= 2 { paceTrend.entrance(0) }
                        GroupLabel(title: "Recent walks")
                        ForEach(Array(walks.enumerated()), id: \.element.id) { index, walk in
                            NavigationLink {
                                WalkRouteDetailView(walk: walk)
                            } label: {
                                WalkRow(walk: walk, unit: unit)
                            }
                            .buttonStyle(CardButtonStyle())
                            .entrance(min(index + 1, 8))
                        }
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.hydration, theme.recovery]) }
        .navigationTitle("Routes and pace")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: services.plus.isUnlocked) { await load() }
    }

    private var paced: [WalkRecord] { walks.filter { $0.paceSecondsPerKilometre != nil }.reversed() }

    private var paceTrend: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Pace over time", symbol: "speedometer", tint: theme.activity)
                Chart(paced) { walk in
                    LineMark(x: .value("Date", walk.start), y: .value("Pace", RouteFormat.pace(walk.paceSecondsPerKilometre ?? 0, unit) / 60))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(theme.activity)
                    PointMark(x: .value("Date", walk.start), y: .value("Pace", RouteFormat.pace(walk.paceSecondsPerKilometre ?? 0, unit) / 60))
                        .foregroundStyle(theme.activity)
                }
                .chartYScale(domain: .automatic(includesZero: false, reversed: true))
                .chartYAxisLabel("min per \(unit.symbol)")
                .frame(height: 150)
                .plotDrawsOn()
                Text("Lower is faster. Each point is one walk.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private var emptyState: some View {
        Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                FeatureGlyph(symbol: "map", tint: theme.activity, size: 48)
                Text("No walks with routes yet")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Text("Start an Outdoor Walk or a Hike on Apple Watch, or in the Fitness app on iPhone. When it's saved to Apple Health, its route and pace show up here.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Check again") { Task { await load() } }
                    .buttonStyle(ChipButtonStyle(tint: theme.activity, isSelected: false))
            }
        }
    }

    private func load() async {
        guard services.plus.isUnlocked else { return }
        phase = .loading
        do {
            try await services.routes.requestRouteAccess()
            walks = try await services.routes.recentWalks(limit: 60)
            phase = .loaded
        } catch {
            phase = .failed("Couldn't read walks from Apple Health. Check Stride's access in the Health app under Sharing.")
        }
    }
}

private struct WalkRow: View {
    let walk: WalkRecord
    let unit: DistanceUnit
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            HStack(spacing: Space.s) {
                FeatureGlyph(symbol: walk.kind == .hike ? "figure.hiking" : "figure.walk", tint: theme.activity, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(walk.start, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    Text(RouteFormat.summary(walk, unit))
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer()
                DisclosureMark()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One walk: its route on a map, the numbers and pace along the way.
struct WalkRouteDetailView: View {
    let walk: WalkRecord
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(\.theme) private var theme
    @State private var points: [RoutePoint] = []
    @State private var loaded = false

    private var unit: DistanceUnit { preferences.snapshot.distanceUnit }
    private var coordinates: [CLLocationCoordinate2D] {
        RouteFormat.thinned(points).map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s) {
                mapCard.entrance(0)
                statsGrid.entrance(1)
                if pacePoints.count > 4 { paceCard.entrance(2) }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.hydration, theme.sleep]) }
        .navigationTitle(walk.kind == .hike ? "Hike" : "Walk")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            points = (try? await services.routes.route(for: walk.id)) ?? []
            loaded = true
        }
    }

    @ViewBuilder
    private var mapCard: some View {
        if !loaded {
            Card { WritingShimmer().frame(height: 220) }
        } else if coordinates.count > 1 {
            Map(initialPosition: .automatic, interactionModes: [.pan, .zoom]) {
                MapPolyline(coordinates: coordinates)
                    .stroke(theme.activity, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                if let first = coordinates.first {
                    Annotation("Start", coordinate: first) {
                        Circle().fill(theme.success).frame(width: 12, height: 12).overlay(Circle().stroke(.white, lineWidth: 2))
                    }
                }
                if let last = coordinates.last {
                    Annotation("Finish", coordinate: last) {
                        Circle().fill(theme.activity).frame(width: 12, height: 12).overlay(Circle().stroke(.white, lineWidth: 2))
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .accessibilityLabel("Map of the route")
        } else {
            Card {
                Label("This walk was saved without a route. Outdoor walks recorded with location on keep one.", systemImage: "location.slash")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private var statsGrid: some View {
        Grid(horizontalSpacing: Space.s, verticalSpacing: Space.s) {
            GridRow {
                stat("Distance", walk.distanceMetres.map { "\(unit.fromMetres($0).formatted(.number.precision(.fractionLength(2)))) \(unit.symbol)" })
                stat("Time", RouteFormat.duration(walk.duration))
            }
            GridRow {
                stat("Pace", walk.paceSecondsPerKilometre.map { RouteFormat.paceText($0, unit) })
                stat("Active energy", walk.energyKilocalories.map { "\(Int($0.rounded())) kcal" })
            }
        }
    }

    private func stat(_ title: String, _ value: String?) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(Typography.micro)
                    .tracking(0.8)
                    .foregroundStyle(theme.secondaryText)
                Text(value ?? "—")
                    .font(Typography.metric)
                    .foregroundStyle(theme.primaryText)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private struct PacePoint: Identifiable {
        let minute: Double
        let pace: Double
        var id: Double { minute }
    }

    /// Pace per minute of the walk, from the GPS speed.
    private var pacePoints: [PacePoint] {
        guard let start = points.first?.timestamp else { return [] }
        var buckets: [Int: [Double]] = [:]
        for point in points {
            guard let speed = point.speed, speed > 0.4 else { continue }
            buckets[Int(point.timestamp.timeIntervalSince(start) / 60), default: []].append(speed)
        }
        return buckets.keys.sorted().compactMap { minute in
            guard let speeds = buckets[minute], !speeds.isEmpty else { return nil }
            let metresPerSecond = speeds.reduce(0, +) / Double(speeds.count)
            return PacePoint(minute: Double(minute), pace: RouteFormat.pace(1_000 / metresPerSecond, unit) / 60)
        }
    }

    private var paceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Pace along the way", symbol: "chart.xyaxis.line", tint: theme.activity)
                Chart(pacePoints) { point in
                    AreaMark(x: .value("Minute", point.minute), y: .value("Pace", point.pace))
                        .foregroundStyle(theme.activity.opacity(0.18))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Minute", point.minute), y: .value("Pace", point.pace))
                        .foregroundStyle(theme.activity)
                        .interpolationMethod(.monotone)
                }
                .chartYScale(domain: .automatic(includesZero: false, reversed: true))
                .chartXAxisLabel("minutes")
                .chartYAxisLabel("min per \(unit.symbol)")
                .frame(height: 140)
                .plotDrawsOn()
            }
        }
    }
}

/// Formatting for distances, pace and time on the route screens.
enum RouteFormat {
    /// Seconds per kilometre to seconds per the person's unit.
    static func pace(_ secondsPerKilometre: Double, _ unit: DistanceUnit) -> Double {
        unit == .miles ? secondsPerKilometre * DistanceUnit.metresPerMile / 1_000 : secondsPerKilometre
    }

    static func paceText(_ secondsPerKilometre: Double, _ unit: DistanceUnit) -> String {
        let seconds = Int(pace(secondsPerKilometre, unit).rounded())
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60)) /\(unit.symbol)"
    }

    static func duration(_ interval: TimeInterval) -> String {
        Duration.seconds(interval).formatted(.time(pattern: interval >= 3_600 ? .hourMinuteSecond : .minuteSecond))
    }

    static func summary(_ walk: WalkRecord, _ unit: DistanceUnit) -> String {
        var parts = [duration(walk.duration)]
        if let metres = walk.distanceMetres {
            parts.insert("\(unit.fromMetres(metres).formatted(.number.precision(.fractionLength(2)))) \(unit.symbol)", at: 0)
        }
        if let pace = walk.paceSecondsPerKilometre { parts.append(paceText(pace, unit)) }
        return parts.joined(separator: " · ")
    }

    /// At most about 800 points, so long hikes draw quickly.
    static func thinned(_ points: [RoutePoint]) -> [RoutePoint] {
        guard points.count > 800 else { return points }
        let step = Int((Double(points.count) / 800).rounded(.up))
        var kept = stride(from: 0, to: points.count, by: step).map { points[$0] }
        if let last = points.last, kept.last != last { kept.append(last) }
        return kept
    }
}
