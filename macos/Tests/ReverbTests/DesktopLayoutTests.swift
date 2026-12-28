import SwiftUI
import XCTest
@testable import Reverb

final class DesktopLayoutTests: XCTestCase {
    func testContentBoundsAndToolbarBreakpoints() {
        XCTAssertEqual(DesktopLayout.minimum, CGSize(width: 760, height: 560))
        for (width, height, compact, short) in [
            (760, 560, true, true), (800, 600, true, true), (800, 800, true, false),
            (1024, 600, false, true), (1024, 700, false, false), (1440, 900, false, false)
        ] {
            let layout = DesktopLayout(size: CGSize(width: width, height: height))
            XCTAssertEqual(layout.compact, compact)
            XCTAssertEqual(layout.short, short)
            XCTAssertEqual(layout.artSize + layout.barPadding * 2 + 14, short ? 66 : 84)
        }
    }

    @MainActor func testWindowCanShrinkAroundScrollableContent() {
        let host = NSHostingView(rootView: DesktopFrame {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack {
                        ForEach(0..<80) { row in Text("Episode \(row)") }
                    }
                }
                Divider()
                Text("Playback").frame(height: 66)
            }
        })
        XCTAssertLessThanOrEqual(host.fittingSize.width, 760)
        XCTAssertLessThanOrEqual(host.fittingSize.height, 560)
        for (width, height) in [(760, 560), (800, 600), (1024, 700), (1440, 900)] {
            host.setFrameSize(CGSize(width: width, height: height))
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.bounds.size, CGSize(width: width, height: height))
        }
    }
}
