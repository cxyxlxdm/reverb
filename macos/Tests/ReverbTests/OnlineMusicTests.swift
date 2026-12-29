import XCTest
@testable import Reverb

final class OnlineMusicTests: XCTestCase {
    func testPlaylistDiscovery() throws {
        let groups = try NeteaseSource.parseCategories(["categories": ["1": "风格"],
            "sub": [["category": 1, "name": "Jazz"], ["category": 1, "name": "Jazz"], ["category": 9, "name": "bad"]]])
        XCTAssertEqual(groups.first?.tags, ["Jazz"])
        let rows: [[String: Any]] = [["id": 4, "name": "A", "coverImgUrl": "http://p1.music.126.net/a?thumbnail=140y140&"],
                                    ["id": 4, "name": "B"], ["id": 7, "name": "C", "picUrl": "https://example.org/"],
                                    ["id": "bad", "name": "X"]]
        let items = try NeteaseSource.parseSelections(["cat": "Jazz", "playlists": rows], category: "Jazz")
        XCTAssertEqual(items.map(\.id), ["4","7"])
        XCTAssertEqual(items.first?.cover, "https://p1.music.126.net/a?param=200y200")
        XCTAssertEqual(items.last?.cover, "")
        XCTAssertThrowsError(try NeteaseSource.parseSelections(["cat": "Jazz", "playlists": rows], category: "Pop"))
        XCTAssertEqual(items, try NeteaseSource.parseSelections(["result": rows], category: nil))
    }

    func testTrendingIsNotTitleSearch() throws {
        let json = Data(#"{"data":[{"id":"Ab1","genre":"Jazz","title":"Pop","is_available":true,"is_unlisted":false,"is_streamable":true,"is_stream_gated":false,"access":{"stream":true}}]}"#.utf8)
        XCTAssertEqual(try OnlineMusic.parse(json, genre: "Jazz").count, 1)
        XCTAssertTrue(try OnlineMusic.parse(json, genre: "Pop").isEmpty)
    }

    func testShareLinks() {
        let links = OnlineMusic.netEaseLinks("https://music.163.com/#/song?id=123&userid=9 " +
                                             "https://y.music.163.com/m/playlist?x=1&id=123")
        XCTAssertEqual(links.map(\.id), ["https://music.163.com/song?id=123",
                                         "https://music.163.com/playlist?id=123"])
        for link in ["https://music.163.com.example/song?id=123", "https://music.163.com/song?id=1&id=2",
                     "https://music.163.com/song?id=1%26auto=1", "https://music.163.com/artist?id=123", "file:///song?id=1"] {
            XCTAssertTrue(OnlineMusic.netEaseLinks(link).isEmpty)
        }
        XCTAssertNil(OnlineMusic.playerURL("../other"))
    }

    func testSharedCollection() {
        let input = "分享《春》：https://music.163.com/song?id=123&userid=9 (来自网易云音乐)\nhttps://y.music.163.com/m/playlist?id=123&token=secret https://music.163.com/#/song?id=123"
        let entries = OnlineMusic.netEaseLinks(input)
        XCTAssertEqual(entries.map { $0.publicURL.absoluteString },
                       ["https://music.163.com/song?id=123", "https://music.163.com/playlist?id=123"])
        XCTAssertEqual(entries.first?.title, "春")
        XCTAssertNil(entries.last?.title)
        XCTAssertTrue(OnlineMusic.netEaseLinks("https://evil.test/?to=https://music.163.com/song?id=123").isEmpty)
        XCTAssertTrue(OnlineMusic.netEaseLinks(String(repeating: "x", count: 8192) + input).isEmpty)
    }

    func testNativeTrack() throws {
        let ep = try XCTUnwrap(OnlineMusic.episode(OnlineSong(id: "Xy123", title: "江上", artist: "测试", seconds: 23)))
        XCTAssertTrue(ep.isOnlineMusic && ep.isMusic)
        XCTAssertFalse(ep.isLive)
        XCTAssertEqual(ep.audioUrl, "https://api.audius.co/v1/tracks/Xy123/stream")
        XCTAssertEqual(ep.durationSec, 23)
    }

    func testAccess() throws {
        let row = #"{"id":"a123","title":"测试","duration":12,"is_available":true,"is_unlisted":false,"is_streamable":true,"is_stream_gated":false,"access":{"stream":true}}"#
        let rows = [row, row, row.replacingOccurrences(of: "a123", with: "x/y"),
                    row.replacingOccurrences(of: "a123", with: "b").replacingOccurrences(of: "false", with: "true"),
                    row.replacingOccurrences(of: "a123", with: "c").replacingOccurrences(of: "stream\":true", with: "stream\":false"),
                    row.replacingOccurrences(of: "a123", with: "e").replacingOccurrences(of: "{\"id\"", with: "{\"allowed_api_keys\":[\"private\"],\"id\""),
                    row.replacingOccurrences(of: "a123", with: "f").replacingOccurrences(of: "{\"id\"", with: "{\"access_authorities\":[\"private\"],\"id\""),
                    row.replacingOccurrences(of: "a123", with: "d").replacingOccurrences(of: "is_stream_gated", with: "unknown")]
        let data = Data(("{\"data\":[" + rows.joined(separator: ",") + "]}").utf8)
        XCTAssertEqual(try OnlineMusic.parse(data).map(\.id), ["a123"])
        XCTAssertThrowsError(try OnlineMusic.parse(Data("{".utf8)))
    }
}
