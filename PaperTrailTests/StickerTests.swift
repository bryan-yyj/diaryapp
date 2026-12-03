import XCTest
import SwiftData
import UIKit
@testable import PaperTrail

final class StickerCatalogTests: XCTestCase {
    func testPackIDsAreUnique() {
        let ids = StickerCatalog.all.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
    }

    func testProductIDsAreUniqueAndOnlyPaidPacksHaveOne() {
        let products = StickerCatalog.all.compactMap(\.productID)
        XCTAssertEqual(products.count, Set(products).count)
        XCTAssertNil(StickerCatalog.starter.productID, "The starter sheet is free")
        for pack in StickerCatalog.all where !pack.isFree {
            XCTAssertTrue(pack.productID!.hasPrefix(StickerCatalog.productPrefix), pack.id)
        }
    }

    func testStickerIDsAreUniqueAcrossAllPacksAndNamespaced() {
        var seen = Set<String>()
        for pack in StickerCatalog.all {
            for sticker in pack.stickers {
                XCTAssertTrue(sticker.id.hasPrefix(pack.id + "."), "\(sticker.id) should start with \(pack.id).")
                XCTAssertTrue(seen.insert(sticker.id).inserted, "Duplicate sticker ID \(sticker.id)")
            }
        }
    }

    func testEveryStickerHasArtInTheBuild() {
        for pack in StickerCatalog.released {
            XCTAssertFalse(pack.stickers.isEmpty, "\(pack.id) is released with no stickers")
            for sticker in pack.stickers {
                XCTAssertTrue(StickerArt.hasArt(sticker.id), "No art for \(sticker.id)")
            }
        }
    }

    func testNoArtWithoutACatalogEntry() {
        for id in StickerArt.drawn {
            XCTAssertNotNil(StickerCatalog.sticker(id), "\(id) is drawn but not in the catalog")
        }
        let prefixes = StickerCatalog.all.map { $0.id + "." }
        let files = Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: nil) ?? []
        for name in files.map({ $0.deletingPathExtension().lastPathComponent }) where prefixes.contains(where: name.hasPrefix) {
            XCTAssertNotNil(StickerCatalog.sticker(name), "\(name).png ships but is not in any pack")
        }
    }

    func testAllFivePacksFromTheLicenseDocAreInTheShop() {
        XCTAssertEqual(StickerCatalog.released.map(\.id),
                       ["starter", "goose", "cozy-shops", "oreo-doodle", "desk-daydreams", "super-cute-cafe"])
        XCTAssertEqual(StickerCatalog.productIDs.count, 5)
    }

    func testStoreKitProductIDsMatchTheTestConfiguration() {
        XCTAssertEqual(Set(StickerCatalog.productIDs), Set(["goose", "cozy-shops", "oreo-doodle", "desk-daydreams", "super-cute-cafe"]
            .map { StickerCatalog.productPrefix + $0 }))
    }

    func testCreditsMatchTheLicenseDoc() {
        let credits = StickerCatalog.all.compactMap(\.credit)
        XCTAssertEqual(credits.count, 5)
        XCTAssertTrue(credits.contains("Oreo Doodle Icons — Nicole Tang (MIT)"))
        XCTAssertTrue(credits.contains("Cobra-Chicken — Duckhive (CC0)"))
        for pack in StickerCatalog.all where pack.credit != nil {
            XCTAssertNotNil(pack.sourceURL, pack.id)
        }
    }

    func testEveryCreditedPackShipsItsLicenseText() {
        for pack in StickerCatalog.all where pack.credit != nil {
            XCTAssertFalse(pack.licenseFiles.isEmpty, pack.id)
            for file in pack.licenseFiles {
                XCTAssertNotNil(CreditsView.licenseText(file), "\(file).txt missing from the app")
            }
        }
    }

    func testOreoLicenseIsBundledWithTheCopyrightLine() throws {
        let text = try XCTUnwrap(CreditsView.licenseText("OreoDoodle-LICENSE"), "License file missing from the app bundle")
        XCTAssertTrue(text.contains("Copyright (c) 2026 Nicole Tang"))
        XCTAssertTrue(text.contains("MIT License"))
    }
}

@MainActor
final class StickerPlacementTests: XCTestCase {
    var container: ModelContainer!   // must outlive the context
    var context: ModelContext!
    var entry: Entry!
    let gooseOwned: Set<String> = [StickerCatalog.goose.productID!]

