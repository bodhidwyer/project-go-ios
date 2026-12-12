import SwiftUI
import ProjectGoKit

/// Four short pages: what the app does, your goals, Apple Health, and
/// notifications and location.
/// Permissions are asked for on the page that explains them, and every
/// page can be skipped.
struct OnboardingView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(AppModel.self) private var model
    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page = OnboardingView.initialPage
    @State private var steps = GoalLimits.defaultSteps
    @State private var water = GoalLimits.defaultWaterMillilitres
    @State private var sleepNeed = 8.0

    private let pageCount = 4

    /// Screenshot runs open a later page with -PGPage.
    private static var initialPage: Int {
        #if DEBUG
        return min(max(UserDefaults.standard.integer(forKey: "PGPage"), 0), 3)
        #else
        return 0
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                PageDots(count: pageCount, current: page)
                Spacer()
                if page < pageCount - 1 {
                    Button("Skip") { finish() }
                        .font(.app(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, Space.page)
            .frame(height: 52)

            TabView(selection: $page) {
                WelcomePage().tag(0)
                goalsPage.tag(1)
                healthPage.tag(2)
                permissionsPage.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(Motion.resolve(Motion.swap, reduceMotion), value: page)

            VStack(spacing: Space.s) {
                Button(page == pageCount - 1 ? "Start" : "Continue") {
                    Haptics.tick()
                    if page == pageCount - 1 {
                        finish()
                    } else {
                        withAnimation(Motion.resolve(Motion.swap, reduceMotion)) { page += 1 }
                    }
                }
                .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
                #if DEBUG
                Button("Try with sample data") {
                    Haptics.commit()
                    model.setSampleData(true)
                }
                .font(.app(.subheadline, weight: .semibold))
                .foregroundStyle(theme.secondaryText)
                .frame(minHeight: 44)
                .accessibilityHint("Test builds only. Fills the app with made-up data.")
                #endif
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.s)
        }
        .background { AmbientBackdrop(tints: [theme.sleep, theme.recovery, theme.strain]) }
    }

    // MARK: Goals

    private var goalsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                PageHeading(
                    title: "Set your goals",
                    message: "Start with these and change them any time under You. Past days keep the goal they had."
                )
                .entrance(0)
                GoalCard(symbol: "figure.walk", tint: theme.activity, title: "Steps a day", value: steps.formatted()) {
                    Stepper("Steps a day", value: $steps, in: GoalLimits.steps, step: GoalLimits.stepIncrement)
                        .labelsHidden()
                }
                .entrance(2)
                GoalCard(symbol: "drop.fill", tint: theme.hydration, title: "Water a day", value: VolumeFormat.short(water, preferences.snapshot.volumeUnit)) {
                    Stepper("Water a day", value: $water, in: GoalLimits.waterMillilitres, step: GoalLimits.waterIncrementMillilitres)
                        .labelsHidden()
                }
                .entrance(3)
                GoalCard(symbol: "moon.fill", tint: theme.sleep, title: "Sleep need", value: ScoreCopy.duration(sleepNeed * 3_600)) {
                    Stepper("Sleep need", value: $sleepNeed, in: 6...10, step: 0.25)
                        .labelsHidden()
                }
                .entrance(4)
                Picker("Water units", selection: Binding(
                    get: { preferences.snapshot.volumeUnit },
                    set: { unit in preferences.update { $0.volumeUnit = unit } }
                )) {
                    Text("Millilitres").tag(VolumeUnit.millilitres)
                    Text("Fluid ounces").tag(VolumeUnit.fluidOunces)
                }
                .pickerStyle(.segmented)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.l)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Health

    private var healthPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                PageHeading(
                    title: "Connect Apple Health",
                    message: "Your scores are worked out on this iPhone from what Health already knows. Nothing is uploaded, and there's no account."
                )
                .entrance(0)
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        HealthRow(symbol: "figure.walk", tint: theme.activity, title: "Steps, distance, energy and floors", detail: "For activity and your walking plan.")
                            .entrance(3)
                        HealthRow(symbol: "moon.fill", tint: theme.sleep, title: "Sleep and its stages", detail: "For the sleep score and bedtime chart.")
                            .entrance(4)
                        HealthRow(symbol: "waveform.path.ecg", tint: theme.recovery, title: "Heart rate, resting rate and HRV", detail: "For recovery, strain and detected workouts.")
                            .entrance(5)
                        HealthRow(symbol: "drop.fill", tint: theme.hydration, title: "Water", detail: "Read from other apps, and the water you log is saved back.")
                            .entrance(6)
                    }
                }
                .entrance(2)
                if activity.access == .requested {
                    Label("Connected. You can change this in the Health app.", systemImage: "checkmark.circle.fill")
                        .font(Typography.label)
                        .foregroundStyle(theme.recovery)
                        .transition(.rise)
                } else if activity.access == .unavailable {
                    Text("Apple Health isn't available on this device. Water logging still works.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Button {
                        Task { await activity.requestAccess() }
                    } label: {
                        Label("Connect Apple Health", systemImage: "heart.fill")
                    }
                    .buttonStyle(ChipButtonStyle(tint: theme.strain, label: theme.onButton))
                }
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.l)
            .animation(Motion.resolve(Motion.rise, reduceMotion), value: activity.access)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Notifications and location

    private var permissionsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                PageHeading(
                    title: "Stay on track",
                    message: "A nudge when your streak is at risk, and your location for walk suggestions and the map. Both are optional."
                )
                .entrance(0)
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        HealthRow(symbol: "bell.badge.fill", tint: theme.strain, title: "Notifications", detail: "Streak reminders and walk nudges. Never ads.")
                            .entrance(2)
                        permissionButton(
                            done: services.notifications.status == .authorized,
                            title: "Allow notifications"
                        ) {
                            Task {
                                let granted = await services.notifications.requestAuthorization()
                                services.haptics.notify(granted ? .success : .warning)
                            }
                        }
                        HealthRow(symbol: "location.fill", tint: theme.hydration, title: "Location while using Stride", detail: "Sunset times, the forecast and the map. Never stored or shared.")
                            .entrance(3)
                        permissionButton(
                            done: [.authorizedWhenInUse, .authorizedAlways].contains(services.location.authorization),
                            title: "Allow location"
                        ) {
                            services.haptics.impact(.light)
                            services.location.requestWhenInUse()
                        }
                    }
                }
                .entrance(2)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.l)
        }
        .scrollIndicators(.hidden)
        .task { await services.notifications.refreshStatus() }
    }

    @ViewBuilder
    private func permissionButton(done: Bool, title: String, action: @escaping () -> Void) -> some View {
        if done {
            Label("Allowed", systemImage: "checkmark.circle.fill")
                .font(Typography.label)
                .foregroundStyle(theme.recovery)
        } else {
            Button(title, action: action)
                .buttonStyle(ChipButtonStyle(tint: theme.strain, label: theme.onButton))
        }
    }

    private func finish() {
        Haptics.commit()
        preferences.setStepGoal(steps)
        preferences.setWaterGoal(water)
        preferences.update {
            $0.sleepNeedHours = sleepNeed
            $0.hasCompletedOnboarding = true
        }
    }
}

