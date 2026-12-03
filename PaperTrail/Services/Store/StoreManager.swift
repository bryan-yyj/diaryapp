import Foundation
import Observation

enum PurchaseOutcome: Equatable {
    case purchased
    case pending
    case cancelled
    case unverified
    case failed
    /// Prices never loaded, so there is nothing to buy yet.
    case unavailable
    /// Another purchase or restore is already running.
    case busy
}

/// Owns the shop's state. The editor never waits on it: ownership starts empty and fills in,
/// and every failure ends as a quiet message, never a crash or a blocked screen.
@MainActor
@Observable
final class StoreManager {
    enum LoadState: Equatable { case idle, loading, loaded, failed }

    private(set) var loadState: LoadState = .idle
    private(set) var products: [String: StoreProduct] = [:]
    /// Product IDs the person owns right now (StoreKit entitlements).
    private(set) var owned: Set<String> = []
    /// Waiting for Ask to Buy approval.
    private(set) var pending: Set<String> = []
    private(set) var busyProductID: String?
    private(set) var isRestoring = false
    private(set) var notice: String?

    private let backend: StoreBackend
    /// The last state applied for each transaction: `true` once revoked.
    private var handled: [UInt64: Bool] = [:]
    /// Counts applied transactions, so a slower entitlement read can't overwrite a newer one.
    private var changes = 0
    private var listener: Task<Void, Never>?

    init(backend: StoreBackend) { self.backend = backend }

    // MARK: Launch

    /// Call once at app launch: listen for transactions, then load ownership and prices.
    func start() async {
        startListening()
        await refreshEntitlements()
        await loadProducts()
    }

    func startListening() {
        guard listener == nil else { return }
        let stream = backend.updates()
        listener = Task { [weak self] in
            for await update in stream { await self?.handle(update) }
        }
    }

    // MARK: Prices

    func loadProducts() async {
        guard loadState != .loading else { return }
        loadState = .loading
        do {
            let found = try await backend.products(for: StickerCatalog.productIDs)
            products = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
            loadState = .loaded
        } catch {
            loadState = .failed
        }
    }

    func displayPrice(_ pack: StickerPack) -> String? {
        pack.productID.flatMap { products[$0]?.displayPrice }
    }

    // MARK: Ownership

    func refreshEntitlements() async {
        var current: Set<String>
        var seen: Int
        repeat {
            seen = changes
            current = await backend.entitlements()
        } while seen != changes
        owned = current
        pending.subtract(owned)
    }

    func canUse(_ pack: StickerPack) -> Bool { StickerPlacements.canUse(pack, owned: owned) }

    func isPending(_ pack: StickerPack) -> Bool { pack.productID.map(pending.contains) ?? false }

    /// Applies one verified transaction. Safe to call twice with the same transaction.
    func handle(_ update: StoreUpdate) async {
        // Only a repeat of the same state is skipped: a reversed refund reuses the transaction ID.
        guard handled[update.transactionID] != update.isRevoked else { return }
        handled[update.transactionID] = update.isRevoked
        changes += 1

        if update.isRevoked {
            // Refund or revoke: no new placements from this pack. Placed stickers stay on the page.
            // A late refund of an old purchase must not lock a pack that was bought again.
            if !(await backend.entitlements()).contains(update.productID) {
                owned.remove(update.productID)
            }
        } else {
            owned.insert(update.productID)   // deliver to the tray first,
            pending.remove(update.productID)
        }
        await update.finish()                // then tell Apple it was delivered.
    }

    // MARK: Buy and restore

    @discardableResult
    func purchase(_ pack: StickerPack) async -> PurchaseOutcome {
        guard let productID = pack.productID, products[productID] != nil else {
            notice = "Prices aren't loaded yet. Try again in a moment."
            return .unavailable
        }
        guard busyProductID == nil, !isRestoring else { return .busy }
        guard !owned.contains(productID) else { return .purchased }

        busyProductID = productID
        notice = nil
        defer { busyProductID = nil }
        do {
            switch try await backend.purchase(productID) {
            case .success(let update):
                await handle(update)
                return owned.contains(productID) ? .purchased : .failed
            case .pending:
                pending.insert(productID)
                notice = "Waiting for approval. Your stickers will show up once it's approved."
                return .pending
            case .cancelled:
                return .cancelled
            case .unverified:
                notice = "We couldn't confirm that purchase, so nothing was unlocked."
                return .unverified
            }
        } catch {
            notice = "That didn't go through. Try again in a moment."
            return .failed
        }
    }

    /// Only runs when tapped, because it can ask for the Apple ID password.
    @discardableResult
    func restore() async -> Bool {
        guard !isRestoring, busyProductID == nil else { return false }
        isRestoring = true
        notice = nil
        defer { isRestoring = false }
        do {
            try await backend.sync()
        } catch {
            notice = "Couldn't reach the App Store. Try again later."
            return false
        }
        await refreshEntitlements()
        notice = owned.isEmpty ? "No sticker packs to restore." : "Your sticker packs are back."
        return true
    }

    func clearNotice() { notice = nil }
}
