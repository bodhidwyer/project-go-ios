import Foundation
import Observation
import SwiftData

/// Owns every store the screens read. Test builds can swap the whole set
/// between real Apple Health and sample data while the app is running, so
/// trying the app in a browser simulator never needs a relaunch.
@MainActor
@Observable
final class AppModel {
    /// One coherent set of stores. They're swapped together so a screen
    /// never mixes sample steps with real water.
    struct Stores {
        let container: ModelContainer
        let preferences: Preferences
        let activity: ActivityStore
        let hydration: HydrationStore
        let plans: PlanStore
        let scores: ScoresStore
    }

    private(set) var stores: Stores
    private(set) var isSampleData: Bool
    /// Changes whenever the stores are swapped. The root view uses it as its
    /// identity so every screen starts fresh on the new data.
    private(set) var generation = 0

    let conditions = WalkConditionsStore()
    let coach = CoachStore()
    let router = TabRouter()

    /// Real stores are built once and kept, so switching sample data off
    /// returns to the same database instead of opening it twice.
    private var liveStores: Stores?

    init() {
        #if DEBUG
        if LaunchFixtures.isActive {
            stores = Self.makeSampleStores()
            isSampleData = true
            return
        }
        #endif
        let live = Self.makeLiveStores()
        liveStores = live
        stores = live
        isSampleData = false
        PhoneWatchLink.shared.activate()
    }

    #if DEBUG
    /// Swaps between sample data and real Apple Health on the spot.
    func setSampleData(_ on: Bool) {
        guard on != isSampleData else { return }
        UserDefaults.standard.set(on, forKey: LaunchFixtures.toggleKey)
        if on {
            stores = Self.makeSampleStores(theme: stores.preferences.snapshot.themeID)
        } else {
            let live = liveStores ?? Self.makeLiveStores()
            liveStores = live
            stores = live
            PhoneWatchLink.shared.activate()
        }
        isSampleData = on
        generation += 1
    }

    private static func makeSampleStores(theme: Theme.ID? = nil) -> Stores {
        // In memory only: sample numbers never touch the real database or Health.
        let container = try! ModelContainer(
            for: WaterRecord.self, WalkingPlanRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let health = FixtureHealth()
        let hydration = HydrationStore(context: container.mainContext, health: health)
        let plans = PlanStore(context: container.mainContext)
        LaunchFixtures.seed(hydration: hydration, plans: plans)
        return Stores(
            container: container,
            preferences: LaunchFixtures.preferences(theme: theme),
            activity: ActivityStore(health: health, access: .requested),
            hydration: hydration,
            plans: plans,
            scores: ScoresStore(health: health)
        )
    }
    #endif

    private static func makeLiveStores() -> Stores {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: WaterRecord.self, WalkingPlanRecord.self)
        } catch {
            // A broken store must not brick the app. Fall back to memory; the
            // person can still log today.
            container = try! ModelContainer(
                for: WaterRecord.self, WalkingPlanRecord.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        }
        let health = HealthKitService()
        return Stores(
            container: container,
            preferences: Preferences(),
            activity: ActivityStore(health: health, access: HealthKitService.lastKnownAccess),
            hydration: HydrationStore(context: container.mainContext, health: health),
            plans: PlanStore(context: container.mainContext),
            scores: ScoresStore(health: health)
        )
    }
}