    override func setUp() async throws {
        container = try ModelContainer(
            for: Entry.self, StickerPlacement.self, TapePlacement.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
        entry = Entry(note: "hi", photoFileName: "photo", isLocked: false)
        context.insert(entry)
    }

    private func sticker(_ asset: String = "starter.plane", x: Double = 0.5, y: Double = 0.5) -> PlacedSticker {
        PlacedSticker(assetID: asset, x: x, y: y)
    }

    private func page() -> [PlacedSticker] {
        StickerPlacements.page(StickerPlacements.placements(for: entry.id, context: context))
    }

    func testStickerStaysExactlyWhereItWasDropped() {
        let s = sticker(x: 0.137, y: 1.42)
        XCTAssertEqual(StickerPlacements.add(s, to: entry, owned: [], context: context), .placed)
        XCTAssertEqual(page(), [s])
    }

    func testAnyNumberOfStickersEvenOnTheSameSpot() {
        for _ in 0..<12 { StickerPlacements.add(sticker(), to: entry, owned: [], context: context) }
        XCTAssertEqual(page().count, 12)
    }

    func testWorksOnAnEntryWithoutAPhoto() {
        let textOnly = Entry(note: "words", photoFileName: nil, isLocked: false)
        context.insert(textOnly)
        XCTAssertEqual(StickerPlacements.add(sticker(), to: textOnly, owned: [], context: context), .placed)
    }

    func testDropsOutsideThePageArePulledBackIn() {
        XCTAssertEqual(StickerPlacements.clamp(x: -3, y: -1).x, 0)
        XCTAssertEqual(StickerPlacements.clamp(x: -3, y: -1).y, 0)
        XCTAssertEqual(StickerPlacements.clamp(x: 9, y: 9, maxY: 1.5).x, 1)
        XCTAssertEqual(StickerPlacements.clamp(x: 9, y: 9, maxY: 1.5).y, 1.5)
    }

    func testBrokenNumbersNeverReachStorage() {
        StickerPlacements.add(sticker(x: .nan, y: .infinity), to: entry, owned: [], context: context)
        XCTAssertTrue(page().allSatisfy { $0.x.isFinite && $0.y.isFinite })
    }

    func testTappedStickersLandOnThePageAndDoNotStack() {
        let spots = (0..<10).map { StickerPlacements.defaultSpot(count: $0) }
        XCTAssertTrue(spots.allSatisfy { (0...1).contains($0.x) && $0.y >= 0 })
        XCTAssertEqual(Set(spots.map { "\($0.x),\($0.y)" }).count, spots.count)
    }

    func testPaidStickerNeedsOwnership() {
        XCTAssertEqual(StickerPlacements.add(sticker("goose.honk"), to: entry, owned: [], context: context), .notOwned)
        XCTAssertTrue(page().isEmpty)
        XCTAssertEqual(StickerPlacements.add(sticker("goose.honk"), to: entry, owned: gooseOwned, context: context), .placed)
    }

    func testUnknownStickerIsRefused() {
        XCTAssertEqual(StickerPlacements.add(sticker("nope.nothing"), to: entry, owned: gooseOwned, context: context), .unknownSticker)
        XCTAssertTrue(page().isEmpty)
    }

    func testSubmittingWritesTheWholeDraft() {
        let draft = [sticker(x: 0.1), sticker("starter.star.blush", x: 0.9)]
        StickerPlacements.save(draft, for: entry, owned: [], context: context)
        XCTAssertEqual(Set(page().map(\.id)), Set(draft.map(\.id)))
    }

    func testAPackRefundedBeforeSubmittingIsLeftOut() {
        StickerPlacements.save([sticker(), sticker("goose.honk")], for: entry, owned: [], context: context)
        XCTAssertEqual(page().map(\.assetID), ["starter.plane"])
    }

    func testStickersSavedBeforeARefundStayOnThePage() {
        StickerPlacements.save([sticker("goose.idle")], for: entry, owned: gooseOwned, context: context)
        XCTAssertFalse(StickerPlacements.canUse("goose.idle", owned: []))
        XCTAssertEqual(page().map(\.assetID), ["goose.idle"])
    }

    func testPlacementsBelongToOneEntryOnly() {
        let other = Entry(note: "other", photoFileName: nil, isLocked: false)
        context.insert(other)
        StickerPlacements.add(sticker(), to: entry, owned: [], context: context)
        XCTAssertTrue(StickerPlacements.placements(for: other.id, context: context).isEmpty)
    }

    func testDeletingAnEntryLeavesNoOrphanPlacements() {
        StickerPlacements.add(sticker(), to: entry, owned: [], context: context)
        StickerPlacements.removeAll(entryID: entry.id, context: context)
        XCTAssertTrue(page().isEmpty)
    }

    // MARK: Pulling a sticker out of the collection

    private let pageRect = CGRect(x: 20, y: 120, width: 350, height: 440)

    func testReleaseOverThePageLandsJustAboveTheFinger() throws {
        let spot = try XCTUnwrap(StickerPlacements.dropPosition(
            finger: CGPoint(x: 195, y: 300 + StickerPlacements.dragLift), page: pageRect, trayTop: 560))
        XCTAssertEqual(spot.x, 0.5, accuracy: 0.001)
        XCTAssertEqual(spot.y, 180.0 / 350, accuracy: 0.001)
    }

    func testLettingGoBackOverTheCollectionAddsNothing() {
        XCTAssertNil(StickerPlacements.dropPosition(finger: CGPoint(x: 100, y: 700), page: pageRect, trayTop: 560))
    }

    func testReleaseAboveOrBesideThePageIsPulledOntoIt() throws {
        let spot = try XCTUnwrap(StickerPlacements.dropPosition(finger: CGPoint(x: -50, y: 10), page: pageRect, trayTop: 560))
        XCTAssertEqual(spot.x, 0)
        XCTAssertEqual(spot.y, 0)
    }

    func testBinAgreesWithTheDropRuleForAPulledSticker() {
        let lift = StickerPlacements.dragLift
        for y: CGFloat in [200, 559, 560 + lift - 1, 560 + lift, 800] {
            let finger = CGPoint(x: 100, y: y)
            let binned = StickerPlacements.isOverBin(finger: finger, trayTop: 560, lift: lift)
            let placed = StickerPlacements.dropPosition(finger: finger, page: pageRect, trayTop: 560) != nil
            XCTAssertNotEqual(binned, placed, "finger at \(y) must be exactly one of binned or placed")
        }
    }

    func testPageStickerIsBinnedOnlyOnceItReachesTheCollection() {
        XCTAssertFalse(StickerPlacements.isOverBin(finger: CGPoint(x: 10, y: 559), trayTop: 560))
        XCTAssertTrue(StickerPlacements.isOverBin(finger: CGPoint(x: 10, y: 560), trayTop: 560))
    }

    func testPageNotMeasuredYetAddsNothing() {
        XCTAssertNil(StickerPlacements.dropPosition(finger: CGPoint(x: 100, y: 100), page: .zero, trayTop: 560))
    }
}

final class TrayHeightTests: XCTestCase {
    func testTrayCannotBeDraggedBelowCollapsedOrAboveTheTallStop() {
        XCTAssertEqual(TrayHeight.clamp(0, available: 800), TrayHeight.collapsed)
        XCTAssertEqual(TrayHeight.clamp(5000, available: 800), 800 * 0.64, accuracy: 0.01)
    }

