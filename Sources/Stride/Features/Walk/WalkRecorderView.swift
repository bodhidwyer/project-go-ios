import MapKit
import ProjectGoKit
import SwiftUI

/// Record a walk with the iPhone: start, pause, finish, then a summary with
/// the route and splits. Free for everyone. The walk is saved to Apple
/// Health as a walking workout, so it also shows in route history (Plus),
/// the Fitness app and anything else that reads Health.
struct WalkRecorderView: View {
    @Environment(WalkRecorder.self) private var recorder
    @Environment(Preferences.self) private var preferences
    @Environment(ReviewPrompter.self) private var reviews
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var confirmingEnd = false

    var body: some View {
        @Bindable var recorder = recorder
        NavigationStack {
            Group {
                switch recorder.phase {
                case .idle: startScreen
                case .countdown(let count): countdown(count)
                case .running, .paused, .saving: liveScreen
                case .finished: summaryScreen
                }
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.hydration]) }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !recorder.isRecording && recorder.phase != .saving {
                        Button("Close") {
                            recorder.close()
                            dismiss()
                        }
                    }
                }
            }
            .animation(Motion.resolve(Motion.swap, reduceMotion), value: recorder.phase)
        }
        .interactiveDismissDisabled(recorder.isRecording || recorder.phase == .saving)
    }

    private var title: String {
        switch recorder.phase {
        case .idle, .countdown: "Record a walk"
        case .running: "Walking"
        case .paused: "Paused"
        case .saving: "Saving"
        case .finished: "Walk saved"
        }
    }

    // MARK: Start

    private var startScreen: some View {
        @Bindable var recorder = recorder
        return ScrollView {
            VStack(alignment: .leading, spacing: Space.s) {
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        CardTitle(title: "Outdoor walk", symbol: "figure.walk", tint: theme.activity)
                        Text("Stride follows your route with GPS, calls out each \(unitName) and saves the walk to Apple Health when you finish. Lock your phone and keep walking; the Lock Screen shows your time and distance.")
                            .font(Typography.body)
                            .foregroundStyle(theme.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .entrance(0)

                if let problem = recorder.locationProblem {
                    locationCard(problem).entrance(1)
                }

                Card {
                    Toggle(isOn: $recorder.speaksSplits) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Speak each \(unitName)")
                                .font(Typography.label.weight(.semibold))
                                .foregroundStyle(theme.primaryText)
                            Text("Your music dips for a moment, then comes back.")
                                .font(Typography.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                    .tint(theme.activity)
                }
                .entrance(2)

                Button {
                    recorder.begin(unit: preferences.snapshot.distanceUnit) { summary in
                        // A walk of at least half a kilometre counts as a good moment.
                        if summary.metres >= 500 { reviews.noteGoodMoment() }
                    }
                } label: {
                    Label("Start walk", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
                .disabled(recorder.locationProblem == .denied)
                .padding(.top, Space.s)
                .entrance(3)

                Text("Location is used only while a walk is recording, and stays on this iPhone and in Apple Health.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .padding(.horizontal, Space.xs)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
    }

    private func locationCard(_ problem: WalkRecorder.LocationProblem) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Space.xs) {
                Label(
                    problem == .denied ? "Location is off for Stride" : "Location is set to approximate",
                    systemImage: "location.slash"
                )
                .font(Typography.label.weight(.semibold))
                .foregroundStyle(theme.warning)
                Text(problem == .denied
                     ? "Stride needs your location while a walk records. Turn it on in Settings, under Stride, Location, While Using the App."
                     : "Approximate location is too rough for a route. Turn on Precise Location in Settings, under Stride, Location.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(ChipButtonStyle(tint: theme.activity, isSelected: false))
            }
        }
    }

    private var unitName: String {
        preferences.snapshot.distanceUnit == .miles ? "mile" : "kilometre"
    }

    // MARK: Countdown

    private func countdown(_ count: Int) -> some View {
        VStack(spacing: Space.l) {
            Spacer()
            Text("\(count)")
                .font(Typography.hero(140))
                .foregroundStyle(theme.activity)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityLabel("Starting in \(count)")
            Button("Cancel") { recorder.cancelCountdown() }
                .buttonStyle(ChipButtonStyle(tint: theme.primaryText, isSelected: false))
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Live

    private var liveScreen: some View {
        VStack(spacing: Space.m) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: Space.xs) {
                    Text(Duration.seconds(recorder.activeSeconds(at: context.date)).formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 1))))
                        .font(Font.app(scaled: 64, weight: .semibold, relativeTo: .largeTitle).monospacedDigit())
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .foregroundStyle(theme.primaryText)
                        .contentTransition(.numericText())
                        .accessibilityLabel("Time")
                        .accessibilityValue(WalkPace.spoken(recorder.activeSeconds(at: context.date)))
                    HStack(spacing: Space.l) {
                        metric("Distance", recorder.distanceText)
                        metric("Pace", recorder.paceText ?? "–")
                    }
                }
            }
            .padding(.top, Space.l)

            if let split = recorder.lastSplit {
                Text("\(unitName.capitalized) \(split.number) in \(WalkPace.clock(split.duration) ?? "–")")
                    .font(Typography.label.weight(.semibold))
                    .foregroundStyle(theme.activity)
                    .transition(.opacity)
            }

            routeMap(recorder.track.route, height: 220)
                .padding(.horizontal, Space.page)

            if recorder.healthUnavailable {
                Text("Apple Health isn't recording this walk. Stride still keeps the route and time on screen.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Space.page)
            }

            Spacer(minLength: 0)

            HStack(spacing: Space.s) {
                if recorder.phase == .paused {
                    Button {
                        recorder.resume()
                    } label: {
                        Label("Resume", systemImage: "play.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
                } else {
                    Button {
                        recorder.pause()
                    } label: {
                        Label("Pause", systemImage: "pause.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
                    .disabled(recorder.phase == .saving)
                }
                Button {
                    confirmingEnd = true
                } label: {
                    Label("End", systemImage: "stop.fill")
                }
                .buttonStyle(PrimaryButtonStyle(tint: theme.strain))
                .disabled(recorder.phase == .saving)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.l)
        }
        .confirmationDialog("End this walk?", isPresented: $confirmingEnd, titleVisibility: .visible) {
            Button("Save walk") { recorder.finish() }
            Button("Discard walk", role: .destructive) { recorder.discard() }
            Button("Keep walking", role: .cancel) {}
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(Typography.metric)
                .foregroundStyle(theme.primaryText)
                .contentTransition(.numericText())
            Text(title.uppercased())
                .font(Typography.micro)
                .tracking(1)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Summary

    @ViewBuilder
    private var summaryScreen: some View {
        if let summary = recorder.summary {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s) {
                    Card {
                        HStack {
                            summaryMetric("Distance", WalkRecorder.distance(summary.metres, unit: summary.unit))
                            Spacer()
                            summaryMetric("Time", Duration.seconds(summary.seconds).formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 1))))
                            Spacer()
                            summaryMetric("Pace", WalkPace.clock(WalkPace.secondsPerUnit(metres: summary.metres, seconds: summary.seconds, unit: summary.unit)).map { "\($0) /\(summary.unit.symbol)" } ?? "–")
                        }
                    }
                    .entrance(0)

                    routeMap(summary.route, height: 260).entrance(1)

                    if !summary.splits.isEmpty {
                        GroupLabel(title: "Splits")
                        Card {
                            VStack(spacing: Space.xs) {
                                ForEach(summary.splits) { split in
                                    HStack {
                                        Text("\(summary.unit == .miles ? "Mile" : "Km") \(split.number)")
                                            .font(Typography.label)
                                            .foregroundStyle(theme.secondaryText)
                                        Spacer()
                                        Text(WalkPace.clock(split.duration) ?? "–")
                                            .font(Typography.label.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(theme.primaryText)
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                        .entrance(2)
                    }

                    Label(
                        summary.savedToHealth
                            ? "Saved to Apple Health as a walking workout."
                            : "Not saved to Apple Health. To save walks, allow Stride to write workouts in the Health app, under Sharing, Apps, Stride.",
                        systemImage: summary.savedToHealth ? "checkmark.circle.fill" : "exclamationmark.circle"
                    )
                    .font(Typography.caption)
                    .foregroundStyle(summary.savedToHealth ? theme.success : theme.warning)
                    .padding(.horizontal, Space.xs)

                    Button("Done") {
                        recorder.close()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
                    .padding(.top, Space.s)
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, Space.xxl)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func summaryMetric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(Typography.micro)
                .tracking(1)
                .foregroundStyle(theme.secondaryText)
            Text(value)
                .font(Typography.metricSmall)
                .foregroundStyle(theme.primaryText)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Map

    @ViewBuilder
    private func routeMap(_ route: [RouteSample], height: CGFloat) -> some View {
        let coordinates = route.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        if coordinates.count > 1 {
            Map(initialPosition: .automatic, interactionModes: [.pan, .zoom]) {
                MapPolyline(coordinates: coordinates)
                    .stroke(theme.activity, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                if let last = coordinates.last {
                    Annotation("Now", coordinate: last) {
                        Circle().fill(theme.activity).frame(width: 12, height: 12).overlay(Circle().stroke(.white, lineWidth: 2))
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .accessibilityLabel("Map of the route so far")
        } else {
            Card {
                Label("Your route draws here once GPS has a good fix. Open sky helps.", systemImage: "location.magnifyingglass")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: height / 2, alignment: .leading)
            }
        }
    }
}
