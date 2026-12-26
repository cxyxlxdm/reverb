import XCTest
import AVFoundation
@testable import Reverb

final class LocalMusicTests: XCTestCase {
    func testNamesAndLyrics() {
        XCTAssertNil(LocalMusic.file("../a.mp3"))
        XCTAssertNil(LocalMusic.file(".import.mp3"))
        XCTAssertNil(LocalMusic.file("a.txt"))
        let ep = LocalMusic.episode("歌手 - Title - 2.MP3")
        XCTAssertEqual(ep.title, "Title - 2")
        XCTAssertEqual(ep.podcastTitle, "歌手")
        let lines = LocalMusic.lyrics("[01:00][00:03.25]A\n[00:60]X\n[ar:test]\n[00:00.50]B")
        XCTAssertEqual(lines.map { $0.0 }, [500, 3250, 60000])
        XCTAssertEqual(lines.map { $0.1 }, ["B", "A", "A"])
    }

    @MainActor
    func testPlaybackAndQueue() async throws {
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("shared/guide/guide_intro.m4a")
        let name = UUID().uuidString + ".m4a"
        let src = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let dest = try XCTUnwrap(LocalMusic.file(name))
        try FileManager.default.copyItem(at: fixture, to: src)
        defer {
            try? FileManager.default.removeItem(at: src)
            try? FileManager.default.removeItem(at: dest)
        }
        XCTAssertTrue(LocalMusic.copy([src]))
        XCTAssertFalse(LocalMusic.copy([src]))
        XCTAssertTrue(LocalMusic.scan().contains(name))
        try FileManager.default.removeItem(at: src)
        let player = PlayerController()
        player.avPlayer.isMuted = true
        defer { player.close() }
        let ep = LocalMusic.episode(name)
        player.playQueue([ep, LocalMusic.episode("next.mp3")], startIndex: 0, tag: "music")
        XCTAssertTrue(player.hasNext)
        player.forgetMusic("next.mp3")
        XCTAssertFalse(player.hasNext)
        for _ in 0..<50 where player.positionMs == 0 { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertGreaterThan(player.positionMs, 0)
        XCTAssertGreaterThan(player.durationMs, 0)
        XCTAssertEqual(player.current?.id, ep.id)
        player.forgetMusic(name)
        XCTAssertNil(player.current)
    }
}

final class MusicCollectionTests: XCTestCase {
    func testBatchPlaylistMembership() throws {
        let ep = LocalMusic.episode("a.mp3")
        var data = MusicCollection(legacy: ["*": ["a.mp3"], "A": ["a.mp3", "b.mp3"], "B": ["a.mp3"]])
        data.record(ep)
        let before = data
        data.assign(ep, to: ["A", "C", "D"])
        XCTAssertEqual(data.lists["A"], before.lists["A"])
        XCTAssertNil(data.lists["B"])
        XCTAssertEqual(data.lists["C"], [ep.id])
        XCTAssertEqual(data.lists["D"], [ep.id])
        data.assign(ep, to: [])
        XCTAssertEqual(data.lists["*"], [ep.id])
        XCTAssertEqual(data.recent, [ep.id])
        XCTAssertEqual(data.lists["A"], ["local-music:b.mp3"])
    }

    func testLegacyPlaylistsAndRecentTracks() throws {
        var data = MusicCollection(legacy: ["*": ["test.mp3"], "Walk": ["test.mp3"]])
        let local = LocalMusic.episode("test.mp3")
        var song = Episode(id: "netease-track:5", title: "Test", description: "",
                           audioUrl: "private-url", artworkUrl: "private-art", podcastTitle: "Tester")
        data.toggle(song, "Walk")
        data.record(song)
        data.record(local)
        XCTAssertEqual(data.lists["Walk"], [local.id, song.id])
        XCTAssertEqual(data.recent, [local.id, song.id])
        let encoded = try JSONEncoder().encode(data)
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("private-"))
        let restored = try JSONDecoder().decode(MusicCollection.self, from: encoded)
        XCTAssertEqual(restored.episode(song.id)?.audioUrl, "netease://track/5")
        data.forget(local.id)
        XCTAssertNil(data.lists["*"])
        XCTAssertEqual(data.recent, [song.id])
        for id in 1...210 {
            song.id = "audius-track:\(id)"
            data.record(song)
        }
        data.record(song)
        XCTAssertEqual(data.recent.count, 200)
        XCTAssertEqual(data.recent.first, song.id)
        data.clearHistory()
        XCTAssertTrue(data.recent.isEmpty)
        XCTAssertEqual(Array(data.online.keys), ["netease-track:5"])
    }
}
