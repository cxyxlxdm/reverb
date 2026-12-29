import SwiftUI
import XCTest
@testable import Reverb

final class DesktopNavigationTests: XCTestCase {
    private func channel(_ name: String) -> Podcast {
        Podcast(id: name, title: name, author: "", artworkUrl: "", feedUrl: "")
    }

    func testPlaylistReturnsToItsOwnListAcrossColumnChanges() {
        for parent: MusicDestination in [.cloud, .lists, .category("民谣")] {
            var nav = DesktopNavigation(home: .music)
            nav[.music].append(.music(parent))
            nav[.music].append(.music(.playlist(id: "42", title: "夜航")))
            XCTAssertEqual(nav.detail?.title, "夜航")
            nav.select(.library)
            XCTAssertNil(nav.detail)
            nav.select(.music)
            nav[.music].removeLast()
            XCTAssertEqual(nav.detail, .music(parent))
            nav.select(.music)
            XCTAssertNil(nav.detail)
        }
    }

    func testStatsUseLibraryStackAndStayOutOfOtherColumns() {
        var nav = DesktopNavigation(home: .library)
        nav[.library].append(.listenStats)
        XCTAssertEqual(nav.detail, .listenStats)
        nav.select(.discover)
        XCTAssertNil(nav.detail)
        nav.select(.library)
        XCTAssertEqual(nav[.library].popLast(), .listenStats)
        XCTAssertNil(nav.detail)
    }

    func testTwoWindowsReorderRemovalAndSceneChange() {
        var left = DesktopNavigation(home: .music)
        var right = DesktopNavigation(home: .inbox)
        right.open(channel("右窗"))
        left.open(channel("左窗"))
        var layout = NavScene(items: [.inbox, .music, .library], home: .library)
        layout.move(.music, to: 0)
        left.reconcile(layout, reset: false)
        right.reconcile(layout, reset: false)
        XCTAssertEqual(left.detail?.title, "左窗")
        XCTAssertEqual(right.detail?.title, "右窗")
        layout.remove(.inbox)
        left.reconcile(layout, reset: false)
        right.reconcile(layout, reset: false)
        XCTAssertEqual(left.current, .music)
        XCTAssertEqual(left.detail?.title, "左窗")
        XCTAssertEqual(right.current, .library)
        XCTAssertNil(right.detail)
        XCTAssertFalse(right.visited.contains(.inbox))
        left.reconcile(layout, reset: true)
        XCTAssertEqual(left.current, .library)
        XCTAssertNil(left.detail)
    }

    func testEmptyInboxOpensDiscoveryRootEvenWhenUnpinned() {
        var nav = DesktopNavigation(home: .library)
        nav.open(channel("音阁"))
        nav.select(.discover)
        nav.open(channel("发现详情"))
        nav.select(.inbox)
        nav.showDiscovery()
        XCTAssertEqual(nav.current, .discover)
        XCTAssertNil(nav.detail)
        XCTAssertEqual(nav[.library].last?.title, "音阁")

        var custom = DesktopNavigation(home: .inbox)
        custom.showDiscovery()
        XCTAssertEqual(custom.current, .discover)
        XCTAssertTrue(custom.visited.contains(.discover))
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
