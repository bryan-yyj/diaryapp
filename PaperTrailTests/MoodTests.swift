import XCTest
@testable import PaperTrail

final class MoodTests: XCTestCase {
    func testDayFaceIsTheAverageWithHalvesRoundingHappier() {
        XCTAssertEqual(Mood.average([1, 5]), .okay)
        XCTAssertEqual(Mood.average([4, 5]), .happy)
        XCTAssertEqual(Mood.average([1, 1, 5]), .low)
        XCTAssertEqual(Mood.average([2]), .low)
    }

    func testSkippedAndUnknownValuesDoNotCount() {
        XCTAssertEqual(Mood.average([nil, 5, nil]), .happy)
        XCTAssertEqual(Mood.average([0, 9, 2]), .low)
        XCTAssertNil(Mood.average([nil, nil]))
        XCTAssertNil(Mood.average([]))
    }

    func testEachDayGetsItsOwnFaceLockedEntriesIncluded() {
        let monday = Date(timeIntervalSince1970: 1_800_000_000)
        let tuesday = monday.addingTimeInterval(86_400)
        let faces = Mood.byDay([
            Entry(note: "", photoFileName: nil, isLocked: true, mood: 5, createdAt: monday),
            Entry(note: "", photoFileName: nil, isLocked: false, createdAt: tuesday)
        ])
        XCTAssertEqual(faces[DayKey.make(monday)], .happy)
        XCTAssertNil(faces[DayKey.make(tuesday)])
    }

    func testDraftKeepsTheChosenFaceButAFaceAloneIsNotAPage() throws {
        let draft = EntryDraft(note: "words", mood: 2)
        let back = try JSONDecoder().decode(EntryDraft.self, from: JSONEncoder().encode(draft))
        XCTAssertEqual(back.mood, 2)
        XCTAssertTrue(EntryDraft(mood: 5).isEmpty)
    }
}
