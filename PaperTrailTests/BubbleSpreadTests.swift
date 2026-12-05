import XCTest
@testable import PaperTrail

final class BubbleSpreadTests: XCTestCase {
    private func item(_ x: CGFloat, _ y: CGFloat, w: CGFloat = 180, h: CGFloat = 80) -> BubbleSpread.Item {
        BubbleSpread.Item(id: UUID(), center: CGPoint(x: x, y: y), size: CGSize(width: w, height: h), settled: true)
    }

    private func overlaps(_ a: BubbleSpread.Item, _ b: BubbleSpread.Item) -> Bool {
        let ra = CGRect(x: a.center.x - a.size.width / 2, y: a.center.y - a.size.height / 2,
                        width: a.size.width, height: a.size.height)
        let rb = CGRect(x: b.center.x - b.size.width / 2, y: b.center.y - b.size.height / 2,
                        width: b.size.width, height: b.size.height)
        return ra.intersects(rb)
    }

    func testBubblesOnTopOfEachOtherMoveApart() {
        let region = CGRect(x: 0, y: 400, width: 390, height: 300)
        var items = [item(195, 520), item(200, 530), item(190, 540)]
        BubbleSpread.separate(&items, region: region, width: 390)
        for i in items.indices { for j in items.indices where j > i {
            XCTAssertFalse(overlaps(items[i], items[j]), "bubbles \(i) and \(j) overlap")
        } }
        for item in items {
            XCTAssertGreaterThanOrEqual(item.center.y - item.size.height / 2, region.minY - 0.5)
            XCTAssertLessThanOrEqual(item.center.y + item.size.height / 2, region.maxY + 0.5)
        }
    }

    func testTwoNarrowBubblesSitSideBySideInAShortBand() {
        let region = CGRect(x: 0, y: 600, width: 390, height: 90)
        var items = [item(180, 645), item(210, 645)]
        BubbleSpread.separate(&items, region: region, width: 390)
        XCTAssertFalse(overlaps(items[0], items[1]))
        XCTAssertEqual(items[0].center.y, items[1].center.y, accuracy: 1)
    }

    func testBubblesAlreadyApartStayPut() {
        let region = CGRect(x: 0, y: 400, width: 390, height: 300)
        var items = [item(100, 450), item(290, 600)]
        let before = items.map(\.center)
        BubbleSpread.separate(&items, region: region, width: 390)
        XCTAssertEqual(items.map(\.center), before)
    }
}
