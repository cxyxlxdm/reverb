import XCTest
@testable import Reverb

/// 关注动态流的解析判据。样本取自 2026-12-15 对
/// `x/polymer/web-dynamic/v1/feed/space?host_mid=546195` 的真实匿名响应
/// (只保留解析用到的字段),用来钉住 `module_dynamic.major.archive` 这一层 ——
/// Apple 端曾少读 major,导致动态流永远 0 条。
final class BilibiliFeedParseTests: XCTestCase {
    @MainActor func testSearchAcrossFollowingPages() {
        let first = (1...50).map { BiliUser(mid: String($0), uname: "作者\($0)", face: "", sign: "Tim") }
        let last = BiliUser(mid: "912345", uname: "Tim潘子", face: "", sign: "")
        var list = BiliFollowingList()
        XCTAssertTrue(list.append(FollowingsPage(users: first, total: 0)))
        XCTAssertTrue(list.hasMore)
        XCTAssertTrue(list.matching("tim").isEmpty)
        XCTAssertFalse(list.append(FollowingsPage(users: first, total: 51)))
        XCTAssertFalse(list.append(FollowingsPage(users: [], total: 51)))
        XCTAssertTrue(list.append(FollowingsPage(users: [first[49], last], total: 51)))
        XCTAssertFalse(list.hasMore)
        XCTAssertEqual(list.page, 2)
        XCTAssertEqual(list.matching("  tIM潘 "), [last])
        XCTAssertEqual(list.matching("912345"), [last])
        XCTAssertEqual(list.matching(" "), first + [last])
    }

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


    /// 扫码成功的登录凭证分在**多个** Set-Cookie 头里。早先只读第一个头,
    /// SESSDATA 不在首个头时登录失败。这里把真实形态钉住。
    @MainActor func testLoginCookiesAcrossMultipleSetCookieHeaders() {
        // NSURLSession 的 allHeaderFields 会把同名头合并成逗号串,键本身唯一;
        // 这里用两个不同键覆盖「大小写不同键」的输入,验证遍历不早退。
        let headers: [AnyHashable: Any] = [
            "Set-Cookie": "buvid3=anonymous; Path=/; Domain=.bilibili.com",
            "set-cookie": "SESSDATA=abc%2Fdef; Path=/; HttpOnly; Domain=.bilibili.com, bili_jct=token123; Path=/, DedeUserID=123456; Path=/",
            "Content-Type": "application/json"]
        let c = BilibiliSource.cookieFrom(headers: headers)
        XCTAssertTrue(c.contains("SESSDATA=abc%2Fdef"), c)
        XCTAssertTrue(c.contains("bili_jct=token123"), c)
        XCTAssertTrue(c.contains("DedeUserID=123456"), c)
        XCTAssertFalse(c.contains("buvid3"), c)
    }

    /// 合并成单个逗号分隔头(NSURLSession 的一种实际形态)也要能全部取到。
    @MainActor func testLoginCookiesInOneMergedHeader() {
        let headers: [AnyHashable: Any] = [
            "Set-Cookie": "SESSDATA=s1; Path=/, bili_jct=j2; Path=/, DedeUserID=42; Path=/, sid=xx; Path=/"]
        let c = BilibiliSource.cookieFrom(headers: headers)
        XCTAssertEqual(c, "SESSDATA=s1; bili_jct=j2; DedeUserID=42; sid=xx")
    }


    /// relation/followings 的 mid 是 JSON int(实测 3707054489340601),
    /// 字符串版 str 会全读成空 → 434 个关注显示 0 个。
    @MainActor func testFollowingsMidAsJsonNumber() {
        let data: [String: Any] = [
            "total": 434,
            "list": [
                ["mid": 3707054489340601 as NSNumber, "uname": "Tim潘子",
                 "face": "http://i0.hdslb.com/bfs/face/a.jpg", "sign": "hi"],
                ["mid": "97888686", "uname": "山河调查局", "face": "", "sign": ""]]]
        let page = BilibiliSource.parseFollowings(data)
        XCTAssertEqual(page.users.count, 2)
        XCTAssertEqual(page.users[0].mid, "3707054489340601")
        XCTAssertEqual(page.users[0].uname, "Tim潘子")
        XCTAssertEqual(page.users[1].mid, "97888686")
        XCTAssertEqual(page.total, 434)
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
