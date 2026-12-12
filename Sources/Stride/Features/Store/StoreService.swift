import Foundation
import Observation
import StoreKit

/// In-App Purchases with StoreKit 2.
///
/// REQUIRES A PAID TEAM AND APP STORE CONNECT: products only load once the
/// app is signed with your team, the App ID has In-App Purchase enabled,
/// and the products below exist in App Store Connect (or a sandbox tester
/// is signed in). Until then `products` stays empty and the paywall says so.
@MainActor
protocol PurchaseServicing: AnyObject {
    var products: [Product] { get }
    /// Product IDs the person owns right now: active subscriptions, the
    /// lifetime unlock and the old supporter purchase.
    var ownedProductIDs: Set<String> { get }
    var isLoading: Bool { get }
    var lastError: String? { get }
    func load() async
    func purchase(_ product: Product) async -> Bool
    func restore() async
}

extension PurchaseServicing {
    var isSupporter: Bool { ownedProductIDs.contains(StrideProducts.supporter) }
    /// The old supporter purchase counts as Pro: those people paid first.
    var isPro: Bool { !ownedProductIDs.isDisjoint(with: StrideProducts.unlocksPro) }

    func product(_ id: String) -> Product? {
        products.first { $0.id == id }
    }
}

enum StrideProducts {
    /// Non-consumable from before Pro existed.
    static let supporter = "dev.projectgo.stride.supporter"
    /// Auto-renewable subscriptions in one group ("Stride Pro"), monthly
    /// and yearly, plus a non-consumable lifetime unlock. Create all three
    /// in App Store Connect with these IDs.
    static let proMonthly = "dev.projectgo.stride.pro.monthly"
    static let proYearly = "dev.projectgo.stride.pro.yearly"
    static let proLifetime = "dev.projectgo.stride.pro.lifetime"

    static let unlocksPro: Set<String> = [proMonthly, proYearly, proLifetime, supporter]
    static let all: Set<String> = unlocksPro
}

@MainActor
@Observable
final class StoreService: PurchaseServicing {
    private(set) var products: [Product] = []
    private(set) var ownedProductIDs: Set<String> = []
    private(set) var isLoading = false
    private(set) var lastError: String?

    private var updates: Task<Void, Never>?

    init() {
        // Purchases made elsewhere (another device, Ask to Buy, refunds,
        // renewals and expiries) arrive here.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task { [weak self] in await self?.refreshEntitlements() }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: StrideProducts.all)
                .sorted { $0.price < $1.price }
            lastError = products.isEmpty ? "Prices load from the App Store once the Pro products exist in App Store Connect." : nil
        } catch {
            lastError = error.localizedDescription
        }
        await refreshEntitlements()
    }

    func purchase(_ product: Product) async -> Bool {
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    lastError = "Apple couldn't verify the purchase."
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
        } catch {
            lastError = error.localizedDescription
        }
        await refreshEntitlements()
    }

    /// Only verified, unrevoked and unexpired transactions count.
    private func refreshEntitlements() async {
        var owned: Set<String> = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            if let expiry = transaction.expirationDate, expiry < .now { continue }
            owned.insert(transaction.productID)
        }
        ownedProductIDs = owned
    }
}
