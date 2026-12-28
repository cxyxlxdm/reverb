import XCTest
@testable import Reverb

final class ResumeContextTests: XCTestCase {
    func testAlignmentAndPrivateSources() {
        var ep = Episode(id: "a", title: "a", description: "", audioUrl: "https://audio.example/a", artworkUrl: "", podcastTitle: "b", feedUrl: "https://feed.example/rss")
        let version = ResumeContext.version(ep)
        XCTAssertTrue(ResumeContext.permits(ep) { _ in false })
        XCTAssertFalse(ResumeContext.permits(ep) { $0 == ep.feedUrl })
        ep.audioUrl += "2"
        XCTAssertNotEqual(version, ResumeContext.version(ep))
        ep.feedUrl += "?token=test"
        XCTAssertFalse(ResumeContext.permits(ep) { _ in false })
    }
    func testNoFutureOrStaleText() {
        let lines = [
            TranscribedSegment(text: "很早。船到", startMs: 0, endMs: 3000),
            TranscribedSegment(text: "岸了。", startMs: 3000, endMs: 4200),
            TranscribedSegment(text: "未完", startMs: 4200, endMs: 5500),
            TranscribedSegment(text: "的话。", startMs: 5500, endMs: 8000)
        ]
        XCTAssertNil(ResumeContext.sentence(lines, at: 2000))
        XCTAssertEqual(ResumeContext.sentence(lines, at: 4200), "船到岸了。")
        XCTAssertEqual(ResumeContext.sentence(lines, at: 6700), "船到岸了。")
        XCTAssertNil(ResumeContext.sentence(lines, at: 70000))
    }
}
