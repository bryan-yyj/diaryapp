import XCTest
import SwiftData
import UIKit
@testable import PaperTrail

final class DayKeyTests: XCTestCase {
    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func testKeyIsZeroPadded() {
        XCTAssertEqual(DayKey.make(date(2026, 1, 5, 9, 0)), "2026-01-05")
    }

    func testLateNightStaysOnTheSameDay() {
        XCTAssertEqual(DayKey.make(date(2026, 12, 31, 23, 59)), "2026-12-31")
        XCTAssertEqual(DayKey.make(date(2027, 1, 1, 0, 0)), "2027-01-01")
    }

    func testEntryKeyIsFixedAtCreation() {
        let entry = Entry(note: "", photoFileName: nil, isLocked: false, createdAt: date(2026, 3, 9, 22, 0))
        XCTAssertEqual(entry.dayKey, "2026-03-09")
        entry.createdAt = date(2026, 3, 10, 1, 0)      // e.g. a time-zone shift: the key must not follow
        XCTAssertEqual(entry.dayKey, "2026-03-09")
    }

    func testEveryEntryGetsItsOwnID() {
        XCTAssertNotEqual(Entry(note: "", photoFileName: nil, isLocked: false).id,
                          Entry(note: "", photoFileName: nil, isLocked: false).id)
    }
}

final class PhotoStoreTests: XCTestCase {
    private func image(_ w: CGFloat, _ h: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { c in
            UIColor.gray.setFill(); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }
    }

    override func setUp() { PhotoStore.prepare() }

    func testSaveLoadAndDeleteRoundTrip() async throws {
        let name = try XCTUnwrap(PhotoStore.save(image(400, 300)))
        let full = await PhotoStore.load(name, thumb: false)
        let thumb = await PhotoStore.load(name, thumb: true)
        XCTAssertNotNil(full)
        XCTAssertNotNil(thumb)

        PhotoStore.delete(name)
        let gone = await PhotoStore.load(name, thumb: false)
        let goneThumb = await PhotoStore.load(name, thumb: true)
        XCTAssertNil(gone)
        XCTAssertNil(goneThumb)
    }

    func testHugePhotoIsShrunk() async throws {
        let name = try XCTUnwrap(PhotoStore.save(image(4000, 3000)))
        defer { PhotoStore.delete(name) }
        let fullLoaded = await PhotoStore.load(name, thumb: false)
        let thumbLoaded = await PhotoStore.load(name, thumb: true)
        let full = try XCTUnwrap(fullLoaded)
        let thumb = try XCTUnwrap(thumbLoaded)
        XCTAssertLessThanOrEqual(max(full.size.width, full.size.height) * full.scale, 2000)
        XCTAssertLessThanOrEqual(max(thumb.size.width, thumb.size.height) * thumb.scale, 700)
    }

    func testSmallPhotoIsNotUpscaled() async throws {
        let name = try XCTUnwrap(PhotoStore.save(image(100, 80)))
        defer { PhotoStore.delete(name) }
        let loaded = await PhotoStore.load(name, thumb: false)
        let full = try XCTUnwrap(loaded)
        XCTAssertEqual(full.size.width * full.scale, 100, accuracy: 1)
    }

    func testMissingPhotoLoadsAsNilAndDeletingNothingIsSafe() async {
        let missing = await PhotoStore.load("does-not-exist", thumb: false)
        XCTAssertNil(missing)
        PhotoStore.delete(nil)
        PhotoStore.delete("does-not-exist")
    }

    func testEachSaveGetsADistinctName() throws {
        let a = try XCTUnwrap(PhotoStore.save(image(50, 50)))
        let b = try XCTUnwrap(PhotoStore.save(image(50, 50)))
        defer { PhotoStore.delete(a); PhotoStore.delete(b) }
        XCTAssertNotEqual(a, b)
    }

    func testBackupIsExcludedByDefaultAndFollowsTheToggle() throws {
        let defaults = UserDefaults.standard
        let before = defaults.object(forKey: PhotoStore.backupKey)
        defer { defaults.set(before, forKey: PhotoStore.backupKey); PhotoStore.applyBackupPreference() }

        defaults.removeObject(forKey: PhotoStore.backupKey)
        PhotoStore.applyBackupPreference()
        XCTAssertEqual(try PhotoStore.baseDirectory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)

        defaults.set(true, forKey: PhotoStore.backupKey)
        PhotoStore.applyBackupPreference()
        XCTAssertEqual(try PhotoStore.baseDirectory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, false)
    }
}

