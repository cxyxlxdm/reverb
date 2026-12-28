import AppKit
import SwiftUI
import XCTest
@testable import Reverb

final class ThemeContrastTests: XCTestCase {
    func testCeladonResolvesPerAppearanceAndKeepsWhiteButtonLabelsReadable() throws {
        let ink = NSColor(Theme.accent(0))
        let fill = NSColor(Theme.buttonFill(Theme.accent(0)))
        for dark in [false, true] {
            let appearance = try XCTUnwrap(NSAppearance(named: dark ? .darkAqua : .aqua))
            appearance.performAsCurrentDrawingAppearance {
                guard let text = ink.usingColorSpace(.sRGB), let button = fill.usingColorSpace(.sRGB) else {
                    return XCTFail("Unable to resolve theme in sRGB")
                }
                let rgb = [text.redComponent, text.greenComponent, text.blueComponent]
                XCTAssertEqual(rgb.map { Int(($0 * 255).rounded()) }, dark ? [127,209,192] : [36,105,94])
                let surface = dark ? NSColor(srgbRed: 0.18, green: 0.18, blue: 0.18, alpha: 1) : .white
                XCTAssertGreaterThanOrEqual(contrast(text, surface), 4.5)
                XCTAssertGreaterThanOrEqual(contrast(button, .white), 4.5)
            }
        }
    }

    private func contrast(_ a: NSColor, _ b: NSColor) -> CGFloat {
        func luminance(_ color: NSColor) -> CGFloat {
            let c = color.usingColorSpace(.sRGB)!
            let rgb = [c.redComponent, c.greenComponent, c.blueComponent].map {
                $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2] + 0.05
        }
        let x = luminance(a), y = luminance(b)
        return max(x, y) / min(x, y)
    }
}
