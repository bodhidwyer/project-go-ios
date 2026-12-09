import Foundation
import Observation
import StoreKit

/// In-App Purchases with StoreKit 2.
///
/// REQUIRES A PAID TEAM AND APP STORE CONNECT: products only load once the
/// app is signed with your team, the App ID has In-App Purchase enabled,
/// and the product below exists in App Store Connect (or a sandbox tester
/// is signed in). Until then `products` stays empty and the screen says so.
@MainActor
protocol PurchaseServicing: AnyObject {
    var products: [Product] { get }
    var isSupporter: Bool { get }
    var isLoading: Bool { get }
    var lastError: String? { get }
    func load() async
    func purchase(_ product: Product) async -> Bool
    func restore() async
}

enum StrideProducts {
    /// Non-consumable placeholder. Create it in App Store Connect with this ID.
    static let supporter = "dev.projectgo.stride.supporter"
    static let all: Set<String> = [supporter]
}

@MainActor
@Observable
final class StoreService: PurchaseServicing {
    private(set) var products: [Product] = []
    private(set) var isSupporter = false
    private(set) var isLoading = false
    private(set) var lastError: String?

    private var updates: Task<Void, Never>?

    init() {
        // Purchases made elsewhere (another device, Ask to Buy, refunds)
        // arrive here.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: StrideProducts.all)
            lastError = products.isEmpty ? "No products yet. Create \(StrideProducts.supporter) in App Store Connect." : nil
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

    private func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == StrideProducts.supporter,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        isSupporter = owned
    }
}
