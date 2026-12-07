import XCTest
@testable import Reverb

/// 「检查更新」里唯一一段纯逻辑:GitHub release 列表 → 该下哪一条。
///
/// 为什么值得单测:这条链路上网络失败在日志里至少有三种写法(transport/http/parse),
/// 而「拿到了 JSON 但挑错条目或挑不出来」只会在用户侧表现成同一句「检查更新失败」——
/// 拿真实接口形状的夹具把它钉住,比下次再去 curl 一遍快。
final class SelfUpdateParseTests: XCTestCase {

    /// 字段形状取自 2026-11-19 实测的 `releases?per_page=20` 响应,只留选择逻辑用得上的键:
    /// 最新的那条是 prerelease(必须跳过)、次新的只有 apk(必须跳过)、再往下才是带 dmg 的 1.0.8。
    private func fixture() -> Data {
        let json = """
        [
          {"tag_name": "1.0.10-beta", "draft": false, "prerelease": true,
           "assets": [{"name": "Reverb.dmg", "size": 111, "id": 1,
                       "digest": "sha256:aa", "browser_download_url": "https://example.com/a.dmg"}]},
          {"tag_name": "1.0.9", "draft": false, "prerelease": false,
           "assets": [{"name": "reverb.apk", "size": 222, "id": 2,
                       "digest": "sha256:bb", "browser_download_url": "https://example.com/a.apk"}]},
          {"tag_name": "1.0.8", "draft": false, "prerelease": false,
           "assets": [{"name": "reverb.apk", "size": 333, "id": 3},
                      {"name": "Reverb.dmg", "size": 444, "id": 4,
                       "digest": "sha256:cc", "browser_download_url": "https://example.com/r.dmg"}]},
          {"tag_name": "1.0.7", "draft": true, "prerelease": false,
           "assets": [{"name": "Reverb.dmg", "size": 555, "id": 5,
                       "digest": "sha256:dd", "browser_download_url": "https://example.com/o.dmg"}]}
        ]
        """
        return Data(json.utf8)
    }

    func testPicksNewestNonPrereleaseWithDmg() {
        let rel = SelfUpdate.parseReleases(fixture())
        XCTAssertEqual(rel?.tag, "1.0.8")
        XCTAssertEqual(rel?.size, 444)
        XCTAssertEqual(rel?.sha256, "cc")
        // API 端点排第一,直链是退路 —— 顺序是契约,不是实现细节。
        XCTAssertEqual(rel?.urls.first, "https://api.github.com/repos/cxyxlxdm/reverb/releases/assets/4")
        XCTAssertEqual(rel?.urls.count, 2)
    }

    func testNoDmgMeansNil() {
        let json = """
        [{"tag_name": "1.0.9", "draft": false, "prerelease": false,
          "assets": [{"name": "reverb.apk", "size": 1, "id": 9}]}]
        """
        XCTAssertNil(SelfUpdate.parseReleases(Data(json.utf8)))
    }

    func testGarbageIsNilNotCrash() {
        XCTAssertNil(SelfUpdate.parseReleases(Data("<html>403</html>".utf8)))
    }

    func testVersionCompareIsNumericPerSegment() {
        // 字符串比大小会把 1.0.10 判成比 1.0.9 旧 —— 这正是这个方法存在的理由。
        XCTAssertTrue(SelfUpdate.isNewer("1.0.10", than: "1.0.9"))
        XCTAssertTrue(SelfUpdate.isNewer("v1.0.9", than: "1.0.8"))
        XCTAssertFalse(SelfUpdate.isNewer("1.0.8", than: "1.0.8"))
        XCTAssertFalse(SelfUpdate.isNewer("1.0.9", than: "1.0.10"))
    }

    func testFourSegmentTagBeatsSameTripleVersion() {
        // 同版本重发的唯一出路(H321):版本名不动,发布页 tag 多写一段。
        // 缺段补 0,所以比较到第四段就是 1 > 0 —— 装 1.1.1 的旧客户端也能收到这个更新。
        XCTAssertTrue(SelfUpdate.isNewer("1.1.1.1", than: "1.1.1"))
        XCTAssertFalse(SelfUpdate.isNewer("1.1.1", than: "1.1.1.1"))
        // 不能因此把「同名 tag」判成更新,否则每次检查都会提示同一个包。
        XCTAssertFalse(SelfUpdate.isNewer("1.1.1", than: "1.1.1"))
        // 四段 tag 之间仍按数字比,1.1.1.10 要大于 1.1.1.9(字符串比会反过来)。
        XCTAssertTrue(SelfUpdate.isNewer("1.1.1.10", than: "1.1.1.9"))
    }

    // MARK: - Atom 发布流(2026-11-23 起检测主路)

    func testAtomTagsAreNumericSortedAndFiltered() {
        let xml = """
        <feed>
          <title>Release notes from reverb</title>
          <entry><title>1.0.8</title></entry>
          <entry><title>1.0.10</title></entry>
          <entry><title>v1.0.9</title></entry>
          <entry><title>1.1.0-beta</title></entry>
          <entry><title>1.0.10</title></entry>
        </feed>
        """
        XCTAssertEqual(SelfUpdate.parseAtomTags(Data(xml.utf8)), ["1.0.10", "v1.0.9", "1.0.8"])
        XCTAssertFalse(SelfUpdate.isStableVersionTag("1.1.0-beta"))
        XCTAssertFalse(SelfUpdate.isStableVersionTag("Release notes"))
        XCTAssertTrue(SelfUpdate.isStableVersionTag("v1.0.9"))
    }

    func testAssetMapKeepsDigestAndPreferredURLOrder() {
        let map = SelfUpdate.parseAssetMap(fixture())
        XCTAssertEqual(map["1.0.8"]?.size, 444)
        XCTAssertEqual(map["1.0.8"]?.sha256, "cc")
        XCTAssertEqual(map["1.0.8"]?.urls.first,
                       "https://api.github.com/repos/cxyxlxdm/reverb/releases/assets/4")
        // prerelease 不进表;只有 apk 的 1.0.9 也不进。
        XCTAssertNil(map["1.0.10-beta"])
        XCTAssertNil(map["1.0.9"])
    }
}
