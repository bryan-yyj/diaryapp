import XCTest
import LocalAuthentication
@testable import PaperTrail

@MainActor
final class StoreManagerTests: XCTestCase {
    var backend: FakeStoreBackend!
    var store: StoreManager!
    let goose = StickerCatalog.goose
    var gooseID: String { goose.productID! }

    override func setUp() async throws {
        backend = FakeStoreBackend()
        store = StoreManager(backend: backend)
        await store.loadProducts()
    }

    // MARK: Prices

    func testPricesComeFromTheStore() {
        XCTAssertEqual(store.loadState, .loaded)
        XCTAssertEqual(store.displayPrice(goose), "$1.99")
    }

    func testPaidPacksSayTheyAreStickerPacksWhereTheyAreSold() {
        XCTAssertEqual(goose.shopName, "Goose behaviour sticker pack")
        XCTAssertEqual(StickerCatalog.starter.shopName, StickerCatalog.starter.name)
    }

    func testFreePackHasNoPriceAndIsAlwaysUsable() {
        XCTAssertNil(store.displayPrice(StickerCatalog.starter))
        XCTAssertTrue(store.canUse(StickerCatalog.starter))
    }

    func testPriceLoadFailureThenRetrySucceeds() async {
        backend.productsError = FakeStoreBackend.Failure()
        store = StoreManager(backend: backend)
        await store.loadProducts()
        XCTAssertEqual(store.loadState, .failed)
        XCTAssertNil(store.displayPrice(goose))
        // Previews must still work: free pack stays usable with the store down.
        XCTAssertTrue(store.canUse(StickerCatalog.starter))

        backend.productsError = nil
        await store.loadProducts()
        XCTAssertEqual(store.loadState, .loaded)
        XCTAssertEqual(store.displayPrice(goose), "$1.99")
    }

    // MARK: Buying