    func testTallStopLeavesRoomForThePage() {
        XCTAssertLessThan(TrayHeight.stops(available: 800).last!, 800 * 0.7)
    }

    func testReleaseSnapsToTheNearestStop() {
        let stops = TrayHeight.stops(available: 800)
        XCTAssertEqual(stops.count, 3)
        XCTAssertEqual(TrayHeight.snap(stops[0] + 10, available: 800), stops[0])
        XCTAssertEqual(TrayHeight.snap(stops[1] - 10, available: 800), stops[1])
        XCTAssertEqual(TrayHeight.snap(9999, available: 800), stops[2])
        XCTAssertEqual(TrayHeight.snap(-200, available: 800), stops[0])
    }

    func testTinyScreensNeverProduceANegativeOrShrunkenTray() {
        for h: CGFloat in [0, 100, 300, 400] {
            XCTAssertTrue(TrayHeight.stops(available: h).allSatisfy { $0 >= TrayHeight.collapsed })
        }
    }
}

final class SubmitAndTutorialTests: XCTestCase {
    func testNoticeShowsUntilDontShowAgain() {
        XCTAssertTrue(SubmitNotice.shouldShow(skipped: false))
        XCTAssertFalse(SubmitNotice.shouldShow(skipped: true))
    }

    func testToursAreCompleteAndInOrder() {
        for steps in [Tour.home, Tour.editor] {
            XCTAssertEqual(steps.map(\.id), Array(0..<steps.count))
            XCTAssertTrue(steps.allSatisfy { !$0.title.isEmpty && !$0.text.isEmpty })
        }
        XCTAssertEqual(Tour.home.compactMap(\.spot), [.calendar, .today, .settings, .add, .diary])
        XCTAssertEqual(Tour.editor.compactMap(\.spot), [.more, .wand, .sticker, .placed, .tape, .trace, .tapeDone, .wand, .save])
        XCTAssertTrue(Tour.editor.last!.text.contains("can't edit"))
    }

