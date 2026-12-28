import XCTest
@testable import Reverb

final class AudioMarkTests: XCTestCase {
    func testTwoHoursAndThreeNeighboringNotes() {
        let notes = (0...2).map { i in AudioMark(id: String(i), ms: 3600000 + 2000 * i, title: "note", note: true) }
        let grouped = AudioMark.groups(notes, span: 7200000, width: 280)
        XCTAssertEqual(grouped.count, 1)
        XCTAssertEqual(AudioMark.hit(grouped, at: 3600000, span: 7200000, width: 280), notes)
        let fine = AudioMark.groups(notes, span: 60000, width: 560)
        for mark in notes {
            XCTAssertEqual(AudioMark.hit(fine, at: mark.ms, span: 60000, width: 560), [mark])
        }
        XCTAssertTrue(AudioMark.hit(fine, at: 100, span: 60000, width: 560).isEmpty)
    }
}
