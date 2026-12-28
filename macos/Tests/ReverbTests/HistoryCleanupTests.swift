import XCTest
@testable import Reverb

final class HistoryCleanupTests: XCTestCase {
    private func episode(_ id: String) -> Episode {
        Episode(id: id, title: "隐私标题", description: "", audioUrl: "https://example.invalid/",
                artworkUrl: "", podcastTitle: "")
    }

    @MainActor func testMigrationAndOnlyFinished() throws {
        let store = HistoryStore(inMemory: true)
        let rows = (1...4).map { i in
            HistoryEntry(episode: episode("id\(i)"), positionMs: i * 1000,
                         durationMs: 60000, updatedAt: 123, played: i == 4)
        }
        store.mergeForRestore(rows)
        store.clear(onlyPlayed: true)
        XCTAssertEqual(store.history.count, 3)
        store.clear(keepPositions: true)
        XCTAssertTrue(store.history.isEmpty)
        XCTAssertEqual(store.unfinishedCount, 3)
        let data = try JSONEncoder().encode(store.resumePoints)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("隐私标题"))
        let other = HistoryStore(inMemory: true)
        other.mergeForRestore([], points: try JSONDecoder().decode([String: ResumePoint].self, from: data))
        other.mergeForRestore(Array(rows.prefix(3)))
        XCTAssertTrue(other.history.isEmpty)
        for i in 1...3 {
            let id = "id\(i)"
            other.record(episode(id), at: 456)
            XCTAssertEqual(other.positionFor(id), i * 1000)
        }
        XCTAssertTrue(other.resumePoints.isEmpty)
    }

    @MainActor func testAndroidWireFormatAndRemoval() {
        XCTAssertEqual(ResumePoint.key("abc"), "ba7816bf8f01cfea")
        let json = #"{"version":1,"history":[],"resumePoints":{"ba7816bf8f01cfea":{"positionMs":17000,"durationMs":60000,"updatedAtMs":1800000000000}}}"#
        XCTAssertTrue(BackupManager.sectionsIn(json).contains(.history))
        let store = HistoryStore(inMemory: true)
        let point = ResumePoint(positionMs: 17000, durationMs: 60000, updatedAtMs: 1800000000000)
        store.mergeForRestore([], points: [ResumePoint.key("abc"): point])
        store.updatePosition("abc", positionMs: 18000, durationMs: 60000)
        XCTAssertEqual(store.positionFor("abc"), 18000)
        XCTAssertTrue(store.history.isEmpty)
        store.clear(keepPositions: false)
        store.updatePosition("abc", positionMs: 21000, durationMs: 60000)
        XCTAssertEqual(store.positionFor("abc"), 0)
    }
}
