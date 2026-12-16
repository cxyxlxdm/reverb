import XCTest
@testable import Reverb

/// 极验验证页的判据:HTML 里必须把 gt / challenge 正确塞进 initGeetest,
/// 且 JS 转义不能让特殊字符破坏脚本。
final class GeetestPageTests: XCTestCase {
    func testJsStringEscapesQuotesAndBackslashes() {
        XCTAssertEqual(GeetestPage.jsString("abc"), "\"abc\"")
        XCTAssertEqual(GeetestPage.jsString("a\"b\\c"), "\"a\\\"b\\\\c\"")
        XCTAssertEqual(GeetestPage.jsString("a\nb"), "\"a\\nb\"")
    }

    func testHtmlContainsInitAndCallback() {
        let h = GeetestPage.html(gt: "gt123", challenge: "ch456")
        XCTAssertTrue(h.contains("initGeetest"))
        XCTAssertTrue(h.contains("\"gt123\""))
        XCTAssertTrue(h.contains("\"ch456\""))
        XCTAssertTrue(h.contains("messageHandlers.geetest.postMessage"))
        XCTAssertTrue(h.contains("getValidate()"))
        XCTAssertTrue(h.contains("gt.0.4.9.js"))
    }

    func testHtmlInjectsSpecialCharsSafely() {
        let h = GeetestPage.html(gt: "a\"b", challenge: "c\\d")
        XCTAssertTrue(h.contains("\"a\\\"b\""))
        XCTAssertTrue(h.contains("\"c\\\\d\""))
    }
}