final class PromptTests: XCTestCase {
    func testLibraryHasNoBlanksOrDuplicates() {
        XCTAssertFalse(Prompts.library.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty })
        XCTAssertEqual(Prompts.library.count, Set(Prompts.library).count)
    }

    func testPickReturnsRequestedCountWithoutRepeats() {
        let picked = Prompts.pick(4)
        XCTAssertEqual(picked.count, 4)
        XCTAssertEqual(Set(picked).count, 4)
    }

    func testPickAvoidsExcluded() {
        let excluded = Set(Prompts.library.prefix(10))
        for _ in 0..<30 { XCTAssertTrue(Set(Prompts.pick(3, excluding: excluded)).isDisjoint(with: excluded)) }
    }

    func testPickNeverCrashesWhenAskingForMoreThanExist() {
        XCTAssertEqual(Prompts.pick(500).count, Prompts.library.count)
        let nearlyAll = Set(Prompts.library.dropFirst())
        XCTAssertFalse(Prompts.pick(3, excluding: nearlyAll).isEmpty)
    }
}

final class BubbleFieldTests: XCTestCase {
    func testSpawnNeverExceedsCapacity() {
        var bubbles: [FloatingBubble] = []
        for _ in 0..<10 { BubbleField.spawn(2, into: &bubbles, capacity: 4) }
        XCTAssertLessThanOrEqual(bubbles.filter(\.isLive).count, 4)
    }

    func testLiveBubblesNeverShareAPromptOrSlot() {
        var bubbles: [FloatingBubble] = []
        BubbleField.spawn(3, into: &bubbles, capacity: 6)
        BubbleField.spawn(3, into: &bubbles, capacity: 6)
        let live = bubbles.filter(\.isLive)
        XCTAssertEqual(Set(live.map(\.text)).count, live.count)
        XCTAssertEqual(Set(live.map(\.slot)).count, live.count)
    }

    func testRetireAllMakesNothingLiveAndPruneClearsThem() {
        var bubbles: [FloatingBubble] = []
        let t = Date()
        BubbleField.spawn(3, into: &bubbles, capacity: 6, now: t)
        BubbleField.retireAll(&bubbles, now: t)
        XCTAssertTrue(bubbles.filter(\.isLive).isEmpty)
        BubbleField.prune(&bubbles, now: t.addingTimeInterval(2))
        XCTAssertTrue(bubbles.isEmpty)
    }

    func testPoppedBubbleIsNotLive() {
        var bubbles: [FloatingBubble] = []
        BubbleField.spawn(1, into: &bubbles, capacity: 3)
        bubbles[0].poppedAt = .now
        XCTAssertFalse(bubbles[0].isLive)
    }

    func testZeroCapacityDoesNotCrash() {
        var bubbles: [FloatingBubble] = []
        BubbleField.spawn(2, into: &bubbles, capacity: 0)
        XCTAssertTrue(bubbles.filter(\.isLive).isEmpty)
    }
}

final class ThemeTests: XCTestCase {
    func testSelectingPersistsAndUpdatesInk() {
        let original = Theme.current
        defer { Theme.select(original) }
        for theme in Theme.allCases {
            Theme.select(theme)
            XCTAssertEqual(Theme.current, theme)
            XCTAssertEqual(UserDefaults.standard.string(forKey: Theme.storageKey), theme.rawValue)
        }
    }

    func testThemesLookDifferent() {
        let papers = Theme.allCases.map { "\($0.palette.paper)" }
        XCTAssertEqual(Set(papers).count, Theme.allCases.count)
    }

    func testThereAreThreeThemes() { XCTAssertEqual(Theme.allCases.count, 3) }
}

@MainActor
final class SampleDataTests: XCTestCase {
    func testSeedingTwiceDoesNotDuplicate() throws {
        let container = try ModelContainer(
            for: Entry.self, StickerPlacement.self, TapePlacement.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let key = "debugSampleSeeded"
        let saved = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }
        UserDefaults.standard.removeObject(forKey: key)

        SampleData.seedIfNeeded(container.mainContext)
        let first = try container.mainContext.fetchCount(FetchDescriptor<Entry>())
        UserDefaults.standard.removeObject(forKey: key)
        SampleData.seedIfNeeded(container.mainContext)
        let second = try container.mainContext.fetchCount(FetchDescriptor<Entry>())
        XCTAssertGreaterThan(first, 0)
        XCTAssertEqual(first, second, "Seeding must only run on an empty diary")
        for entry in try container.mainContext.fetch(FetchDescriptor<Entry>()) { PhotoStore.delete(entry.photoFileName) }
    }
}
