import UIKit

/// One place for haptic vocabulary, gated by the user's preference.
@MainActor
enum Haptics {
    static var isEnabled = true

    /// A drink was logged or a value committed.
    static func commit() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// Selection changed (range picker, stepper tick).
    static func tick() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// A goal was reached or an achievement unlocked.
    static func celebrate() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
