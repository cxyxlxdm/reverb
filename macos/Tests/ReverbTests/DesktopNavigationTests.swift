import SwiftUI
import XCTest
@testable import Reverb

final class DesktopNavigationTests: XCTestCase {
    private func channel(_ name: String) -> Podcast {
        Podcast(id: name, title: name, author: "", artworkUrl: "", feedUrl: "")
    }

    func testIndependentDestinationsAndReselect() {
        var nav = DesktopNavigation()
        XCTAssertEqual(nav.visited, [.discover])
        nav.open(channel("山海来信"))
        nav.open(channel("渡口"))
        nav.select(.library)
        XCTAssertNil(nav.detail)
        nav.open(channel("音阁订阅"))
        nav.select(.inbox)
        XCTAssertNil(nav.detail)
        nav.select(.discover)
        XCTAssertEqual(nav.detail?.title, "渡口")
        nav[.discover].removeLast()
        XCTAssertEqual(nav.detail?.title, "山海来信")
        nav.select(.discover)
        XCTAssertNil(nav.detail)
        nav.select(.library)
        XCTAssertEqual(nav.detail?.title, "音阁订阅")
        XCTAssertEqual(nav.visited, [.discover, .inbox, .library])
    }

    @MainActor func testSegmentActionHandlesReselectionAndIgnoresInvalidIndex() {
        var selected: [DesktopNavigation.Section] = []
        let coordinator = DesktopSectionPicker.Coordinator { selected.append($0) }
        let control = NSSegmentedControl(labels: ["发现", "追更", "音阁"], trackingMode: .selectOne,
                                         target: coordinator, action: nil)
        for index in [0, 2, 2, 1, -1] {
            control.selectedSegment = index
            coordinator.changed(control)
        }
        XCTAssertEqual(selected, [.discover, .library, .library, .inbox])
    }
}
