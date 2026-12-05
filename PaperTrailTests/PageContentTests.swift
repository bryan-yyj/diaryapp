import XCTest
@testable import PaperTrail

final class PageContentTests: XCTestCase {
    func testPictureAfterTypingGoesBetweenTheText() {
        var page = PageContent(lead: "Went out.\n")
        let id = page.insertPhoto()
        XCTAssertEqual(page.lead, "Went out.")
        XCTAssertEqual(page.blocks.map(\.id), [id])
        XCTAssertEqual(page.blocks[0].text, "")
    }

    func testPictureAtTheCursorSplitsTheWriting() {
        var page = PageContent(lead: "before\nafter")
        page.insertPhoto(at: .init(block: nil, offset: 6))
        XCTAssertEqual(page.lead, "before")
        XCTAssertEqual(page.blocks[0].text, "after")
    }

    func testSeveralPicturesKeepTheirOrder() {
        var page = PageContent(lead: "one")
        let first = page.insertPhoto()
        page.blocks[0].text = "two three"
        let second = page.insertPhoto(at: .init(block: first, offset: 3))
        XCTAssertEqual(page.blocks.map(\.id), [first, second])
        XCTAssertEqual(page.blocks.map(\.text), ["two", " three"])
        // With no cursor, the next one goes after everything.
        let third = page.insertPhoto()
        XCTAssertEqual(page.blocks.last?.id, third)
    }

    func testCursorBetweenEmojiAndStaleCursorAreSafe() {
        var page = PageContent(lead: "hi 🙂")
        page.insertPhoto(at: .init(block: nil, offset: 999))
        XCTAssertEqual(page.lead, "hi 🙂")
        page.insertPhoto(at: .init(block: UUID(), offset: 0))
        XCTAssertEqual(page.blocks.count, 2)
        XCTAssertEqual(page.lead, "hi 🙂")
    }

    func testRemovingAPictureJoinsTheWriting() {
        var page = PageContent(lead: "a")
        let id = page.insertPhoto()
        page.blocks[0].text = "b"
        page.removePhoto(id)
        XCTAssertEqual(page, PageContent(lead: "a\nb"))
    }

    func testWritingForARemovedPictureIsIgnored() {
        var page = PageContent(lead: "a")
        let id = page.insertPhoto()
        page.removePhoto(id)
        page.setText("late", under: id)
        XCTAssertEqual(page, PageContent(lead: "a"))
    }

    func testCornerDragsResizeWithinLimits() {
        // Bottom-right corner pulled in by a quarter of the width from each side: half size.
        XCTAssertEqual(PictureSize.dragged(from: 1, dx: -80, dy: 0, right: true, bottom: true,
                                           fullWidth: 320, fullHeight: 240), 0.5, accuracy: 0.001)
        // The opposite corner mirrors it, and outward grows again.
        XCTAssertEqual(PictureSize.dragged(from: 0.5, dx: -40, dy: 0, right: false, bottom: false,
                                           fullWidth: 320, fullHeight: 240), 0.75, accuracy: 0.001)
        XCTAssertEqual(PictureSize.dragged(from: 0.5, dx: 0, dy: 999, right: true, bottom: true,
                                           fullWidth: 320, fullHeight: 240), 1)
        XCTAssertEqual(PictureSize.dragged(from: 0.5, dx: -999, dy: 0, right: true, bottom: true,
                                           fullWidth: 320, fullHeight: 240), 0.4)
    }

    func testSizeIsKeptWithThePicture() {
        var page = PageContent(lead: "a")
        let id = page.insertPhoto()
        page.resize(id, to: 0.6)
        XCTAssertEqual(Entry(content: page, isLocked: false).page.blocks[0].size, 0.6)
        page.resize(id, to: 5)
        XCTAssertNil(page.blocks[0].scale)
        XCTAssertEqual(page.blocks[0].size, 1)
    }

    func testEntryKeepsTheOrderAndAllItsPhotos() {
        let content = PageContent(lead: "top", blocks: [PageBlock(photo: "p1", text: "middle"),
                                                        PageBlock(photo: "p2", text: "end")])
        let entry = Entry(content: content, isLocked: false)
        XCTAssertEqual(entry.page, content)
        XCTAssertEqual(entry.note, "top\nmiddle\nend")
        XCTAssertEqual(entry.photoFileName, "p1")
        XCTAssertEqual(entry.photoNames, ["p1", "p2"])
    }

    func testOlderEntryStillShowsPhotoAboveNote() {
        let entry = Entry(note: "words", photoFileName: "old", isLocked: false)
        XCTAssertEqual(entry.page.lead, "")
        XCTAssertEqual(entry.page.blocks.map(\.photo), ["old"])
        XCTAssertEqual(entry.page.blocks.map(\.text), ["words"])
    }

    func testDraftKeepsEveryPictureAndClearsThemAll() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { _ in }
        let blocks = [PageBlock(text: "x"), PageBlock(text: "y")]
        blocks.forEach { DraftStore.savePhoto(image, id: $0.id, in: dir) }
        DraftStore.save(EntryDraft(note: "top", hasPhoto: true, blocks: blocks), in: dir)
        XCTAssertEqual(DraftStore.load(in: dir)?.blocks, blocks)
        XCTAssertNotNil(DraftStore.loadPhoto(id: blocks[1].id, in: dir))
        DraftStore.clear(in: dir)
        XCTAssertNil(DraftStore.loadPhoto(id: blocks[0].id, in: dir))
        XCTAssertNil(DraftStore.loadPhoto(id: blocks[1].id, in: dir))
    }
}
