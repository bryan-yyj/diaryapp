import XCTest
@testable import PaperTrail

final class CameraLensTests: XCTestCase {
    func testThreeLensPhoneShowsHalfOneAndItsZoomLens() {
        // Ultra-wide, main, 5× telephoto: the main lens starts at factor 2, the zoom lens at 10.
        let stops = CameraLenses.stops(switchOvers: [2, 10], hasUltraWide: true)
        XCTAssertEqual(stops.map(\.display), [0.5, 1, 5])
        XCTAssertEqual(stops.map(\.factor), [1, 2, 10])
        XCTAssertEqual(CameraLenses.wideFactor(switchOvers: [2, 10], hasUltraWide: true), 2)
        XCTAssertEqual(CameraLenses.maxDisplay(stops: stops, hasTele: true, front: false), 25)
    }

    func testPhoneWithoutZoomLensGetsATwoTimesStop() {
        let dualWide = CameraLenses.stops(switchOvers: [2], hasUltraWide: true)
        XCTAssertEqual(dualWide.map(\.display), [0.5, 1, 2])
        XCTAssertEqual(dualWide.map(\.factor), [1, 2, 4])

        let single = CameraLenses.stops(switchOvers: [], hasUltraWide: false)
        XCTAssertEqual(single.map(\.display), [1, 2])
        XCTAssertEqual(CameraLenses.maxDisplay(stops: single, hasTele: false, front: true), 5)
        XCTAssertEqual(CameraLenses.maxDisplay(stops: single, hasTele: false, front: false), 10)
    }

    func testWideAndTelephotoPhoneStartsAtOne() {
        let stops = CameraLenses.stops(switchOvers: [2], hasUltraWide: false)
        XCTAssertEqual(stops.map(\.display), [1, 2])
        XCTAssertEqual(stops.map(\.factor), [1, 2])
    }

    func testZoomReadsLikeACamera() {
        XCTAssertEqual(CameraLenses.label(1), "1×")
        XCTAssertEqual(CameraLenses.label(2.0), "2×")
        XCTAssertEqual(CameraLenses.label(1.44), "1.4×")
        XCTAssertEqual(CameraLenses.label(0.5, times: false), "0.5")
        XCTAssertEqual(CameraLenses.label(3, times: false), "3")
        XCTAssertEqual(CameraLenses.label(12.9), "13×")
    }
}
