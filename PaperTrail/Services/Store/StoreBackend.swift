import Foundation
import StoreKit

struct StoreProduct: Equatable {
    let id: String
    /// Local price from the App Store, already formatted for the storefront.
    let displayPrice: String
}

/// A verified transaction. Unverified ones never become a `StoreUpdate`.
struct StoreUpdate: Sendable {
    let transactionID: UInt64
    let productID: String
    let isRevoked: Bool
    let finish: @Sendable () async -> Void
}

enum BackendPurchase {
    case success(StoreUpdate)
    case pending
    case cancelled
    /// Apple returned a transaction that failed verification: never unlock from it.
    case unverified
}

enum StoreBackendError: Error { case productUnavailable }

/// The slice of StoreKit 2 the shop needs. The real one talks to the App Store;
/// tests use a fake.
protocol StoreBackend: Sendable {
    func products(for ids: [String]) async throws -> [StoreProduct]
    func purchase(_ productID: String) async throws -> BackendPurchase
    /// Product IDs from verified, non-revoked current entitlements.
    func entitlements() async -> Set<String>
    /// Asks the App Store to re-send purchases. Only call when the person taps Restore.
    func sync() async throws
    func updates() -> AsyncStream<StoreUpdate>
}

/// StoreKit 2. StoreKit is the source of ownership: no account, no server, no purchase database.
final class StoreKitBackend: StoreBackend, @unchecked Sendable {
    private actor Cache {
        private var items: [String: Product] = [:]
        func store(_ products: [Product]) { for p in products { items[p.id] = p } }
        func product(_ id: String) -> Product? { items[id] }
    }
    private let cache = Cache()

    func products(for ids: [String]) async throws -> [StoreProduct] {
        let found = try await Product.products(for: ids)
        await cache.store(found)
        return found.map { StoreProduct(id: $0.id, displayPrice: $0.displayPrice) }
    }

    func purchase(_ productID: String) async throws -> BackendPurchase {
        guard let product = await cache.product(productID) else { throw StoreBackendError.productUnavailable }
        switch try await product.purchase() {
        case .success(let verification):
            switch verification {
            case .verified(let transaction): return .success(Self.update(transaction))
            case .unverified: return .unverified
            }
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .cancelled
        }
    }

    func entitlements() async -> Set<String> {
        var ids: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.revocationDate == nil { ids.insert(t.productID) }
        }
        return ids
    }

    func sync() async throws { try await AppStore.sync() }

    func updates() -> AsyncStream<StoreUpdate> {
        AsyncStream { continuation in
            let task = Task {
                for await result in Transaction.updates {
                    if case .verified(let t) = result { continuation.yield(Self.update(t)) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func update(_ t: Transaction) -> StoreUpdate {
        StoreUpdate(transactionID: t.id, productID: t.productID,
                    isRevoked: t.revocationDate != nil, finish: { await t.finish() })
    }
}
