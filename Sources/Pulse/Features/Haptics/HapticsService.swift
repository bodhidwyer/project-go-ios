import UIKit

enum HapticImpact: Sendable { case light, medium, heavy, soft, rigid }
enum HapticNotice: Sendable { case success, warning, error }

/// Haptic feedback on key interactions. Respects the user's Haptics
/// setting through `Haptics.isEnabled` (Settings > Haptic feedback).
@MainActor
protocol HapticsServicing: AnyObject {
    func impact(_ style: HapticImpact)
    func notify(_ notice: HapticNotice)
    func selection()
}

@MainActor
final class LiveHaptics: HapticsServicing {
    private let notification = UINotificationFeedbackGenerator()
    private let selectionGenerator = UISelectionFeedbackGenerator()

    func impact(_ style: HapticImpact) {
        guard Haptics.isEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: Self.uiStyle(style))
        generator.prepare()
        generator.impactOccurred()
    }

    func notify(_ notice: HapticNotice) {
        guard Haptics.isEnabled else { return }
        notification.prepare()
        switch notice {
        case .success: notification.notificationOccurred(.success)
        case .warning: notification.notificationOccurred(.warning)
        case .error: notification.notificationOccurred(.error)
        }
    }

    func selection() {
        guard Haptics.isEnabled else { return }
        selectionGenerator.selectionChanged()
    }

    private static func uiStyle(_ style: HapticImpact) -> UIImpactFeedbackGenerator.FeedbackStyle {
        switch style {
        case .light: .light
        case .medium: .medium
        case .heavy: .heavy
        case .soft: .soft
        case .rigid: .rigid
        }
    }
}
