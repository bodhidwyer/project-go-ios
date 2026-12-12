import Foundation
import Observation

/// Whether Stride Plus is unlocked, and the one paywall sheet. Every locked
/// screen asks `isUnlocked` here rather than looking at purchases itself.
///
/// Plus comes from StoreKit (`PurchaseServicing.isPlus`). Debug builds can
/// also switch it on from Settings, because a phone build signed by xtool
/// can't buy anything without App Store Connect products. Release builds
/// never read that switch.
@MainActor
@Observable
final class PlusAccess {
    /// Set to show the paywall. The feature, when there is one, is the
    /// thing the person tapped, and the paywall leads with it.
    var paywall: PaywallRequest?

    struct PaywallRequest: Identifiable, Equatable {
        let id = UUID()
        let feature: PlusFeature?
    }

    private let purchases: any PurchaseServicing

    #if DEBUG
    private static let debugKey = "plus.debugUnlocked"
    var debugUnlocked: Bool = UserDefaults.standard.bool(forKey: PlusAccess.debugKey) {
        didSet { UserDefaults.standard.set(debugUnlocked, forKey: Self.debugKey) }
    }
    #endif

    init(purchases: any PurchaseServicing) {
        self.purchases = purchases
    }

    var isUnlocked: Bool {
        #if DEBUG
        if debugUnlocked { return true }
        #endif
        return purchases.isPlus
    }

    /// True for the lifetime unlock or the old one-time purchase. The
    /// paywall then has nothing left to sell.
    var ownsLifetime: Bool {
        !purchases.ownedProductIDs.isDisjoint(with: [StrideProducts.plusLifetime, StrideProducts.supporter])
    }

    /// True while a monthly or yearly plan is active, so the paywall can
    /// offer to manage it.
    var hasSubscription: Bool {
        !purchases.ownedProductIDs.isDisjoint(with: [StrideProducts.plusMonthly, StrideProducts.plusYearly])
    }

    func present(_ feature: PlusFeature? = nil) {
        Haptics.tick()
        paywall = PaywallRequest(feature: feature)
    }
}
