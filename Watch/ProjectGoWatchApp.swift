import SwiftUI

@main
struct ProjectGoWatchApp: App {
    @State private var model = WatchModel()

    init() {
        // Geist ships inside the Watch app; register it before the first frame.
        StrideFonts.register()
    }

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(model)
                .environment(\.theme, model.theme)
        }
    }
}
