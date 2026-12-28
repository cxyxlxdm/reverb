import XCTest
@testable import Reverb

final class LanSyncDeltaTests: XCTestCase {
    func testUnsubscribeOnlyIsOneRemoval() {
        let podcast = Podcast(id: "feed", title: "节目", author: "", artworkUrl: "", feedUrl: "https://example.org/rss")
        let changes = LanSyncDelta.compare([podcast], [], key: \.id)
        XCTAssertEqual(changes, LanSyncDelta(removed: 1))
        var rows = Dictionary(uniqueKeysWithValues: LanSyncCategory.allCases.map { ($0, LanSyncDelta()) })
        rows[.subscriptions] = changes
        XCTAssertEqual(LanSyncResult(peerName: "test", changes: rows).totals, LanSyncDelta(removed: 1))
    }

    func testSameCountCanIncludeThreeKindsOfChange() {
        let delta = LanSyncDelta.compare(["a": 1, "b": 2, "c": 3], ["b": 10, "c": 3, "d": 4])
        XCTAssertEqual(delta, LanSyncDelta(added: 1, updated: 1, removed: 1))
        XCTAssertEqual(LanSyncDelta.compare(["a", "b"], ["b", "a"], key: { $0 }), LanSyncDelta())
    }

    func testAmbiguousAndMissingCountsAreUnknown() {
        XCTAssertNil(LanSyncDelta.compare(["a", "a"], ["a"], key: { $0 }))
        XCTAssertNil(LanSyncResult(peerName: "test", changes: [:]).totals)
    }
}
