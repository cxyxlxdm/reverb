import XCTest
@testable import Reverb

final class TimeBudgetTests: XCTestCase {
    func testBudgetSpeedAndExclusions() {
        var ep = Episode(id: "e", title: "a", description: "", audioUrl: "x", artworkUrl: "", podcastTitle: "")
        func result(_ length: Int, _ speed: Double = 1.25, _ played: Bool = false) -> Int? {
            TimeBudgetResult.estimate(ep, durationMs: length, positionMs: 50000, played: played, rate: speed, budget: 18)?.minutes
        }
        XCTAssertEqual(result(1400000), 18)
        XCTAssertNil(result(1401000))
        XCTAssertNil(result(1400001))
        XCTAssertNil(result(1400000, 1))
        XCTAssertNil(result(0))
        XCTAssertNil(result(90000, 1, true))
        XCTAssertEqual(result(50001), 1)
        ep.isLive = true
        XCTAssertNil(result(90000))
    }
}
