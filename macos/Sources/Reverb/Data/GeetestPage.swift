import Foundation

/// 仅使用同一次手动验证的完整结果。验证过程中 challenge 可能更新。
struct SmsProof {
    let challenge, validate, seccode: String

    init?(_ body: Any) {
        guard let fields = body as? [String: String], fields["error"] == nil,
              let challenge = fields["challenge"], challenge.wholeMatch(of: #/[a-zA-Z0-9_-]{1,256}/#) != nil,
              let validate = fields["validate"], validate.wholeMatch(of: #/[!-~]{1,512}/#) != nil,
              let seccode = fields["seccode"], seccode.wholeMatch(of: #/[!-~]{1,512}/#) != nil else { return nil }
        self.challenge = challenge
        self.validate = validate
        self.seccode = seccode
    }
}

/// 极验滑块验证页的 HTML。给 WKWebView 加载,用户滑一次后通过 JS 桥
/// 把 challenge / validate / seccode 回调给原生,再交给 B 站短信发送接口。
///
/// 极验是第三方 CAPTCHA,但这里**不接它的 SDK**:只是用系统 WebView 加载官方 H5 页面,
/// 用户在网页里手动完成滑块 —— 与"分享走系统分享"同一类,系统是能力提供方。
/// gt / challenge 由 B 站 captcha 接口下发,token 也来自那里。
enum GeetestPage {
    /// 验证成功时调用 `window.webkit.messageHandlers.geetest.postMessage({challenge, validate, seccode})`;
    /// 加载或初始化失败时 postMessage({error})。
    static func html(gt: String, challenge: String) -> String {
        // 参数来自 B 站接口,可能含引号;塞进 JS 字符串前先转义。
        let g = jsString(gt)
        let c = jsString(challenge)
        return """
        <!DOCTYPE html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
          body{margin:0;font-family:-apple-system,sans-serif;display:flex;
               align-items:center;justify-content:center;min-height:100vh;background:#f7f7f7}
          #cap{width:100%;max-width:320px}
          #msg{color:#888;font-size:13px;text-align:center;margin-top:12px}
        </style></head><body>
        <div><div id="cap"></div><div id="msg">加载验证…</div></div>
        <script src="https://static.geetest.com/static/js/gt.0.4.9.js"></script>
        <script>
        function done(o){
          try{ window.webkit.messageHandlers.geetest.postMessage(o); }catch(e){}
        }
        function fail(){ document.getElementById('msg').textContent='验证加载失败,请重试';
          done({error:'load'}); }
        window.addEventListener('load', function(){
          if (typeof initGeetest !== 'function'){ fail(); return; }
          initGeetest({
            gt: \(g),
            challenge: \(c),
            offline: false,
            new_captcha: true,
            product: 'popup',
            width: '300px',
            lang: 'zh-cn'
          }, function(captchaObj){
            captchaObj.appendTo('#cap');
            document.getElementById('msg').textContent='请完成滑块验证';
            captchaObj.onSuccess(function(){
              var r = captchaObj.getValidate();
              if (!r || !r.geetest_challenge || !r.geetest_validate || !r.geetest_seccode){ fail(); return; }
              done({challenge: r.geetest_challenge,
                    validate: r.geetest_validate,
                    seccode: r.geetest_seccode});
            });
            captchaObj.onError(function(){ fail(); });
          });
        });
        </script></body></html>
        """
    }

    /// 把任意字符串变成安全的 JS 字符串字面量(带双引号)。
    static func jsString(_ s: String) -> String {
        var out = "\""
        for ch in s.unicodeScalars {
            switch ch {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "<": out += "\\u003c"
            default:
                if ch.value < 0x20 { out += String(format: "\\u%04x", ch.value) }
                else { out.unicodeScalars.append(ch) }
            }
        }
        return out + "\""
    }
}
