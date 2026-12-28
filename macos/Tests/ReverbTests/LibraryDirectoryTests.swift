import SwiftUI
import XCTest
@testable import Reverb

final class LibraryDirectoryTests: XCTestCase {
    @MainActor func testBothModesHaveTheSameVisibleDestinations() {
        for compact in [false,true] {
            for collapsed in [false,true] {
                for radio in [false,true] {
                    let directory = LibraryView.Directory(compact: compact, collapsed: collapsed, radioEnabled: radio)
                    XCTAssertEqual(directory.sidebar, !compact && !collapsed)
                    XCTAssertEqual(directory.sections.contains(.radio), radio)
                    XCTAssertEqual(directory.sections.count, radio ? 9 : 8)
                    XCTAssertEqual(directory.sections.first, .subscriptions)
                }
            }
        }
    }

    @MainActor func testAllLabelsFitWithIconAndDisclosureSpace() throws {
        let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Localization")
        for lang in ["zh-Hans", "zh-Hant", "en", "fr", "es"] {
            let file = resources.appendingPathComponent("\(lang).lproj/Localizable.strings")
            let table = lang == "zh-Hans" ? [:] : try XCTUnwrap(NSDictionary(contentsOf: file) as? [String: String])
            for item in LibraryView.Section.allCases {
                let key = item.rawValue
                let label = lang == "zh-Hans" ? key : try XCTUnwrap(table[key], "\(lang) / \(key)")
                let width = (label as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 14)]).width
                XCTAssertLessThan(width + 72, LibraryView.Directory.width, label)
            }
        }
    }
}
