import XCTest
import JavaScriptCore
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

final class BiliSmsTests: XCTestCase {
    func testSliderCallbackAndBothForms() throws {
        let html = GeetestPage.html(gt: "test</script>", challenge: "initial")
        XCTAssertFalse(html.contains("test</script>"))
        let js = try XCTUnwrap(JSContext())
        js.evaluateScript("""
        var result, window = {
          addEventListener: function(_, f){ f(); },
          webkit: {messageHandlers:{geetest:{postMessage:function(o){result=o;}}}}
        };
        var document = {getElementById: function(){ return {}; }};
        function initGeetest(options, ready) {
          ready({
            appendTo: function(){}, onError: function(){},
            onSuccess: function(f){f();},
            getValidate: function(){return {geetest_challenge:'updated_1',
              geetest_validate:'test+value',geetest_seccode:'valid|value'};}
          });
        }
        """)
        js.evaluateScript(try XCTUnwrap(html.components(separatedBy: "<script>").last?
            .components(separatedBy: "</script>").first))
        XCTAssertNil(js.exception)
        let proof = try XCTUnwrap(SmsProof(try XCTUnwrap(js.objectForKeyedSubscript("result")?.toDictionary())))
        XCTAssertEqual(BiliSms.captcha.url?.absoluteString,
                       "https://passport.bilibili.com/x/passport-login/captcha?source=main-fe")
        XCTAssertEqual(BiliSms.captcha.httpMethod, "GET")
        let tel = "13000000000"
        let send = try XCTUnwrap(BiliSms.send(tel: tel, token: "t&=", proof: proof))
        let login = try XCTUnwrap(BiliSms.login(tel: tel, code: "012345", key: "k+1"))
        for request in [send, login] {
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertFalse(request.httpShouldHandleCookies)
            XCTAssertNil(request.url?.query)
            XCTAssertEqual(request.url?.host, "passport.bilibili.com")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Origin"), "https://passport.bilibili.com")
        }
        XCTAssertEqual(send.url?.path, "/x/passport-login/web/sms/send")
        XCTAssertEqual(login.url?.path, "/x/passport-login/web/login/sms")
        let common = "cid=86&source=main_web&go_url=&tel=\(tel)"
        XCTAssertEqual(String(decoding: try XCTUnwrap(send.httpBody), as: UTF8.self),
                       common + "&token=t%26%3D&challenge=updated_1&validate=test%2Bvalue&seccode=valid%7Cvalue")
        XCTAssertEqual(String(decoding: try XCTUnwrap(login.httpBody), as: UTF8.self),
                       common + "&code=012345&captcha_key=k%2B1")
    }

    @MainActor
    func testOnlyFirstMainFrameMessageIsConsumed() {
        var results: [String?] = []
        let handler = GeetestHandler { results.append($0?.challenge) }
        let body = ["challenge": "new", "validate": "a", "seccode": "b"]
        handler.receive(body, isMainFrame: false)
        XCTAssertTrue(results.isEmpty)
        handler.receive(body, isMainFrame: true)
        handler.receive(body, isMainFrame: true)
        handler.receive(["error": "load"], isMainFrame: true)
        XCTAssertEqual(results, ["new"])
    }

    func testIncompleteOrInvalidFieldsCannotSend() {
        let complete = ["challenge": "new", "validate": "a", "seccode": "b"]
        for field in complete.keys {
            var body = complete
            body[field] = nil
            XCTAssertNil(SmsProof(body))
            body[field] = ""
            XCTAssertNil(SmsProof(body))
            body[field] = "wrong\n"
            XCTAssertNil(SmsProof(body))
        }
        for phone in ["12345678901", "130000000000", "1300000000０", "13000000000\n"] {
            XCTAssertFalse(BiliSms.validPhone(phone))
        }
        for code in ["12345", "1234567", "12345a", "１２３４５６"] {
            XCTAssertNil(BiliSms.login(tel: "13000000000", code: code, key: "key"))
        }
    }

    func testSendRequiresExplicitSuccessAndKey() throws {
        func state(_ json: String) throws -> SmsSendState {
            try JSONDecoder().decode(BiliSms.Response.self, from: Data(json.utf8)).sent
        }
        XCTAssertThrowsError(try state(#"{"data":{"captcha_key":"k"}}"#))
        XCTAssertEqual(try state(#"{"code":0,"data":{}}"#), .error("no-captcha-key"))
        XCTAssertEqual(try state(#"{"code":0,"data":{"captcha_key":"k"}}"#), .sent(captchaKey: "k"))
        XCTAssertEqual(try state(#"{"code":86005,"data":[],"message":"private"}"#), .rejected)
        XCTAssertEqual(try state(#"{"code":86005,"message":"操作过于频繁"}"#), .tooFrequent)
        XCTAssertEqual(try state(#"{"code":86005,"message":"极验验证失败"}"#), .captchaFailed)
    }
}
