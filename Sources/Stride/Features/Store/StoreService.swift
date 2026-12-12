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
    /// Reads what the person owns from StoreKit again. A background
    /// refresh calls it so widgets never lose Plus before StoreKit answers.
    func refreshEntitlements() async
}

extension PurchaseServicing {
    /// Any plan, or the old one-time supporter purchase, unlocks Plus.
    var isPlus: Bool { !ownedProductIDs.isDisjoint(with: StrideProducts.unlocksPlus) }

    func product(_ id: String) -> Product? {
        products.first { $0.id == id }
    }
}

enum StrideProducts {
    /// Non-consumable from before subscriptions existed (sold as the
    /// one-time Stride Plus purchase). Keep the ID so it still restores.
    static let supporter = "dev.projectgo.stride.supporter"
    /// Auto-renewable subscriptions in one group ("Stride Plus"), monthly
    /// and yearly, plus a non-consumable lifetime unlock. Create all three
    /// in App Store Connect with these IDs.
    static let plusMonthly = "dev.projectgo.stride.plus.monthly"
    static let plusYearly = "dev.projectgo.stride.plus.yearly"
    static let plusLifetime = "dev.projectgo.stride.plus.lifetime"

    static let unlocksPlus: Set<String> = [plusMonthly, plusYearly, plusLifetime, supporter]
    /// The plans the paywall sells. The old supporter product isn't sold
    /// any more, but it is still restored and still unlocks Plus.
    static let forSale: Set<String> = [plusMonthly, plusYearly, plusLifetime]
    static let all: Set<String> = unlocksPlus
    /// Keep the in-app purchase path live. StoreKit only returns products
    /// after they have been configured in App Store Connect.
    static let plusPurchasesAvailable = true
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
                .filter { StrideProducts.forSale.contains($0.id) }
                .sorted { $0.price < $1.price }
            lastError = products.isEmpty ? "Stride Plus prices aren't available right now. Please try again later." : nil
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
    func refreshEntitlements() async {
        var owned: Set<String> = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            if let expiry = transaction.expirationDate, expiry < .now { continue }
            owned.insert(transaction.productID)
        }
        ownedProductIDs = owned
    }
}
