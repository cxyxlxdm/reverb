import XCTest
@testable import Reverb

final class NightTimerTests: XCTestCase {
    @MainActor func testBackgroundDelayExtendAndStop() {
        let player = PlayerController()
        player.setSleepTimer(minutes: 15)
        let start = ContinuousClock.now
        player.refreshSleep(at: start.advanced(by: .seconds(123)))
        XCTAssertEqual(player.sleepRemainingMs, 777000)
        player.extendSleep(at: start.advanced(by: .seconds(123)))
        XCTAssertEqual(player.sleepRemainingMs, 1077000)
        player.refreshSleep(at: start.advanced(by: .seconds(1201)))
        XCTAssertEqual(player.sleepRemainingMs, 0)
        player.extendSleep()
        XCTAssertEqual(player.sleepRemainingMs, 0)
        player.setSleepEndOfEpisode()
        player.extendSleep()
        XCTAssertTrue(player.sleepEndOfEpisode)
        XCTAssertEqual(player.sleepRemainingMs, 0)
        player.cancelSleep()
    }
}