    private func run(_ actions: [Tour.Action], from start: Int, in steps: [Tour.Step]) -> Int {
        actions.reduce(start) { Tour.index(after: $1, at: $0, in: steps) }
    }

    func testHomeTourOnlyMovesWhenTheRightButtonIsTapped() {
        XCTAssertEqual(run([.openDiary], from: 4, in: Tour.home), 4)
        XCTAssertEqual(run([.openMenu, .openDiary], from: 4, in: Tour.home), Tour.home.count)
    }

    func testDecoratingWalkthroughEndsOnSave() {
        let all: [Tour.Action] = [.openDecorate, .addSticker]
        XCTAssertEqual(run(all, from: 2, in: Tour.editor), 4)
        XCTAssertEqual(run([.pickTape, .drawTape, .finishTape, .closeDecorate], from: 5, in: Tour.editor), 9)
    }

    func testPuttingTapeDownEarlyAsksForItAgain() {
        XCTAssertEqual(run([.pickTape, .finishTape], from: 5, in: Tour.editor), 5)
    }

    func testClosingTheCollectionEarlySkipsToSave() {
        for step in 3...7 { XCTAssertEqual(run([.closeDecorate], from: step, in: Tour.editor), 9) }
        XCTAssertEqual(run([.closeDecorate], from: 1, in: Tour.editor), 1)
    }

    func testNoteNeverCoversWhatMustBeTouched() {
        let screen = CGSize(width: 390, height: 844)
        let cases = [
            [CGRect(x: 20, y: 100, width: 350, height: 300)],
            [CGRect(x: 170, y: 760, width: 60, height: 60)],
            [CGRect(x: 15, y: 520, width: 70, height: 70), CGRect(x: 220, y: 200, width: 150, height: 110)]
        ]
        for holes in cases {
            let y = Tour.noteCenter(avoiding: holes, noteHeight: 170, in: screen)
            let note = CGRect(x: 25, y: y - 85, width: 340, height: 170)
            XCTAssertFalse(holes.contains { $0.intersects(note) }, "covers \(holes)")
            XCTAssertTrue(CGRect(origin: .zero, size: screen).contains(note))
        }
    }

    func testSmallButtonsGetARoundSpotlightAndTheCalendarABox() {
        let plus = Tour.spotlight(CGRect(x: 170, y: 790, width: 52, height: 52))
        XCTAssertTrue(Tour.isRound(plus))
        XCTAssertEqual(plus.width, plus.height)
        XCTAssertGreaterThan(plus.width, 52)
        let calendar = CGRect(x: 20, y: 100, width: 360, height: 330)
        XCTAssertFalse(Tour.isRound(calendar), "a big square target must get a box, not a corner-cutting circle")
        XCTAssertTrue(Tour.spotlight(calendar).contains(calendar))
        XCTAssertFalse(Tour.isRound(CGRect(x: 0, y: 0, width: 360, height: 120)))
    }
}

final class TapeTests: XCTestCase {
    func testDiagonalStripGeometry() {
        let m = TapeGeometry.metrics(CGPoint(x: 10, y: 10), CGPoint(x: 70, y: 90))
        XCTAssertEqual(m.length, 100, accuracy: 0.001)
        XCTAssertEqual(m.angle, atan2(80.0, 60.0), accuracy: 0.0001)
        XCTAssertEqual(m.center.x, 40); XCTAssertEqual(m.center.y, 50)
    }

    func testDraggingLeftOrUpGivesTheOppositeAngle() {
        XCTAssertEqual(TapeGeometry.metrics(.zero, CGPoint(x: -50, y: 0)).angle, .pi, accuracy: 0.0001)
        XCTAssertEqual(TapeGeometry.metrics(.zero, CGPoint(x: 0, y: -50)).angle, -.pi / 2, accuracy: 0.0001)
    }

