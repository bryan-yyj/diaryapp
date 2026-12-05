import XCTest
@testable import PaperTrail

final class ShopShelfTests: XCTestCase {
    private let packs = StickerCatalog.released

    private func ids(_ filter: ShopFilter, _ search: String = "", owned: Set<String> = []) -> [String] {
        ShopShelf.packs(packs, filter: filter, search: search, owned: owned).map(\.id)
    }

    func testTabsSplitPacksByOwnership() {
        XCTAssertEqual(ids(.all), packs.map(\.id))
        XCTAssertEqual(ids(.yours), ["starter"])
        XCTAssertEqual(ids(.toGet), packs.filter { !$0.isFree }.map(\.id))
        XCTAssertEqual(ids(.yours, owned: [StickerCatalog.goose.productID!]), ["starter", "goose"])
    }

    func testSearchMatchesPackAndStickerNamesWithinTheTab() {
        XCTAssertEqual(ids(.all, "GOOSE"), ["goose"])
        XCTAssertEqual(ids(.all, " typewriter "), ["cozy-shops"])
        XCTAssertEqual(ids(.yours, "goose"), [])
        XCTAssertEqual(ids(.all, "zzzz"), [])
    }
}
