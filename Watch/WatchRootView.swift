import SwiftUI
import ProjectGoKit
import WatchKit

enum WatchPage: Hashable {
    case scores, steps, water, walk
}

struct WatchRootView: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var page = WatchRootView.initialPage

    private static var initialPage: WatchPage {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "PGPage") {
        case "steps": return .steps
        case "water": return .water
        default: return .scores
        }
        #else
        return .scores
        #endif
    }

    var body: some View {
        TabView(selection: $page) {
            ScoresPage().tag(WatchPage.scores)
            StepsPage().tag(WatchPage.steps)
            WaterPage().tag(WatchPage.water)
            WalkPage().tag(WatchPage.walk)
        }
        .tabViewStyle(.verticalPage)
        .task { await model.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
    }
}

private struct WalkPage: View {
    @Environment(\.theme) private var theme
    @State private var startedAt: Date?
    @State private var previousSplit = 0
    @State private var intervalsEnabled = false
    @State private var walkMinutes = 10
    @State private var easyMinutes = 2
    @State private var paceTarget = 100

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let elapsed = startedAt.map { max(0, Int(timeline.date.timeIntervalSince($0))) } ?? 0
            let cycleSeconds = max(1, walkMinutes + easyMinutes) * 60
            let inWalkInterval = !intervalsEnabled || elapsed % cycleSeconds < walkMinutes * 60
            VStack(spacing: 8) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(theme.activity)
                Text(elapsed.formatted(.time(pattern: .hourMinuteSecond)))
                    .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                Text(startedAt == nil ? "Ready when you are" : intervalsEnabled ? (inWalkInterval ? "Walk · \(paceTarget) steps/min" : "Easy interval") : "5-minute haptic splits")
                    .font(.system(.caption2))
                    .foregroundStyle(theme.secondaryText)
                if startedAt == nil {
                    Toggle("Walk / easy intervals", isOn: $intervalsEnabled)
                        .font(.system(.caption2))
                    if intervalsEnabled {
                        Stepper("Walk \(walkMinutes)m", value: $walkMinutes, in: 1...30)
                            .font(.system(.caption2))
                        Stepper("Easy \(easyMinutes)m", value: $easyMinutes, in: 1...15)
                            .font(.system(.caption2))
                        Stepper("Pace \(paceTarget) steps/min", value: $paceTarget, in: 50...150, step: 5)
                            .font(.system(.caption2))
                    }
                }
                Button(startedAt == nil ? "Start walk" : "End walk", systemImage: startedAt == nil ? "play.fill" : "stop.fill") {
                    if startedAt == nil {
                        startedAt = .now
                        previousSplit = 0
                        WKInterfaceDevice.current().play(.start)
                    } else {
                        startedAt = nil
                        previousSplit = 0
                        WKInterfaceDevice.current().play(.stop)
                    }
                }
                .tint(startedAt == nil ? theme.activity : theme.secondaryText)
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: elapsed / 300) { _, split in
                guard startedAt != nil, !intervalsEnabled, split > previousSplit else { return }
                previousSplit = split
                WKInterfaceDevice.current().play(.click)
            }
            .onChange(of: inWalkInterval) { oldValue, newValue in
                guard startedAt != nil, intervalsEnabled, oldValue != newValue else { return }
                WKInterfaceDevice.current().play(newValue ? .directionUp : .directionDown)
            }
        }
        .pageBackground(theme.activity)
    }
}

