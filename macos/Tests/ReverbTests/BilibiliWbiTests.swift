import XCTest
@testable import Reverb

/// WBI 签名判据。向量由 Python 按同一算法独立算出(wts 固定 1700000000),
/// 与 Android / 鸿蒙那两组测试同值 —— 钉住排序、过滤、percent 编码与 MD5 整条链。
final class BilibiliWbiTests: XCTestCase {
    private let imgKey = "7cd084941338484aae1ad9425b84077c"
    private let subKey = "4932caff0ff746eab6f01bf08b70ac45"

    func testKeyOf() {
        XCTAssertEqual(BilibiliWbi.keyOf("https://i0.hdslb.com/bfs/wbi/\(imgKey).png"), imgKey)
        XCTAssertEqual(BilibiliWbi.keyOf("https://i0.hdslb.com/bfs/wbi/\(subKey).png"), subKey)
    }

    func testMixinKey() {
        XCTAssertEqual(BilibiliWbi.mixinKey(imgKey: imgKey, subKey: subKey),
                       "ea1db124af3c7062474693fa704f4ff8")
    }

    func testSignVector() {
        let params = [
            "mid": "946974", "pn": "1", "ps": "30",
            "order": "pubdate", "platform": "web", "web_location": "1550101"
        ]
        let query = BilibiliWbi.sign(params,
                                     mixinKey: BilibiliWbi.mixinKey(imgKey: imgKey, subKey: subKey),
                                     wts: 1_700_000_000)
        XCTAssertEqual(query,
            "mid=946974&order=pubdate&platform=web&pn=1&ps=30&web_location=1550101&wts=1700000000"
                + "&w_rid=6f90d19fd77ae80541c6e37b332bab1f")
    }

    func testSanitizeAndPercentEncode() {
        XCTAssertEqual(BilibiliWbi.sanitize("a!b'c(d)e*f"), "abcdef")
        XCTAssertEqual(BilibiliWbi.percentEncode("a b"), "a%20b")
        XCTAssertEqual(BilibiliWbi.percentEncode("中文"), "%E4%B8%AD%E6%96%87")
        // encodeURIComponent 不编 `~`,而 addingPercentEncoding 会编 —— 签名差一个字符就废。
        XCTAssertEqual(BilibiliWbi.percentEncode("~-_."), "~-_.")
    }
}
