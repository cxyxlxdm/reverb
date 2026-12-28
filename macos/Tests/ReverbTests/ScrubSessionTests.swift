import SwiftUI
import XCTest
@testable import Reverb

final class ScrubSessionTests: XCTestCase {
    func testClickIgnoresJitterAndDragClampsBothEnds() {
        var drag = ScrubSession(origin: 0.4, x: 25, width: 100)
        drag.move(to: 27, width: 100)
        XCTAssertFalse(drag.dragging)
        XCTAssertEqual(drag.destination(duration: 120000), 30000)
        drag.move(to: 75, width: 100)
        XCTAssertTrue(drag.dragging)
        XCTAssertEqual(drag.origin, 0.4)
        XCTAssertEqual(drag.destination(duration: 120000), 90000)
        drag.move(to: 140, width: 100)
        XCTAssertEqual(drag.destination(duration: 120000), 120000)
        drag.move(to: -20, width: 100)
        XCTAssertEqual(drag.destination(duration: 120000), 0)
        XCTAssertNil(drag.destination(duration: 0))
    }

    func testEscapeIgnoresFurtherMotionAndMouseUp() {
        var drag = ScrubSession(origin: 0.4, x: 25, width: 100)
        drag.move(to: 85, width: 100)
        drag.cancel()
        drag.move(to: 90, width: 100)
        XCTAssertEqual(drag.preview, 0.4)
        XCTAssertNil(drag.destination(duration: 120000))
        XCTAssertEqual(ScrubSession.fraction(40, 0), 0)
    }
}
