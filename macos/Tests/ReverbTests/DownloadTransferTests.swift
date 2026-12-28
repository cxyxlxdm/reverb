import XCTest
@testable import Reverb

final class DownloadTransferTests: XCTestCase {
    func testNeverInventAPercentage() {
        let episode = Episode(id: "test", title: "test", description: "", audioUrl: "", artworkUrl: "", podcastTitle: "")
        var value = DownloadTransfer(episode: episode)
        XCTAssertNil(value.fraction)
        value.received = 8400000
        value.expected = NSURLSessionTransferSizeUnknown
        XCTAssertNil(value.fraction)
        value.expected = 16800000
        XCTAssertEqual(value.fraction, 0.5)
        value.expected = 1
        XCTAssertNil(value.fraction)
        value.expected = 8400000
        XCTAssertEqual(value.fraction, 1)
        value.failed = true
        XCTAssertNil(value.fraction)
    }
}
