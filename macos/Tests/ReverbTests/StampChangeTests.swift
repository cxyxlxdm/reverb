import XCTest
@testable import Reverb

final class StampChangeTests: XCTestCase {
    func testUndoPreservesTimeAndOrderWithoutOverwritingLaterChanges() {
        let previous = Stamp(episodeId: "a", seal: "思", title: "", podcastTitle: "", createdAt: 1)
        let other = Stamp(episodeId: "b", seal: "喜", title: "", podcastTitle: "", createdAt: 2)
        let saved = Stamp(episodeId: "a", seal: "暖", title: "", podcastTitle: "", createdAt: 3)
        let change = StampStore.Change(saved: saved, previous: previous, index: 1)
        XCTAssertEqual(change.restored(in: [saved, other]), [other, previous])
        XCTAssertNil(change.restored(in: [other]))
        XCTAssertNil(change.restored(in: [previous, other]))
        let first = StampStore.Change(saved: saved, previous: nil, index: 0)
        XCTAssertEqual(first.restored(in: [saved, other]), [other])
    }
}
