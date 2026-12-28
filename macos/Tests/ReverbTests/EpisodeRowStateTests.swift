import SwiftUI
import XCTest
@testable import Reverb

final class EpisodeRowStateTests: XCTestCase {
    @MainActor func testSelectionAndPlaybackRemainIndependent() {
        let ep = Episode(id: "row", title: "雾散之前", description: "", audioUrl: "", artworkUrl: "",
                         podcastTitle: "山海来信")
        for current in [false, true] {
            for played in [false, true] {
                for selected in [false, true] {
                    let row = RoomyEpisodeRow(episode: ep, isCurrent: current, isPlaying: true,
                                              played: played, selecting: true, selected: selected)
                    XCTAssertEqual(row.playing, current)
                    XCTAssertEqual(row.highlighted, selected)
                    XCTAssertEqual(row.animateWave(reduceMotion: false), current)
                    XCTAssertFalse(row.animateWave(reduceMotion: true))
                    let host = NSHostingView(rootView: row)
                    XCTAssertLessThan(host.fittingSize.width, 520)
                    XCTAssertGreaterThanOrEqual(host.fittingSize.height, 74)
                }
            }
        }
        let paused = RoomyEpisodeRow(episode: ep, isCurrent: true, isPlaying: false, selected: true)
        XCTAssertFalse(paused.highlighted)
        XCTAssertFalse(paused.animateWave(reduceMotion: false))
    }
}
