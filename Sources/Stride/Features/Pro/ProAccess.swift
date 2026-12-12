import Foundation
import Observation

/// Whether Stride Pro is unlocked, and the one paywall sheet.
///
/// Pro comes from StoreKit (`PurchaseServicing.isPro`). Debug builds can
/// also unlock it from Settings, because a phone build signed by xtool with
/// a personal team can't make purchases at all. Release builds never read
/// that switch.
@MainActor
@Observable
final class ProAccess {
    /// Set to show the paywall. The feature, when there is one, is the
    /// thing the person tapped, and the paywall leads with it.
    var paywall: PaywallRequest?

    struct PaywallRequest: Identifiable, Equatable {
        let id = UUID()
        let feature: ProFeature?
    }

    private let purchases: any PurchaseServicing

    #if DEBUG
    private static let debugKey = "pro.debugUnlocked"
    var debugUnlocked: Bool = UserDefaults.standard.bool(forKey: ProAccess.debugKey) {
        didSet { UserDefaults.standard.set(debugUnlocked, forKey: Self.debugKey) }
    }
    #endif

    init(purchases: any PurchaseServicing) {
        self.purchases = purchases
    }

    var isPro: Bool {
        #if DEBUG
        if debugUnlocked { return true }
        #endif
        return purchases.isPro
    }

    /// True for a lifetime unlock or the old supporter purchase, so the
    /// paywall doesn't offer a subscription to someone who owns Pro.
    var ownsLifetime: Bool {
        !purchases.ownedProductIDs.isDisjoint(with: [StrideProducts.proLifetime, StrideProducts.supporter])
    }

    func allows(_ feature: ProFeature) -> Bool { isPro }

    func present(_ feature: ProFeature? = nil) {
        Haptics.tick()
        paywall = PaywallRequest(feature: feature)
    }
}