    func testVerifiedPurchaseUnlocksThenFinishes() async {
        backend.onPurchase = { [unowned self] in
            XCTAssertTrue(self.backend.finished.isEmpty)
        }
        backend.purchaseResult = .success(.success(backend.update(id: 1)))
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .purchased)
        XCTAssertTrue(store.canUse(goose))
        XCTAssertEqual(backend.finished, [1])
    }

    func testUnverifiedPurchaseNeverUnlocks() async {
        backend.purchaseResult = .success(.unverified)
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .unverified)
        XCTAssertFalse(store.canUse(goose))
        XCTAssertTrue(backend.finished.isEmpty)
        XCTAssertNotNil(store.notice)
    }

    func testCancelledPurchaseLeavesNothingChanged() async {
        backend.purchaseResult = .success(.cancelled)
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .cancelled)
        XCTAssertFalse(store.canUse(goose))
        XCTAssertNil(store.busyProductID)
    }

    func testPendingAskToBuyShowsWaitingThenUnlocksWhenApproved() async {
        backend.purchaseResult = .success(.pending)
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .pending)
        XCTAssertTrue(store.isPending(goose))
        XCTAssertFalse(store.canUse(goose))

        await store.handle(backend.update(id: 7))     // approval arrives later
        XCTAssertTrue(store.canUse(goose))
        XCTAssertFalse(store.isPending(goose))
    }

    func testPurchaseErrorKeepsStoreUsableAndClearsBusy() async {
        backend.purchaseResult = .failure(FakeStoreBackend.Failure())
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .failed)
        XCTAssertNil(store.busyProductID)
        XCTAssertFalse(store.canUse(goose))

        backend.purchaseResult = .success(.success(backend.update(id: 2)))
        let retry = await store.purchase(goose)
        XCTAssertEqual(retry, .purchased)
    }

    func testCannotBuyBeforePricesLoad() async {
        backend.productsError = FakeStoreBackend.Failure()
        store = StoreManager(backend: backend)
        await store.loadProducts()
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .unavailable)
    }

    func testFreePackIsNotPurchasable() async {
        let outcome = await store.purchase(StickerCatalog.starter)
        XCTAssertEqual(outcome, .unavailable)
    }

    func testBuyingAnOwnedPackDoesNotChargeAgain() async {
        await store.handle(backend.update(id: 1))
        backend.purchaseResult = .failure(FakeStoreBackend.Failure())   // would fail if it were called
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .purchased)
    }

    func testSecondPurchaseWhileOneIsRunningIsRejected() async {
        backend.purchaseResult = .success(.success(backend.update(id: 3)))
        backend.onPurchase = { [unowned self] in
            let second = await self.store.purchase(self.goose)
            XCTAssertEqual(second, .busy)
        }
        let outcome = await store.purchase(goose)
        XCTAssertEqual(outcome, .purchased)
        XCTAssertEqual(backend.finished, [3])
    }

    // MARK: Transactions

    func testSameTransactionTwiceIsHandledOnce() async {
        let update = backend.update(id: 9)
        await store.handle(update)
        await store.handle(update)
        XCTAssertEqual(backend.finished, [9])
        XCTAssertTrue(store.canUse(goose))
    }

    func testRefundRemovesAccessButNotOtherPacks() async {
        await store.handle(backend.update(id: 4))
        XCTAssertTrue(store.canUse(goose))
        await store.handle(backend.update(id: 4, revoked: true))
        XCTAssertFalse(store.canUse(goose))
        XCTAssertTrue(store.canUse(StickerCatalog.starter))
    }

    func testRevokeThenRepurchaseUnlocksAgain() async {
        await store.handle(backend.update(id: 4))
        await store.handle(backend.update(id: 4, revoked: true))
        await store.handle(backend.update(id: 5))
        XCTAssertTrue(store.canUse(goose))
    }

    func testReversedRefundOnTheSameTransactionUnlocksAgain() async {
        await store.handle(backend.update(id: 4))
        await store.handle(backend.update(id: 4, revoked: true))
        await store.handle(backend.update(id: 4))
        XCTAssertTrue(store.canUse(goose))
    }

    func testLateRefundOfAnOldPurchaseKeepsARepurchasedPack() async {
        await store.handle(backend.update(id: 5))
        backend.entitlementIDs = [gooseID]            // the newer purchase is still valid
        await store.handle(backend.update(id: 4, revoked: true))
        XCTAssertTrue(store.canUse(goose))
    }

    func testUpdatesListenerAppliesTransactionsFromOutsideTheShop() async throws {
        store.startListening()
        store.startListening()                        // second call must not double up
        try await Task.sleep(nanoseconds: 100_000_000)
        backend.send(backend.update(id: 11))
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(store.canUse(goose))
        XCTAssertEqual(backend.finished, [11])
    }

    // MARK: Entitlements and restore

    func testLaunchLoadsOwnedPacksFromEntitlements() async {
        backend.entitlementIDs = [gooseID]
        await store.refreshEntitlements()
        XCTAssertTrue(store.canUse(goose))
    }

    func testRestoreSyncsThenReloadsEntitlements() async {
        backend.entitlementIDs = [gooseID]
        let ok = await store.restore()
        XCTAssertTrue(ok)
        XCTAssertEqual(backend.syncCalls, 1)
        XCTAssertTrue(store.canUse(goose))
        XCTAssertFalse(store.isRestoring)
    }

    func testRestoreFailureSaysSoAndChangesNothing() async {
        backend.syncError = FakeStoreBackend.Failure()
        let ok = await store.restore()
        XCTAssertFalse(ok)
        XCTAssertNotNil(store.notice)
        XCTAssertFalse(store.isRestoring)
    }

    func testRestoreWithNothingBoughtSaysSo() async {
        let ok = await store.restore()
        XCTAssertTrue(ok)
        XCTAssertEqual(store.notice, "No sticker packs to restore.")
    }

    // MARK: Device lock

    func testLockedEntriesStayClosedUnlessThereIsNoPasscode() {
        func error(_ code: LAError.Code) -> NSError { NSError(domain: LAError.errorDomain, code: code.rawValue) }
        XCTAssertTrue(Auth.opensWithoutAuthentication(error(.passcodeNotSet)))
        XCTAssertFalse(Auth.opensWithoutAuthentication(error(.biometryLockout)))
        XCTAssertFalse(Auth.opensWithoutAuthentication(error(.notInteractive)))
        XCTAssertFalse(Auth.opensWithoutAuthentication(nil))
    }

    func testStartDoesNotCallSync() async {
        store = StoreManager(backend: backend)
        await store.start()
        XCTAssertEqual(backend.syncCalls, 0, "AppStore.sync() may only run when Restore is tapped")
    }
}
