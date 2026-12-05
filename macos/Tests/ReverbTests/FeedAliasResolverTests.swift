import XCTest
@testable import Reverb

/// H320:小宇宙源自动换址。解析接口只在**主源被平台拦截**后才被调用,
/// 并且返回地址必须落在白名单内 —— 这两条是整类兼容的安全边界。
final class FeedAliasResolverTests: XCTestCase {
    private final class Box: @unchecked Sendable {
        var calls = 0
        var endpoint = ""
        var headers: [String: String] = [:]
    }

    func testRecognizesOnlyXyzFeed() {
        XCTAssertTrue(FeedAliasResolver.isXyzFeed("https://feed.xyzfm.space/q88r8mmm6v8q"))
        XCTAssertTrue(FeedAliasResolver.isXyzFeed("http://feed.xyzfm.space/tewruhycd3hp"))
        XCTAssertFalse(FeedAliasResolver.isXyzFeed("https://feed.xyzfm.space/"))
        XCTAssertFalse(FeedAliasResolver.isXyzFeed("https://rssgen.podwise.ai/rss/xyz/abc"))
        XCTAssertFalse(FeedAliasResolver.isXyzFeed("https://feed.example.com/q88r8mmm6v8q"))
    }

    func testRejectsTargetOutsideAllowlist() {
        XCTAssertTrue(FeedAliasResolver.isAllowedTarget("https://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"))
        XCTAssertFalse(FeedAliasResolver.isAllowedTarget("http://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"))
        XCTAssertFalse(FeedAliasResolver.isAllowedTarget("https://rssgen.podwise.ai/other/q88r8mmm6v8q"))
        XCTAssertFalse(FeedAliasResolver.isAllowedTarget("https://evil.example/rss/xyz/q88r8mmm6v8q"))
    }

    func testResolveUsesBrowserHeadersAndCaches() async {
        let box = Box()
        let rss = "https://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"
        let resolver = FeedAliasResolver { url, headers in
            box.calls += 1
            box.endpoint = url
            box.headers = headers
            return """
            {"code":0,"rss":"\(rss)"}
            """.data(using: .utf8)
        }
        let feed = "https://feed.xyzfm.space/q88r8mmm6v8q"
        let first = await resolver.resolve(feed)
        let second = await resolver.resolve(feed)
        XCTAssertEqual(first, rss)
        XCTAssertEqual(second, rss)
        XCTAssertEqual(box.calls, 1, "同一地址只换址一次")
        XCTAssertTrue(box.endpoint.contains("cgi.getpodcast.xyz"))
        XCTAssertTrue(box.endpoint.contains("feed.xyzfm.space"))
        XCTAssertEqual(box.headers["Referer"], "https://getpodcast.xyz/")
        XCTAssertTrue(box.headers["User-Agent"]?.contains("Mozilla/5.0") == true)
    }

    func testResolveRejectsFailedCodeAndUnsafeTarget() async {
        let badCode = FeedAliasResolver { _, _ in
            """
            {"code":1,"rss":"https://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"}
            """.data(using: .utf8)
        }
        let badCodeResult = await badCode.resolve("https://feed.xyzfm.space/q88r8mmm6v8q")
        XCTAssertNil(badCodeResult)

        let badTarget = FeedAliasResolver { _, _ in
            """
            {"code":0,"rss":"https://evil.example/rss/xyz/q88r8mmm6v8q"}
            """.data(using: .utf8)
        }
        let badTargetResult = await badTarget.resolve("https://feed.xyzfm.space/q88r8mmm6v8q")
        XCTAssertNil(badTargetResult)
    }

    func testResolveSkipsNonXyzFeedWithoutRequest() async {
        let box = Box()
        let resolver = FeedAliasResolver { _, _ in
            box.calls += 1
            return nil
        }
        let result = await resolver.resolve("https://www.ximalaya.com/album/12817863.xml")
        XCTAssertNil(result)
        XCTAssertEqual(box.calls, 0)
    }
}
