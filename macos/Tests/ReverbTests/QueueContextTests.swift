import XCTest
@testable import Reverb

final class QueueContextTests: XCTestCase {
    private func episode(_ id: String) -> Episode {
        Episode(id: id, title: id, description: "", audioUrl: id, artworkUrl: "", podcastTitle: "")
    }

    func testOnlyAnnouncePredictableManualSkip() {
        let source = ["A", "B"].map(episode)
        let c = QueueContext(episodes: source, index: 0)
        XCTAssertEqual(c.predictableNext(manual: nil, random: false)?.title, "B")
        XCTAssertNil(c.predictableNext(manual: nil, random: true))
        XCTAssertEqual(c.predictableNext(manual: episode("X"), random: true)?.title, "X")
        XCTAssertNil(QueueContext(episodes: source, index: 1).predictableNext(manual: nil, random: false))
        XCTAssertNil(QueueContext(episodes: [], index: 0).predictableNext(manual: nil, random: false))
    }

    func testPreviewAndActualOrderAgreeWhenAnEpisodeIsAlsoQueued() {
        let source = ["A", "B", "C"].map(episode)
        let context = QueueContext(episodes: source, index: 0)
        let manual = [episode("X"), episode("B")]
        let played = manual.reduce(context) { $0.inserting($1) }
        XCTAssertEqual(context.following(manual)?.id, "C")
        XCTAssertEqual(played.episodes[played.index + 1], context.following(manual))
        XCTAssertEqual(played.episodes.map(\.id), ["A", "X", "B", "C"])
        XCTAssertNil(context.following(source))
    }

    func testShuffleKeepsPlayedEpisodesBehindCursor() {
        let source = ["A", "B", "C"].map(episode)
        let played = QueueContext(episodes: source, index: 0, shuffle: [2, 0, 1], cursor: 1).inserting(episode("X"))
        XCTAssertEqual(played.shuffle.map { played.episodes[$0].id }, ["C", "A", "X", "B"])
        XCTAssertEqual(played.cursor, 2)
        XCTAssertNil(played.inserting(episode("B")).following([]))
    }
}
