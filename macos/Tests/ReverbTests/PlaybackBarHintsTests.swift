import XCTest
@testable import Reverb

final class PlaybackBarHintsTests: XCTestCase {
    func testPlaybackActionsAndSeparateQueues() {
        let ready = PlaybackBarHints(music: false, playing: false, failed: false, manualCount: 3, musicCount: 19)
        let playing = PlaybackBarHints(music: false, playing: true, failed: false, manualCount: 0, musicCount: 19)
        let retry = PlaybackBarHints(music: true, playing: true, failed: true, manualCount: 3, musicCount: 19)
        XCTAssertEqual(ready.action, NSLocalizedString("播放", comment: ""))
        XCTAssertEqual(playing.action, NSLocalizedString("暂停", comment: ""))
        XCTAssertEqual(retry.action, NSLocalizedString("重试播放", comment: ""))
        XCTAssertTrue(ready.queue.contains("3"))
        XCTAssertTrue(playing.queue.contains("0"))
        XCTAssertTrue(retry.queue.contains("19"))
        XCTAssertEqual(retry.next, NSLocalizedString("下一首", comment: ""))
        XCTAssertEqual(ready.next, NSLocalizedString("下一集", comment: ""))
        XCTAssertNotEqual(retry.previous, ready.previous)
    }
}