    func testTapsAndTinyDragsMakeNoStrip() {
        XCTAssertNil(TapePlacements.makeStrip("tape.starter.stars", from: CGPoint(x: 50, y: 50), to: CGPoint(x: 50, y: 50), pageWidth: 350, order: 0))
        XCTAssertNil(TapePlacements.makeStrip("tape.starter.stars", from: CGPoint(x: 50, y: 50), to: CGPoint(x: 58, y: 57), pageWidth: 350, order: 0))
        XCTAssertNotNil(TapePlacements.makeStrip("tape.starter.stars", from: CGPoint(x: 50, y: 50), to: CGPoint(x: 62, y: 50), pageWidth: 350, order: 0))
    }

    func testShorteningWithoutLiftingUsesOnlyTheLatestPoint() throws {
        // The preview and the final strip depend only on the anchor and where the finger is now.
        let anchor = CGPoint(x: 20, y: 20)
        let long = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", from: anchor, to: CGPoint(x: 220, y: 220), pageWidth: 350, order: 0))
        let short = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", from: anchor, to: CGPoint(x: 80, y: 80), pageWidth: 350, order: 0))
        XCTAssertEqual(long.startX, short.startX); XCTAssertEqual(long.startY, short.startY)
        XCTAssertLessThan(TapeGeometry.metrics(short.start(width: 350), short.end(width: 350)).length,
                          TapeGeometry.metrics(long.start(width: 350), long.end(width: 350)).length)
    }

    func testPatternScaleNeverDependsOnLength() throws {
        let tile = try XCTUnwrap(TapeArt.tile("tape.starter.stars"))
        let scale = TapeArt.patternScale(tile)
        XCTAssertEqual(tile.size.height * scale, TapeArt.width, accuracy: 0.001)
        XCTAssertEqual(tile.size.width, tile.size.height, "tiles are square so stars keep their shape")
    }

    func testStripsAreStoredInPageWidthsAndClampedOnThePage() throws {
        let t = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", from: CGPoint(x: -30, y: 35), to: CGPoint(x: 175, y: 700),
                                                       pageWidth: 350, maxY: 1.5, order: 0))
        XCTAssertEqual(t.startX, 0); XCTAssertEqual(t.startY, 0.1, accuracy: 0.0001)
        XCTAssertEqual(t.endX, 0.5, accuracy: 0.0001); XCTAssertEqual(t.endY, 1.5)
    }

    func testTapeDesignsAreNamespacedUniqueAndShipTheirTiles() {
        var seen = Set<String>()
        for pack in StickerCatalog.released {
            for tape in pack.tapes {
                XCTAssertTrue(tape.id.hasPrefix("tape.\(pack.id)."), tape.id)
                XCTAssertTrue(seen.insert(tape.id).inserted, "duplicate \(tape.id)")
                XCTAssertNotNil(TapeArt.tile(tape.id), "no tile for \(tape.id)")
            }
        }
        XCTAssertFalse(StickerCatalog.starter.tapes.isEmpty, "everyone gets free tape")
        XCTAssertTrue(StickerCatalog.released.allSatisfy { !$0.tapes.isEmpty })
    }

    func testTapeCountsMatchThePriceTier() {
        // S$1.99 pack: two tapes. S$2.99 packs: three. The free starter sheet keeps its three.
        XCTAssertEqual(StickerCatalog.goose.tapes.count, 2)
        for pack in [StickerCatalog.cozyShops, StickerCatalog.oreoDoodle, StickerCatalog.deskDaydreams, StickerCatalog.superCuteCafe] {
            XCTAssertEqual(pack.tapes.count, 3, pack.id)
        }
        XCTAssertEqual(StickerCatalog.starter.tapes.count, 3)
    }

    func testTapeOwnershipFollowsItsPack() {
        XCTAssertTrue(TapePlacements.canUse("tape.starter.stars", owned: []))
        XCTAssertFalse(TapePlacements.canUse("tape.goose.dots", owned: []))
        XCTAssertTrue(TapePlacements.canUse("tape.goose.dots", owned: [StickerCatalog.goose.productID!]))
        XCTAssertFalse(TapePlacements.canUse("tape.nope.none", owned: []))
    }
}

