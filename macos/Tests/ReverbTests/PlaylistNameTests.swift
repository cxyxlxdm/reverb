import XCTest
@testable import Reverb

final class PlaylistNameTests: XCTestCase {
    func testCountGraphemesAndKeepTheFullDraft() {
        let prefix = String(repeating: "👩🏽‍🎨", count: 79) + "e\u{301}"
        let valid = PlaylistName(prefix, existing: [])
        XCTAssertEqual(valid.count, 80)
        XCTAssertTrue(valid.canCreate)
        let first = PlaylistName(prefix + "春", existing: [prefix])
        let second = PlaylistName(prefix + "秋", existing: [prefix])
        XCTAssertEqual(first.remaining, -1)
        XCTAssertNotEqual(first.name, second.name)
        XCTAssertFalse(first.canCreate)
        XCTAssertFalse(first.duplicate)
        XCTAssertFalse(second.duplicate)
    }

    func testTrimBeforeMatchingButNeverCreateReservedPlaylist() {
        XCTAssertTrue(PlaylistName("  清晨 ", existing: ["清晨"]).duplicate)
        for name in ["  ", " * ", "清晨"] {
            XCTAssertFalse(PlaylistName(name, existing: ["清晨"]).canCreate)
        }
    }
}
