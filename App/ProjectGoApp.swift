import SwiftUI
import SwiftData

@main
struct ProjectGoApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            let stores = model.stores
            RootView()
                .id(model.generation)
                .environment(model)
                .environment(stores.preferences)
                .environment(stores.activity)
                .environment(stores.hydration)
                .environment(stores.plans)
                .environment(stores.scores)
                .environment(model.conditions)
                .environment(model.coach)
                .environment(model.router)
                .modelContainer(stores.container)
        }
    }
}
