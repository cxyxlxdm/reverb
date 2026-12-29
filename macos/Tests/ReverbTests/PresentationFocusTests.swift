import AppKit
import XCTest
@testable import Reverb

@MainActor
final class PresentationFocusTests: XCTestCase {
    // 不显示真实窗口，避免单测影响桌面上正在编辑的内容。
    private final class Window: NSWindow {
        var active = true
        override var isKeyWindow: Bool { active }
    }
    private final class Control: NSView {
        override var acceptsFirstResponder: Bool { true }
    }

    private func sample(anchor: InitialFocusView? = nil) -> (Window, Control) {
        _ = NSApplication.shared
        let window = Window(contentRect: .init(x: 0, y: 0, width: 300, height: 200),
                            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let button = Control()
        window.contentView?.addSubview(button)
        window.contentView?.addSubview(anchor ?? InitialFocusView())
        XCTAssertTrue(window.makeFirstResponder(button))
        return (window, button)
    }

    private func nextTurn() async {
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
    }

    func testOnlyInitialAutomaticFocusIsReleased() async throws {
        try XCTSkipIf(NSWorkspace.shared.isVoiceOverEnabled || NSWorkspace.shared.isSwitchControlEnabled)
        let (window, button) = sample()
        defer { window.close() }
        await nextTurn()
        XCTAssertTrue(window.firstResponder is InitialFocusView)
        XCTAssertTrue(window.makeFirstResponder(button))
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        await nextTurn()
        XCTAssertTrue(window.firstResponder === button)
    }

    func testAnchorKeepsKeysInsidePresentationWithoutAddingATabStop() async throws {
        try XCTSkipIf(NSWorkspace.shared.isVoiceOverEnabled || NSWorkspace.shared.isSwitchControlEnabled)
        let anchor = InitialFocusView()
        let (window, _) = sample(anchor: anchor)
        defer { window.close() }
        await nextTurn()
        XCTAssertTrue(window.firstResponder === anchor)
        XCTAssertFalse(anchor.canBecomeKeyView)
    }

    func testReopeningReusedWindowResetsAutomaticFocus() async throws {
        try XCTSkipIf(NSWorkspace.shared.isVoiceOverEnabled || NSWorkspace.shared.isSwitchControlEnabled)
        let (window, button) = sample()
        defer { window.close() }
        await nextTurn()
        NotificationCenter.default.post(name: NSWindow.willCloseNotification, object: window)
        XCTAssertTrue(window.makeFirstResponder(button))
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        await nextTurn()
        XCTAssertTrue(window.firstResponder is InitialFocusView)
    }

    func testPreservesEditorAndInactiveWindow() async {
        let (background, button) = sample()
        background.active = false
        let (window, _) = sample()
        defer { background.close(); window.close() }
        let editor = NSTextView()
        window.contentView?.addSubview(editor)
        XCTAssertTrue(window.makeFirstResponder(editor))
        await nextTurn()
        XCTAssertTrue(background.firstResponder === button)
        XCTAssertTrue(window.firstResponder === editor)
    }
}
