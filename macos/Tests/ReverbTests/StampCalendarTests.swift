import XCTest
@testable import Reverb

final class StampCalendarTests: XCTestCase {
    func testMonthBoundaryAndLegacyDates() throws {
        func stamp(_ id: String, _ date: Double) -> Stamp {
            Stamp(episodeId: id, seal: "静", title: "a", podcastTitle: "b", createdAt: date)
        }
        let old = try JSONDecoder().decode(Stamp.self, from: Data(#"{"episodeId":"0","seal":"喜","title":"x"}"#.utf8))
        let dates = [old, stamp("a", 1709251200), stamp("a", 1709251201), stamp("b", 1709251201000), stamp("c", 1709251199)]
        let utc = StampCalendar(dates, zone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertEqual(utc.unknown.count, 1)
        XCTAssertEqual(utc.months[202403]?[1]?.count, 2)
        XCTAssertEqual(utc.months[202402]?[29]?.count, 1)
        XCTAssertEqual(utc.slots(202402).last, 29)
        XCTAssertEqual(utc.slots(202403).firstIndex(of: 1), 4)
        XCTAssertEqual(StampCalendar(dates, zone: TimeZone(secondsFromGMT: 28800)!).months.count, 1)
    }
}
