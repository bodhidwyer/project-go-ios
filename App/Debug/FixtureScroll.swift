import SwiftUI

extension View {
    /// Screenshot runs pass `-PGScroll bottom` to open a long screen at its
    /// end, so the lower cards can be checked too. Only works with fixture
    /// data in a Debug build; otherwise it does nothing.
    @ViewBuilder
    func fixtureScrollAnchor() -> some View {
        #if DEBUG
        if LaunchFixtures.isActive, UserDefaults.standard.string(forKey: "PGScroll") == "bottom" {
            defaultScrollAnchor(.bottom)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