/// The three scores the iPhone worked out this morning: recovery in the
/// middle, sleep and strain either side.
private struct ScoresPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let hasAny = model.sleepScore != nil || model.recoveryScore != nil || model.strainScore != nil
        VStack(alignment: .leading, spacing: 6) {
            Text(model.brief ?? "Today")
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            GeometryReader { proxy in
                let big = min(proxy.size.width * 0.35, proxy.size.height * 0.74)
                let small = big * 0.7
                HStack(alignment: .center, spacing: 0) {
                    WatchScore(kind: .sleep, value: model.sleepScore, size: small)
                        .frame(maxWidth: .infinity)
                    WatchScore(kind: .recovery, value: model.recoveryScore, size: big)
                        .frame(maxWidth: .infinity)
                    WatchScore(kind: .strain, value: model.strainScore, size: small)
                        .frame(maxWidth: .infinity)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            if !hasAny {
                Text(model.hasScoresToday
                     ? "Wear your Watch to bed for sleep and recovery."
                     : "Open the app on your iPhone to bring today's scores across.")
                    .font(.system(.caption2))
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 6)
        .pageBackground(theme.recovery)
    }
}

/// One score: a ring with the number inside and its name underneath.
private struct WatchScore: View {
    let kind: ScoreKind
    let value: Int?
    let size: CGFloat
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 3) {
            ScoreRing(value: value, tint: kind.tint(theme), lineWidth: max(4, size * 0.1), valueSize: size * 0.3, unit: nil)
                .frame(width: size, height: size)
            HStack(spacing: 2) {
                Image(systemName: kind.symbol)
                    .foregroundStyle(kind.tint(theme))
                Text(kind.title)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .font(.system(size: 10, weight: .semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue(value.map { "\($0) percent" } ?? "No score yet")
    }
}

private struct StepsPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let progress = model.stepProgress
        VStack(spacing: 4) {
            GoalRing(fraction: progress.fraction, tint: theme.activity, lineWidth: 11) {
                VStack(spacing: 0) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.activity)
                    Text(model.steps.map { Int($0).formatted() } ?? "–")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryText)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .contentTransition(.numericText(value: model.steps ?? 0))
                    Text("of \(model.settings.stepGoal.formatted())")
                        .font(.system(.caption2, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(progress.isComplete
                 ? "Goal reached"
                 : "\(Int(progress.remaining).formatted()) to go")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(progress.isComplete ? theme.success : theme.secondaryText)
        }
        .pageBackground(theme.activity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Steps")
        .accessibilityValue("\(model.steps.map { Int($0).formatted() } ?? "none yet") of \(model.settings.stepGoal.formatted())")
    }
}

private struct WaterPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let unit = model.settings.volumeUnit
        let servings: [Double] = unit == .fluidOunces ? [237, 473] : [250, 500]
        VStack(spacing: 6) {
            GoalRing(fraction: model.waterProgress.fraction, tint: theme.hydration, lineWidth: 10) {
                VStack(spacing: 0) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.hydration)
                    Text(model.waterMillilitres.map { VolumeFormat.short($0, unit) } ?? "–")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryText)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text("of \(VolumeFormat.short(model.settings.waterGoal, unit))")
                        .font(.system(.caption2, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Water")
            .accessibilityValue(model.waterMillilitres.map { "\(VolumeFormat.spoken($0, unit)) of \(VolumeFormat.spoken(model.settings.waterGoal, unit))" } ?? "No data")
            HStack(spacing: 6) {
                ForEach(servings, id: \.self) { amount in
                    Button {
                        Task { await model.logWater(amount) }
                    } label: {
                        Text("+\(VolumeFormat.short(amount, unit))")
                            .font(.system(.footnote, design: .rounded, weight: .bold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                    }
                    .tint(theme.hydration)
                    .accessibilityLabel("Log \(VolumeFormat.spoken(amount, unit))")
                }
            }
            if let message = model.message {
                Text(message)
                    .font(.system(.caption2))
                    .foregroundStyle(theme.warning)
            }
        }
        .pageBackground(theme.hydration)
    }
}

/// A ring that fills towards a goal, with anything in the middle. Past the
/// goal it stays full.
private struct GoalRing<Center: View>: View {
    let fraction: Double
    let tint: Color
    var lineWidth: CGFloat = 10
    @ViewBuilder var center: Center

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.2), lineWidth: lineWidth)
            RingArc(progress: shown, tint: tint, lineWidth: lineWidth)
            center
                .padding(lineWidth * 1.3)
        }
        .padding(lineWidth / 2)
        .onAppear { update() }
        .onChange(of: fraction) { _, _ in update() }
    }

    private func update() {
        let target = min(max(fraction, 0), 1)
        if reduceMotion {
            shown = target
        } else {
            withAnimation(.spring(response: 1.0, dampingFraction: 0.9)) { shown = target }
        }
    }
}

private extension View {
    /// The page's colour as a glow from the top, the way watchOS tints
    /// full-screen pages.
    func pageBackground(_ tint: Color) -> some View {
        containerBackground(
            LinearGradient(colors: [tint.opacity(0.42), tint.opacity(0.08), .black], startPoint: .top, endPoint: .bottom),
            for: .tabView
        )
    }
}
