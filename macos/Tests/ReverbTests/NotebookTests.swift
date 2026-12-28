import XCTest
import SwiftUI
@testable import Reverb

final class NotebookTests: XCTestCase {
    private func episode(_ id: String) -> Episode {
        Episode(id: id, title: "渡口", description: "整集介绍", audioUrl: "https://private.example/" + id,
                artworkUrl: "", podcastTitle: "山海来信")
    }

    @MainActor func testDraftIsolationAndAnchor() {
        let book = NotebookDrafts()
        let a = episode("a"), b = episode("b")
        book.anchor(a, at: 728000)
        book.write(a, text: "A B", at: 730000)
        book.write(b, text: "另一集", at: 22000)
        XCTAssertEqual(book.draft(for: a)?.text, "A B")
        XCTAssertEqual(book.draft(for: a)?.position, 728000)
        book.anchor(a, at: 760000)
        XCTAssertEqual(book.draft(for: a)?.text, "A B")
        book.clear(a)
        XCTAssertNil(book.draft(for: a))
        XCTAssertEqual(book.draft(for: b)?.position, 22000)
    }

    func testMarkdownSelectsOnlyExplicitRows() throws {
        let a = episode("a"), b = episode("b")
        let notes = [
            EpisodeNote(noteId: "1", episode: a, positionMs: 728000, text: "我的笔记", createdAt: 1),
            EpisodeNote(noteId: "2", episode: a, positionMs: 1000, text: "未选", createdAt: 2),
            EpisodeNote(noteId: "3", episode: b, positionMs: 2000, text: "其他单集", createdAt: 3)
        ]
        XCTAssertNil(NotebookExport.markdown(a, notes: notes, selected: []))
        let text = try XCTUnwrap(NotebookExport.markdown(a, notes: notes, selected: ["1","3"]))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".md")
        defer { try? FileManager.default.removeItem(at: url) }
        try text.write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "# 渡口\n\n山海来信\n\n## 12:08\n\n    我的笔记\n")
    }

    @MainActor func testNarrowPanelAndSpaceInEditor() throws {
        let a = episode("a")
        let book = NotebookDrafts()
        let panel = TranscriptNotebook(episode: a, drafts: book, notes: [], position: 1000,
                                       save: { _, _ in false }, replay: { _ in XCTFail("播放被触发") }, close: {})
        let host = NSHostingView(rootView: panel)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 330, height: 480),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(CGSize(width: 330, height: 480))
        host.layoutSubtreeIfNeeded()
        XCTAssertTrue(TranscriptNotebook.usesDrawer(520))
        XCTAssertFalse(TranscriptNotebook.usesDrawer(860))
        func editor(_ parent: NSView) -> NSTextView? {
            if let view = parent as? NSTextView { return view }
            for child in parent.subviews {
                if let view = editor(child) { return view }
            }
            return nil
        }
        let text = try XCTUnwrap(editor(host))
        XCTAssertTrue(window.makeFirstResponder(text))
        text.insertText("A", replacementRange: NSRange(location: 0, length: 0))
        text.insertText(" ", replacementRange: NSRange(location: 1, length: 0))
        text.insertText("B", replacementRange: NSRange(location: 2, length: 0))
        XCTAssertEqual(text.string, "A B")
        XCTAssertEqual(book.draft(for: a)?.text, "A B")
        XCTAssertTrue(window.makeFirstResponder(nil))
        XCTAssertTrue(window.makeFirstResponder(text))
        window.contentView = nil
    }
}