@MainActor
final class TapeStorageTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!
    var entry: Entry!

    override func setUp() async throws {
        container = try ModelContainer(for: Entry.self, StickerPlacement.self, TapePlacement.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = container.mainContext
        entry = Entry(note: "", photoFileName: "p", isLocked: false)
        context.insert(entry)
    }

    private func strip(_ asset: String = "tape.starter.checks", order: Int) -> PlacedTape {
        PlacedTape(assetID: asset, startX: 0.1, startY: 0.2, endX: 0.7, endY: 0.9, order: order)
    }

    func testSavedStripsComeBackExactlyAndInStackingOrder() {
        let draft = [strip(order: 5), strip("tape.starter.stars", order: 2)]
        TapePlacements.save(draft, for: entry, owned: [], context: context)
        let back = TapePlacements.page(TapePlacements.placements(for: entry.id, context: context))
        XCTAssertEqual(back.map(\.assetID), ["tape.starter.stars", "tape.starter.checks"])
        XCTAssertEqual(back.map(\.order), [0, 1])
        XCTAssertEqual(back[1].startX, 0.1); XCTAssertEqual(back[1].endY, 0.9)
        XCTAssertEqual(Set(back.map(\.id)), Set(draft.map(\.id)))
    }

    func testUnownedOrUnknownTapeIsLeftOut() {
        TapePlacements.save([strip(order: 0), strip("tape.goose.dots", order: 1), strip("tape.nope.x", order: 2)],
                            for: entry, owned: [], context: context)
        XCTAssertEqual(TapePlacements.placements(for: entry.id, context: context).map(\.assetID), ["tape.starter.checks"])
    }

    func testDeletingAnEntryRemovesItsTape() {
        TapePlacements.save([strip(order: 0)], for: entry, owned: [], context: context)
        TapePlacements.removeAll(entryID: entry.id, context: context)
        XCTAssertTrue(TapePlacements.placements(for: entry.id, context: context).isEmpty)
    }
}

final class CurvedTapeTests: XCTestCase {
    private func trail(_ points: [CGPoint]) -> [CGPoint] {
        points.reduce(into: []) { $0 = TapePath.extend($0, with: $1) }
    }

    private var arc: [CGPoint] {
        stride(from: 0.0, through: Double.pi, by: 0.15).map { CGPoint(x: 170 - 100 * cos($0), y: 200 - 100 * sin($0)) }
    }

    func testACurveStaysACurve() throws {
        let t = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", trail: trail(arc), pageWidth: 350, order: 0))
        XCTAssertGreaterThan(t.points.count, 10)
        let top = t.points.map(\.y).min()! * 350
        XCTAssertEqual(top, 100, accuracy: 6, "the bulge of the arc survives smoothing")
        XCTAssertEqual(t.startX * 350, 70, accuracy: 0.5)
        XCTAssertEqual(t.endX * 350, Double(arc.last!.x), accuracy: 0.5)
    }

    func testAWobblyStraightDragBecomesAStraightStrip() throws {
        let wobbly = (0...30).map { CGPoint(x: Double($0) * 8, y: 100 + Double($0 % 3) * 2) }
        let t = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", trail: trail(wobbly), pageWidth: 350, order: 0))
        XCTAssertEqual(t.points.count, 2)
    }

    func testDoublingBackShortensWithoutLifting() {
        let out = (0...20).map { CGPoint(x: Double($0) * 10, y: 100) }
        let back = (1...12).map { CGPoint(x: 200 - Double($0) * 10, y: 101) }
        let shortened = trail(out + back)
        XCTAssertEqual(shortened.last!.x, 80, accuracy: 0.5)
        XCTAssertLessThan(TapePath.length(shortened), 100)
    }

    func testCrossingOverItselfMakesALoopNotACut() {
        var loop = (0...10).map { CGPoint(x: Double($0) * 10, y: 100) }
        loop += stride(from: 0.2, through: 6.2, by: 0.25).map { CGPoint(x: 100 + 40 * sin($0), y: 60 + 40 * cos($0)) }
        loop += (1...6).map { CGPoint(x: 100 + Double($0) * 10, y: 100) }
        XCTAssertGreaterThan(TapePath.length(trail(loop)), 350)
    }

    func testResampleKeepsEndsAndSpacing() {
        let r = TapePath.resample([.zero, CGPoint(x: 50, y: 0), CGPoint(x: 50, y: 41)], step: 4)
        XCTAssertEqual(r.first, .zero)
        XCTAssertEqual(r.last, CGPoint(x: 50, y: 41))
        XCTAssertTrue(zip(r, r.dropFirst()).allSatisfy { TapePath.distance($0, $1) <= 5.5 })
    }

}

