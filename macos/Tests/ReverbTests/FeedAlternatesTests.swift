import XCTest
@testable import Reverb

/// 备用源 altFeeds 的编解码兼容(H311 引入,H314 调整口径)。
/// 旧缓存/备份里没有这个键,必须解成空数组;有这个键的必须能原样往返 ——
/// 换源逻辑依赖它按 seed 里的顺序逐个尝试。H314 起小宇宙彻底停用,
/// 种子清单里既没有小宇宙主源、也没有小宇宙候选。
final class FeedAlternatesTests: XCTestCase {
    func testLegacyPodcastWithoutAltFeedsDecodesToEmpty() throws {
        let json = """
        {"id":"1493503146","title":"忽左忽右","author":"JustPod","artworkUrl":"",
         "feedUrl":"https://www.ximalaya.com/album/12817863.xml","description":"","genre":"社会与文化",
         "isPaid":false,"fundingUrl":"","fundingLabel":""}
        """.data(using: .utf8)!
        let p = try JSONDecoder().decode(Podcast.self, from: json)
        XCTAssertEqual(p.altFeeds, [])
    }

    func testAltFeedsRoundTrip() throws {
        let p = Podcast(
            id: "1493503146", title: "忽左忽右", author: "JustPod", artworkUrl: "",
            feedUrl: "https://www.ximalaya.com/album/12817863.xml",
            altFeeds: ["https://www.ximalaya.com/album/12817863.xml"]
        )
        let data = try JSONEncoder().encode(p)
        let back = try JSONDecoder().decode(Podcast.self, from: data)
        XCTAssertEqual(back.altFeeds, p.altFeeds)
    }

    func testSeedHasNoXiaoyuzhouFeeds() throws {
        // 随包种子清单里不能出现任何小宇宙地址(主源或候选都不行)—— H314 的核心不变量。
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // ReverbTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // macos
            .appendingPathComponent("Resources/seed_podcasts.json")
        let data = try Data(contentsOf: url)
        let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let lists = root["lists"] as! [String: [[String: Any]]]
        let all = lists.values.flatMap { $0 }
        for e in all {
            let feed = e["feedUrl"] as? String ?? ""
            XCTAssertFalse(feed.contains("feed.xyzfm.space"), "主源不得是小宇宙: \(feed)")
            let alts = e["altFeeds"] as? [String] ?? []
            XCTAssertFalse(alts.contains { $0.contains("feed.xyzfm.space") },
                           "候选不得含小宇宙: \(e["title"] ?? "")")
        }
    }

    func testSeedHuzuoYouyouUsesPublicSource() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/seed_podcasts.json")
        let data = try Data(contentsOf: url)
        let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let lists = root["lists"] as! [String: [[String: Any]]]
        let hits = lists.values.flatMap { $0 }.filter { $0["title"] as? String == "忽左忽右" }
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits.first?["feedUrl"] as? String,
                       "https://www.ximalaya.com/album/12817863.xml")
    }

    /// H318:Apple 榜单/搜索拿到的是小宇宙原始地址,种子里同一节目已换成转接源。
    /// 别名反查必须能把两者接上 —— 否则从「每日热门」点岩中花述永远是拦截页。
    func testAliasResolvesToReplacementFeed() {
        let seed = SeedCatalog()
        let resolved = seed.altFeeds(for: "https://feed.xyzfm.space/hwen8wf69c6g")
        XCTAssertEqual(resolved.count, 1, "岩中花述的原始地址应能反查到替换源")
        XCTAssertTrue(resolved[0].hasPrefix("https://rssgen.podwise.ai/rss/xyz/"),
                      "应指向转接源,实际 \(resolved)")
    }

    /// 反查结果里不能再冒出小宇宙地址 —— 那个地址只会再被拦一次,白等一个超时。
    func testAliasNeverReturnsXiaoyuzhouCandidate() {
        let seed = SeedCatalog()
        for url in ["https://feed.xyzfm.space/hwen8wf69c6g",
                    "https://feed.xyzfm.space/cv4bkgpuglwp"] {
            for alt in seed.altFeeds(for: url) {
                XCTAssertFalse(alt.contains("feed.xyzfm.space"), "候选不得是小宇宙:\(alt)")
                XCTAssertNotEqual(alt, url, "候选不能是它自己")
            }
        }
    }

    /// 从内置精选进来时用的是替换源本身,此时不该再给出任何候选(已经是可达源)。
    func testCanonicalFeedHasNoAliasBackEdge() {
        let seed = SeedCatalog()
        let canonical = "https://rssgen.podwise.ai/rss/xyz/625635587bfca4e73e990703"
        XCTAssertEqual(seed.altFeeds(for: canonical), [])
    }
}
