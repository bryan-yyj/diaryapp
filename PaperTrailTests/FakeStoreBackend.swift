import Foundation
@testable import PaperTrail

/// A scriptable stand-in for StoreKit so purchase edge cases can be tested offline.
final class FakeStoreBackend: StoreBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var _finished: [UInt64] = []
    private var continuation: AsyncStream<StoreUpdate>.Continuation?
    private var _syncCalls = 0

    var products: [StoreProduct] = [StoreProduct(id: StickerCatalog.goose.productID!, displayPrice: "$1.99")]
    var productsError: Error?
    var purchaseResult: Result<BackendPurchase, Error> = .success(.cancelled)
    var entitlementIDs: Set<String> = []
    var syncError: Error?
    /// Called inside `purchase` so a test can look at state mid-purchase.
    var onPurchase: (() async -> Void)?

    struct Failure: Error {}

    var finished: [UInt64] { lock.withLock { _finished } }
    var syncCalls: Int { lock.withLock { _syncCalls } }

    func update(id: UInt64, product: String? = nil, revoked: Bool = false) -> StoreUpdate {
        StoreUpdate(transactionID: id, productID: product ?? StickerCatalog.goose.productID!, isRevoked: revoked) { [weak self] in
            self?.lock.withLock { self?._finished.append(id) }
        }
    }

    func send(_ update: StoreUpdate) { continuation?.yield(update) }

    func products(for ids: [String]) async throws -> [StoreProduct] {
        if let productsError { throw productsError }
        return products.filter { ids.contains($0.id) }
    }
    func purchase(_ productID: String) async throws -> BackendPurchase {
        await onPurchase?()
        return try purchaseResult.get()
    }
    func entitlements() async -> Set<String> { entitlementIDs }
    func sync() async throws {
        lock.withLock { _syncCalls += 1 }
        if let syncError { throw syncError }
    }
    func updates() -> AsyncStream<StoreUpdate> {
        AsyncStream { self.continuation = $0 }
    }
}
