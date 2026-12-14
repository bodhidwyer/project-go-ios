import ProjectGoKit
import StoreKit
import SwiftUI

struct RootView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(PlanStore.self) private var plans
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(ScoresStore.self) private var scores
    @Environment(TabRouter.self) private var router
    @Environment(FeatureServices.self) private var services
    @Environment(WalkRecorder.self) private var walks
    @Environment(ReviewPrompter.self) private var reviews
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        @Bindable var router = router
        @Bindable var plus = services.plus
        let theme = Theme.resolve(preferences.snapshot.themeID, systemScheme: systemScheme)
        Group {
            if let screen = fixtureScreen {
                NavigationStack { screen }
            } else if preferences.snapshot.hasCompletedOnboarding {
                TabView(selection: $router.tab) {
                    Tab("Today", systemImage: "circle.circle", value: AppTab.today) { TodayView() }
                    Tab("Trends", systemImage: "chart.bar.xaxis", value: AppTab.trends) { InsightsView() }
                    Tab("Tools", systemImage: "square.grid.2x2", value: AppTab.tools) { ToolsView() }
                    Tab("You", systemImage: "person.crop.circle", value: AppTab.you) { SettingsView() }
                    // The coach sits apart from the other tabs as its own
                    // glass button on iOS 27.
                    Tab("Coach", systemImage: "sparkles", value: AppTab.coach, role: Self.coachRole) { CoachView() }
                }
                .tint(theme.primaryText)
                // A sidebar on wide screens (the iPhone Duo's inner display,
                // iPad); the usual tab bar everywhere else.
                .tabViewStyle(.sidebarAdaptable)
                .tabBarMinimizeBehavior(.onScrollDown)
            } else {
                OnboardingView()
            }
        }
        // One paywall for the whole app. Any locked feature opens it
        // through `services.plus.present(_:)`.
        .sheet(item: $plus.paywall) { request in
            PaywallView(feature: request.feature)
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $router.showWalkRecorder) {
            WalkRecorderView()
        }
        .environment(\.theme, theme)
        .preferredColorScheme(preferences.snapshot.themeID.preferredScheme)
        .onAppear {
            #if DEBUG
            DemoScript.markFirstFrame()
            // Screenshot runs pick the screen with -PGTab, which avoids the
            // system "Open in app?" prompt that a URL launch shows.
            if LaunchFixtures.isActive, let name = UserDefaults.standard.string(forKey: "PGTab") {
                if name == "trends" {
                    router.tab = .trends
                } else if let link = AppConfiguration.DeepLink(rawValue: name) {
                    router.open(link)
                }
            }
            #endif
        }
        .onOpenURL { url in
            // Challenge invites and progress links from friends.
            if let challengeLink = ChallengeLink.parse(url) {
                services.challenges.open(challengeLink)
                router.tab = .trends
                router.showChallenges = true
                return
            }
            guard let link = url.host().flatMap(AppConfiguration.DeepLink.init(rawValue:)) else { return }
            if link == .plus {
                services.plus.present()
            } else {
                router.open(link)
            }
        }
        .onChange(of: goalMetToday) { _, met in
            if met { reviews.noteGoalMet(on: DayKey(.now)) }
            Task { await ReminderScheduler().updateStreak(preferences.snapshot.reminders, goalMetToday: met) }
        }
        .onChange(of: scenePhase) { _, phase in
            // Book the next background refresh as the app goes away, so
            // widgets and the Watch keep up until it's opened again.
            if phase == .background { BackgroundRefresh.schedule() }
        }
        .onChange(of: reviews.readyToAsk) { _, ready in
            guard ready else { return }
            Task {
                // Let the goal animation or the walk summary land first.
                try? await Task.sleep(for: .seconds(2))
                guard reviews.readyToAsk, !walks.isRecording else { return }
                requestReview()
                reviews.didAsk()
            }
        }
        .task {
            // A walk that was running when Stride was closed comes back.
            await walks.recoverIfNeeded(unit: preferences.snapshot.distanceUnit)
            if walks.isRecording { router.showWalkRecorder = true }
        }
        .onChange(of: widgetSnapshot) { _, snapshot in
            guard preferences.snapshot.hasCompletedOnboarding else { return }
            WidgetBridge.publish(snapshot)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active, preferences.snapshot.hasCompletedOnboarding else { return }
            WidgetBridge.ingestPendingWater(into: hydration)
            await activity.refresh()
            await scores.refresh(sleepNeed: preferences.snapshot.sleepNeedHours * 3_600, birthYear: preferences.snapshot.birthYear)
            plans.closeFinishedPlans()
            WidgetBridge.publish(widgetSnapshot)
            // Rebuild the full schedule on foreground so day-only pauses expire
            // naturally and snoozes/quiet hours stay aligned after time changes.
            await ReminderScheduler().apply(preferences.snapshot.reminders, goalMetToday: goalMetToday)
            await conditions.refresh(enabled: preferences.snapshot.walkSuggestionsUseLocation)
            await hydration.importFromHealth()
            await hydration.syncPendingToHealth()
        }
    }

    /// Screenshot runs can open a pushed screen directly with -PGScreen.
    private var fixtureScreen: AnyView? {
        #if DEBUG
        guard LaunchFixtures.isActive else { return nil }
        switch UserDefaults.standard.string(forKey: "PGScreen") {
        case "streak": return AnyView(StreaksView())
        case "achievements": return AnyView(AchievementsView())
        case "recap": return AnyView(RecapView())
        case "onboarding": return AnyView(OnboardingView().toolbar(.hidden, for: .navigationBar))
        // Plus screens. Add -plus.debugUnlocked YES to see them unlocked.
        case "paywall": return AnyView(StoreView())
        case "zones": return AnyView(ZoneWalksView())
        case "challenges": return AnyView(ChallengesView())
        case "routes": return AnyView(RouteHistoryView())
        default: return nil
        }
        #else
        return nil
        #endif
    }

    private var goalMetToday: Bool {
        GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal())).isComplete
    }

    private var widgetSnapshot: WidgetSnapshot {
        WidgetBridge.snapshot(preferences: preferences, activity: activity, hydration: hydration, plans: plans, scores: scores, isPlus: services.plus.isUnlocked)
    }
}

extension RootView {
    static var coachRole: TabRole? {
        if #available(iOS 27, *) { .prominent } else { nil }
    }
}