/// The first page: three rings filling in, and what they mean.
private struct WelcomePage: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filled = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                StrideWordmark(size: 44)
                    .foregroundStyle(theme.primaryText)
                    .padding(.top, Space.m)
                    .entrance(0)
                HStack(spacing: Space.s) {
                    ForEach(Array(ScoreKind.allCases.enumerated()), id: \.element) { index, kind in
                        VStack(spacing: Space.xs) {
                            ZStack {
                                Circle().stroke(kind.tint(theme).opacity(0.16), lineWidth: 10)
                                RingArc(progress: filled ? demoFill(kind) : 0, tint: kind.tint(theme), lineWidth: 10)
                                    .animation(reduceMotion ? nil : Motion.fill.delay(0.25 + Double(index) * 0.15), value: filled)
                                Image(systemName: kind.symbol)
                                    .font(.system(.title3, weight: .bold))
                                    .foregroundStyle(kind.tint(theme))
                            }
                            .padding(5)
                            .aspectRatio(1, contentMode: .fit)
                            Text(kind.title)
                                .font(Typography.cardTitle)
                                .foregroundStyle(theme.primaryText)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, Space.xl)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Know how ready you are")
                        .font(Typography.hero(40))
                        .foregroundStyle(theme.primaryText)
                        .minimumScaleFactor(0.6)
                        .fixedSize(horizontal: false, vertical: true)
                        .entrance(4)
                    Text("Sleep, recovery and strain from your Apple Watch, with steps and water alongside. Every morning you get a plain read of the day and how hard to push.")
                        .font(.app(.title3))
                        .foregroundStyle(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .entrance(6)
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    Label("Worked out on your iPhone", systemImage: "iphone")
                        .entrance(8)
                    Label("Every feature free, no account", systemImage: "gift")
                        .entrance(9)
                    Label("Works with just an iPhone too", systemImage: "figure.walk")
                        .entrance(10)
                }
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.l)
        }
        .scrollIndicators(.hidden)
        // Each ring carries its own delayed spring, so this just flips it.
        .onAppear { filled = true }
    }

    /// Fixed fills for the illustration. Not data.
    private func demoFill(_ kind: ScoreKind) -> Double {
        switch kind {
        case .sleep: 0.84
        case .recovery: 0.68
        case .strain: 0.42
        }
    }
}

private struct PageHeading: View {
    let title: String
    let message: String
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title)
                .font(Typography.hero(36))
                .foregroundStyle(theme.primaryText)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, Space.l)
    }
}

private struct GoalCard<Control: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    let value: String
    @ViewBuilder var control: Control
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Card {
            HStack(spacing: Space.s) {
                Image(systemName: symbol)
                    .font(.system(.body, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 40, height: 40)
                    .background(tint.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                    Text(value)
                        .font(Typography.metric)
                        .foregroundStyle(theme.primaryText)
                        .contentTransition(.numericText())
                        .animation(Motion.resolve(Motion.press, reduceMotion), value: value)
                }
                Spacer()
                control
            }
        }
    }
}

private struct HealthRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: symbol)
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Typography.cardTitle)
                    .foregroundStyle(theme.primaryText)
                Text(detail)
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? theme.primaryText : theme.tertiaryText.opacity(0.5))
                    .frame(width: index == current ? 22 : 7, height: 7)
            }
        }
        .animation(Motion.swap, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current + 1) of \(count)")
    }
}
