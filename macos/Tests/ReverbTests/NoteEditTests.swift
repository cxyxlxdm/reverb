import XCTest
@testable import Reverb

final class NoteEditTests: XCTestCase {
    @MainActor func testOnlyTheTextChanges() throws {
        let episode = Episode(id: "n", title: "title", description: "", audioUrl: "file:///test",
                              artworkUrl: "", podcastTitle: "show")
        let original = EpisodeNote(noteId: "n1", episode: episode, positionMs: 12345,
                                   text: "old", createdAt: 1234)
        XCTAssertNil(NoteStore.edited(original, text: " \n "))
        var expected = original
        expected.text = "two\nlines"
        XCTAssertEqual(NoteStore.edited(original, text: " two\nlines "), expected)
    }
}
