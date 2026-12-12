import SwiftUI
import WidgetKit

@main
struct ProjectGoWidgets: WidgetBundle {
    init() {
        // The widget process only sees fonts it registers itself.
        StrideFonts.register()
    }

    var body: some Widget {
        ScoresWidget()
        StepsWidget()
        WaterWidget()
    }
}