@MainActor
final class CurvedTapeStorageTests: XCTestCase {
    func testACurveReopensPointForPoint() throws {
        let container = try ModelContainer(for: Entry.self, StickerPlacement.self, TapePlacement.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let entry = Entry(note: "", photoFileName: nil, isLocked: false)
        container.mainContext.insert(entry)
        let curve = PlacedTape(assetID: "tape.starter.stars", points: [
            TapePoint(x: 0.1, y: 0.1), TapePoint(x: 0.3, y: 0.4), TapePoint(x: 0.6, y: 0.2)], order: 0)
        TapePlacements.save([curve], for: entry, owned: [], context: container.mainContext)
        XCTAssertEqual(TapePlacements.page(TapePlacements.placements(for: entry.id, context: container.mainContext)), [curve])
    }
}

final class DraftStoreTests: XCTestCase {
    private var dir: URL!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func testHalfTypedPageComesBackExactly() {
        var d = EntryDraft(note: "Today I was halfway thro", isLocked: true, pinned: "What felt hard today?")
        d.stickers = [PlacedSticker(assetID: "starter.plane", x: 0.2, y: 0.3)]
        d.tapes = [PlacedTape(assetID: "tape.starter.stars", startX: 0, startY: 0, endX: 0.5, endY: 0.5, order: 0)]
        d.wasOpen = true
        DraftStore.save(d, in: dir)
        XCTAssertEqual(DraftStore.load(in: dir), d)
    }

    func testEmptyPageLeavesNoDraft() {
        DraftStore.save(EntryDraft(note: "   \n", isLocked: true, pinned: "A question?"), in: dir)
        XCTAssertNil(DraftStore.load(in: dir))
    }

    func testErasingEverythingRemovesTheOldDraft() {
        DraftStore.save(EntryDraft(note: "words"), in: dir)
        DraftStore.save(EntryDraft(), in: dir)
        XCTAssertNil(DraftStore.load(in: dir))
    }

    func testPhotoIsKeptAndClearedWithTheDraft() {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { $0.fill(CGRect(x: 0, y: 0, width: 20, height: 20)) }
        DraftStore.savePhoto(image, in: dir)
        DraftStore.save(EntryDraft(hasPhoto: true), in: dir)
        XCTAssertNotNil(DraftStore.loadPhoto(in: dir))
        DraftStore.clear(in: dir)
        XCTAssertNil(DraftStore.loadPhoto(in: dir))
        XCTAssertNil(DraftStore.load(in: dir))
    }

    func testDamagedDraftFileIsIgnoredNotACrash() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: dir.appendingPathComponent("draft.json"))
        XCTAssertNil(DraftStore.load(in: dir))
    }

    func testDraftLivesInsideTheProtectedDiaryFolder() {
        XCTAssertTrue(DraftStore.directory.path.hasPrefix(PhotoStore.baseDirectory.path))
    }
}

@MainActor
final class QuestionTests: XCTestCase {
    func testThePoppedQuestionIsSavedBesideTheNoteNotInsideIt() throws {
        let container = try ModelContainer(for: Entry.self, StickerPlacement.self, TapePlacement.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        container.mainContext.insert(Entry(note: "words", photoFileName: nil, isLocked: false, question: "What felt hard today?"))
        let saved = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<Entry>()).first)
        XCTAssertEqual(saved.question, "What felt hard today?")
        XCTAssertEqual(saved.note, "words")
    }

    func testEntriesWithoutAQuestionHaveNone() {
        XCTAssertNil(Entry(note: "", photoFileName: nil, isLocked: false).question)
    }

    func testASecondStrokeMayStartOnTheFirst() throws {
        // Two halves of a heart sharing a start point are two separate strips.
        let a = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", from: CGPoint(x: 100, y: 200), to: CGPoint(x: 40, y: 100), pageWidth: 350, order: 0))
        let b = try XCTUnwrap(TapePlacements.makeStrip("tape.starter.stars", from: CGPoint(x: 100, y: 200), to: CGPoint(x: 160, y: 100), pageWidth: 350, order: 1))
        XCTAssertEqual(a.startX, b.startX); XCTAssertEqual(a.startY, b.startY)
        XCTAssertNotEqual(a.id, b.id)
    }
}
