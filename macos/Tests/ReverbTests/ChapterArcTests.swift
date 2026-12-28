import XCTest
@testable import Reverb

final class ChapterArcTests: XCTestCase {
    func testChapterProgressDoesNotReplaceEpisodeProgress() throws {
        let times = [0, 600000, 1200000, 1800000, 2100000, 2400000, 2700000, 3000000]
        let part = try XCTUnwrap(ChapterProgress.at(1560000, duration: 3400000, starts: times))
        XCTAssertEqual(part.index, 2)
        XCTAssertEqual(part.fraction, 0.6, accuracy: 0.0001)
        XCTAssertEqual(part.remaining, 240000)
        XCTAssertEqual(ChapterProgress.at(1800000, duration: 3400000, starts: times)?.index, 3)
        XCTAssertNil(ChapterProgress.at(3100000, duration: 0, starts: times))
        for invalid in [[], [1,1], [-1,10], [20,1], [0,120]] {
            XCTAssertNil(ChapterProgress.at(50, duration: 100, starts: invalid))
        }
    }
}
