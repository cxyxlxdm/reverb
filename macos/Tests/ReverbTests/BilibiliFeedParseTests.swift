import XCTest
@testable import Reverb

/// 关注动态流的解析判据。样本取自 2026-12-15 对
/// `x/polymer/web-dynamic/v1/feed/space?host_mid=546195` 的真实匿名响应
/// (只保留解析用到的字段),用来钉住 `module_dynamic.major.archive` 这一层 ——
/// Apple 端曾少读 major,导致动态流永远 0 条。
final class BilibiliFeedParseTests: XCTestCase {
    @MainActor func testVideoDynamicFromMajorIsParsed() throws {
        let items: [Any] = [Self.videoItem(
            bvid: "BV1oMCozLEPz", title: "测试投稿", desc: "游戏：RATUZ",
            cover: "https://i0.hdslb.com/bfs/archive/cover.jpg",
            duration: "13:18", author: "老番茄", pubTs: 1797045901)]
        let out = BilibiliSource.parseFeedItems(items)
        XCTAssertEqual(out.count, 1)
        let ep = try XCTUnwrap(out.first)
        XCTAssertEqual(ep.id, "bilibili:search:BV1oMCozLEPz")
        XCTAssertEqual(ep.audioUrl, "bilibili://video/BV1oMCozLEPz")
        XCTAssertEqual(ep.title, "测试投稿")
        XCTAssertEqual(ep.description, "游戏：RATUZ")
        XCTAssertEqual(ep.podcastTitle, "老番茄")
        XCTAssertEqual(ep.durationSec, 13 * 60 + 18)
        XCTAssertEqual(ep.pubDate, "2026-12-12")
        XCTAssertEqual(ep.artworkUrl, "https://i0.hdslb.com/bfs/archive/cover.jpg")
    }

    /// 旧代码读 `module_dynamic.archive`(缺 major)时这一条会被跳过。
    /// 保留这个负例,免得有人把 major 层简化掉以后测试仍绿。
    @MainActor func testLegacyFlatArchiveShapeIsNotSilentlyAccepted() {
        let flat: [String: Any] = [
            "modules": [
                "module_author": ["name": "某UP", "pub_ts": 1797045901],
                "module_dynamic": ["archive": [
                    "bvid": "BV1flat00000", "title": "扁平结构", "duration_text": "01:00"]]]]
        XCTAssertTrue(BilibiliSource.parseFeedItems([flat]).isEmpty)
    }

    @MainActor func testNonVideoDynamicAndEmptyBvidAreSkipped() {
        let draw: [String: Any] = [
            "modules": ["module_author": ["name": "某UP"], "module_dynamic": ["major": ["draw": []]]]]
        let noBvid: [String: Any] = [
            "modules": ["module_author": ["name": "某UP"], "module_dynamic": ["major": ["archive": ["title": "x"]]]]]
        XCTAssertTrue(BilibiliSource.parseFeedItems([draw, noBvid]).isEmpty)
    }

    private static func videoItem(bvid: String, title: String, desc: String, cover: String,
                                  duration: String, author: String, pubTs: Int) -> [String: Any] {
        return [
            "type": "DYNAMIC_TYPE_AV",
            "modules": [
                "module_author": ["name": author, "pub_ts": pubTs],
                "module_dynamic": [
                    "major": ["archive": [
                        "bvid": bvid, "title": title, "desc": desc,
                        "cover": cover, "duration_text": duration]]]]]
    }
}
