import SwiftUI
import XCTest
@testable import Reverb

final class LibraryReadingTests: XCTestCase {
    func testIndependentFiltersAndAccountChange() {
        let memory = LibraryReading()
        memory.anchors[.history(.month)] = "ep34"
        memory.musicFilter = "history"
        XCTAssertEqual(memory.videoSection(account: "user"), 0)
        memory.videoTab = 1
        memory.anchors[.following] = "user2"
        XCTAssertEqual(memory.videoSection(account: "user"), 1)
        XCTAssertEqual(memory.videoSection(account: nil), 0)
        XCTAssertNil(memory.anchors[.following])
        XCTAssertEqual(memory.anchors[.history(.month)], "ep34")
        XCTAssertEqual(memory.musicFilter, "history")
        XCTAssertNil(memory.anchors[.section(.downloads)])
        XCTAssertTrue(LibraryReading().anchors.isEmpty)
    }

    func testMonthRespectsLocalCalendar() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 8 * 3600))
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: 2, day: 29)))
        let month = try XCTUnwrap(LibraryHistoryRange.month.interval(at: date, calendar: calendar))
        XCTAssertEqual(month.duration, 29 * 86400)
        XCTAssertEqual(calendar.component(.day, from: month.start), 1)
        XCTAssertEqual(calendar.component(.hour, from: month.start), 0)
        XCTAssertNil(LibraryHistoryRange.all.interval(at: date))
    }

    private struct TestPage: View {
        let section: LibraryView.Section
        let rows: [String]
        @StateObject private var selection = EpisodeSelection()
        @State private var pendingDelete = false
        var appeared: (Bool, Set<String>) -> Void
        var body: some View {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows, id: \.self) { id in
                        Text(id).frame(height: 50).libraryRow(id)
                    }
                }
            }
            .libraryList(section == .history ? .history(.month) : .section(section))
            .onAppear {
                appeared(pendingDelete, selection.picked)
                pendingDelete = true
                selection.picked.insert("40")
            }
        }
    }

    @MainActor func testReturnAfterNewEpisode() throws {
        let reading = LibraryReading()
        let ids = (0..<100).map(String.init)
        var appearances = 0
        func page(_ section: LibraryView.Section, _ rows: [String]) -> some View {
            TestPage(section: section, rows: rows) { pending, picked in
                appearances += 1
                XCTAssertFalse(pending)
                XCTAssertTrue(picked.isEmpty)
            }.environment(\.libraryReading, reading).id(section)
        }
        let host = NSHostingView(rootView: page(.history, ids))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 400, height: 300),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        func scrollView(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.compactMap(scrollView).first
        }
        func layout() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        }
        layout()
        let scroll = try XCTUnwrap(scrollView(host))
        scroll.contentView.scroll(to: NSPoint(x: 0, y: 2000))
        scroll.reflectScrolledClipView(scroll.contentView)
        layout()
        host.rootView = page(.downloads, ids)
        layout()
        XCTAssertEqual(reading.anchors[.history(.month)], "40")
        XCTAssertEqual(try XCTUnwrap(scrollView(host)).contentView.bounds.minY, 0, accuracy: 1)
        host.rootView = page(.history, ["new"] + ids)
        layout()
        XCTAssertEqual(appearances, 3)
        XCTAssertEqual(try XCTUnwrap(scrollView(host)).contentView.bounds.minY, 2050, accuracy: 1)
    }
}
