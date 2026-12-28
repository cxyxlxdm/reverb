import XCTest
@testable import Reverb

final class NeteaseMusicTests: XCTestCase {
    func testLoginUsesOfficialHTTPSOrigins() {
        XCTAssertTrue(LoginBrowser.permitted(URL(string: "https://music.163.com/login")))
        XCTAssertTrue(LoginBrowser.permitted(URL(string: "https://dl.reg.163.com:443/")))
        for address in ["http://music.163.com", "https://music.163.com.example.org", "https://x@music.163.com",
                        "https://music.163.com:8080/", "file:///tmp/login"] {
            XCTAssertFalse(LoginBrowser.permitted(URL(string: address)), address)
        }
    }

    func testHomeDeduplicatesAndSeparatesSources() {
        func song(_ n: Int) -> Episode {
            Episode(id: "netease-track:\(n)", title: "track", description: "", audioUrl: "netease://track/\(n)",
                    artworkUrl: "", podcastTitle: "Artist")
        }
        var data = MusicCollection()
        data.record(song(1))
        data.toggle(song(2), "*")
        let (recent, picks) = data.home(netEase: true, preview: [song(1), song(2), song(3)])
        XCTAssertEqual(recent.map(\.id), [song(1).id])
        XCTAssertEqual(picks.map(\.id), [song(2).id, song(3).id])
        XCTAssertTrue(data.home(netEase: false, preview: [song(1)]).1.isEmpty)
    }

    func testArtistCreditsAndFollowsSurviveReload() throws {
        let songs = NeteaseSource.parseSongs([["id": 12, "name": "One", "ar": [
            ["id": 1, "name": "Alex"], ["id": 2, "name": "Alex"], ["id": 1, "name": "Alex"]]]])
        let song = try XCTUnwrap(songs.first)
        XCTAssertEqual(song.artists.map(\.id), ["netease:1", "netease:2"])
        let a = try XCTUnwrap(song.artists.first)
        let b = try XCTUnwrap(MusicArtist(provider: "audius", number: "1", name: "Alex"))
        var library = MusicCollection()
        library.toggleArtist(a)
        library.toggleArtist(b)
        let ep = Episode(id: "netease-track:12", title: song.title, description: "", audioUrl: "netease://track/12",
                         artworkUrl: "", podcastTitle: song.artist, artists: song.artists)
        library.record(ep)
        var decoded = try JSONDecoder().decode(MusicCollection.self, from: JSONEncoder().encode(library))
        XCTAssertEqual(decoded.artists, [b, a])
        XCTAssertEqual(decoded.episode(ep.id)?.artists, song.artists)
        decoded.toggleArtist(a)
        XCTAssertEqual(decoded.artists, [b])
    }

    func testLibraryUsesOwnershipAndSpecialType() {
        var row: [String: Any] = ["id": 13, "name": " set ", "userId": 7, "specialType": 5]
        XCTAssertEqual(NeteaseSource.collection(row, uid: "7"),
                       .init(id: "13", name: "set", liked: true, subscribed: false))
        XCTAssertEqual(NeteaseSource.collection(row, uid: "9"),
                       .init(id: "13", name: "set", liked: false, subscribed: true))
        row["specialType"] = 0
        XCTAssertEqual(NeteaseSource.collection(row, uid: "7")?.liked, false)
        row["id"] = "0"
        XCTAssertNil(NeteaseSource.collection(row, uid: "7"))
        row["id"] = "13"
        row["name"] = "  "
        XCTAssertNil(NeteaseSource.collection(row, uid: "7"))
    }

    func testEapiVector() {
        XCTAssertEqual(
            NeteaseCrypto.encryptParams(
                apiPath: "/api/song/enhance/player/url/v1",
                payloadJson: "{\"ids\":[123],\"level\":\"standard\"}"
            ),
            "fa90b329e9614f79e79598f37dc2edb487f00d1bc4c9b24cd57e6c318b907356"
                + "9338432cd7d98d1a3626e997a2c5312198710b14da6f387c905e9dd9ea9480603"
                + "17f2b9e9ed1864f44d1d6a14668c07838ee098e8bb4f101108c01343010965ec"
                + "2dec2a02b1a11c17d831729f0d7e9e13c350e268b2c9418b62a6aa03b6deca8"
        )
    }

    func testPseudoCoordinates() {
        XCTAssertEqual(NeteaseSource.pseudo("123"), "netease://track/123")
        XCTAssertEqual(NeteaseSource.trackId("netease://track/123"), "123")
        XCTAssertTrue(NeteaseSource.isPseudo("netease://track/123"))
        XCTAssertNil(NeteaseSource.trackId("https://music.163.com/song?id=123"))
        XCTAssertNil(NeteaseSource.trackId("netease://track/0"))
        XCTAssertFalse(NeteaseSource.isPseudo("netease://album/123"))
    }

    func testParseSongs() {
        let rows: [[String: Any]] = [
            ["id": 123, "name": "测试", "ar": [["name": "甲"], ["name": "乙"]],
             "al": ["picUrl": "https://example.test/a.jpg"], "dt": 253_090, "fee": 1],
            ["id": 124, "name": "老格式", "artists": [["name": "丙"]],
             "album": ["picUrl": "https://example.test/b.jpg"], "duration": 12_000],
            ["id": "bad", "name": "忽略"]
        ]
        let songs = NeteaseSource.parseSongs(rows)
        XCTAssertEqual(songs.count, 2)
        let first = songs.first { $0.id == "123" }
        XCTAssertEqual(first?.artist, "甲 / 乙")
        XCTAssertEqual(first?.seconds, 253)
        XCTAssertEqual(first?.artwork, "https://example.test/a.jpg")
        XCTAssertEqual(first?.fee, 1)
        XCTAssertEqual(songs.first { $0.id == "124" }?.artist, "丙")
    }

    @MainActor
    func testIdentityCookie() {
        let cookie = NeteaseAuthStore.withIdentity("MUSIC_U=token; __csrf=csrf", deviceId: "ABC")
        XCTAssertTrue(cookie.contains("MUSIC_U=token"))
        XCTAssertTrue(cookie.contains("__csrf=csrf"))
        XCTAssertTrue(cookie.contains("deviceId=ABC"))
        XCTAssertTrue(cookie.contains("os=pc"))
        XCTAssertFalse(cookie.contains("deviceId=ABC; deviceId="))
    }

    func testOnlineFlags() {
        let ep = Episode(id: "netease-track:123", title: "t", description: "",
                         audioUrl: "netease://track/123", artworkUrl: "", podcastTitle: "a")
        XCTAssertTrue(ep.isOnlineMusic)
        XCTAssertTrue(ep.isNeteaseMusic)
        XCTAssertTrue(ep.isMusic)
    }
}
