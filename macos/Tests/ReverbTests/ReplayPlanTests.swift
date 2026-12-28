import XCTest
@testable import Reverb

final class ReplayPlanTests: XCTestCase {
    func testClampsAndInvalidMarkers() {
        XCTAssertEqual(ReplayPlan.window(1000, seconds: 25), 0..<21000)
        XCTAssertEqual(ReplayPlan.window(22000, seconds: 25), 12000..<25000)
        XCTAssertEqual(ReplayPlan.window(21000, seconds: 0), 11000..<41000)
        XCTAssertNil(ReplayPlan.window(26000, seconds: 25))
        XCTAssertNil(ReplayPlan.window(-1, seconds: 25))
    }

    func testOrderSurvivesMissingNote() {
        let notes = ["a", "b", "c"].map { id in
            EpisodeNote(noteId: id, episode: Episode(id: id, title: id, description: "", audioUrl: "file:///test",
                artworkUrl: "", podcastTitle: id), positionMs: 5000, text: id, createdAt: 0)
        }
        XCTAssertEqual(ReplayPlan.ordered(["c","gone","a"], notes: notes), [notes[2],notes[0]])
        XCTAssertTrue(ReplayPlan.ordered([], notes: notes).isEmpty)
    }
}
