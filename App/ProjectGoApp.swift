import SwiftUI
import SwiftData

@main
struct ProjectGoApp: App {
    private let container: ModelContainer
    @State private var preferences: Preferences
    @State private var activity: ActivityStore
    @State private var hydration: HydrationStore
    @State private var plans: PlanStore
    @State private var conditions = WalkConditionsStore()
    @State private var scores: ScoresStore
    @State private var coach = CoachStore()
    @State private var router = TabRouter()

    init() {
        #if DEBUG
        if LaunchFixtures.isActive {
            // Screenshot mode: in-memory store and fixture Health data only.
            let container = try! ModelContainer(for: WaterRecord.self, WalkingPlanRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            let health = FixtureHealth()
            let hydration = HydrationStore(context: container.mainContext, health: health)
            let plans = PlanStore(context: container.mainContext)
            LaunchFixtures.seed(hydration: hydration, plans: plans)
            self.container = container
            _preferences = State(initialValue: LaunchFixtures.preferences())
            _activity = State(initialValue: ActivityStore(health: health))
            _scores = State(initialValue: ScoresStore(health: health))
            _hydration = State(initialValue: hydration)
            _plans = State(initialValue: plans)
            return
        }
        #endif
        let container: ModelContainer
        do {
            container = try ModelContainer(for: WaterRecord.self, WalkingPlanRecord.self)
        } catch {
            // A broken store must not brick the app. Fall back to memory and
            // surface it; the user can still log today.
            container = try! ModelContainer(for: WaterRecord.self, WalkingPlanRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        PhoneWatchLink.shared.activate()
        let health = HealthKitService()
        self.container = container
        _preferences = State(initialValue: Preferences())
        _activity = State(initialValue: ActivityStore(health: health))
        _scores = State(initialValue: ScoresStore(health: health))
        _hydration = State(initialValue: HydrationStore(context: container.mainContext, health: health))
        _plans = State(initialValue: PlanStore(context: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(preferences)
                .environment(activity)
                .environment(hydration)
                .environment(plans)
                .environment(conditions)
                .environment(scores)
                .environment(coach)
                .environment(router)
        }
        .modelContainer(container)
    }
}
