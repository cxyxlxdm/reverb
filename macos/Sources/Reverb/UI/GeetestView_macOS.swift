#if os(macOS)
import SwiftUI
import WebKit

/// 极验滑块验证视图(macOS)。加载 GeetestPage 生成的 HTML,
/// 用户滑完后经 message handler 回调 validate / seccode。
struct GeetestView: NSViewRepresentable {
    let gt: String
    let challenge: String
    /// 验证成功回调。参数即发短信要用的 seccode(已含 |jordan)。
    let onResult: (String, String) -> Void
    /// 加载/验证失败回调。
    let onError: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onResult: onResult, onError: onError) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let handler = GeetestMessageHandler()
        handler.onResult = onResult
        handler.onError = onError
        config.userContentController.add(handler, name: "geetest")
        // 极验在普通 WKWebView 里会被当无头环境;给一个真实浏览器 UA。
        config.applicationNameForUserAgent = "Version/17.0 Safari/605.1.15"
        let web = WKWebView(frame: .zero, configuration: config)
        context.coordinator.handler = handler
        let html = GeetestPage.html(gt: gt, challenge: challenge)
        web.loadHTMLString(html, baseURL: URL(string: "https://passport.bilibili.com/"))
        return web
    }

    func updateNSView(_ web: WKWebView, context: Context) {
        // gt / challenge 变化时需要重载(换一次验证)。
        let key = "\(gt)|\(challenge)"
        if context.coordinator.loadedKey != key {
            context.coordinator.loadedKey = key
            web.loadHTMLString(GeetestPage.html(gt: gt, challenge: challenge),
                               baseURL: URL(string: "https://passport.bilibili.com/"))
        }
    }

    static func dismantleNSView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "geetest")
    }

    final class Coordinator {
        let onResult: (String, String) -> Void
        let onError: () -> Void
        var handler: GeetestMessageHandler?
        var loadedKey: String = ""
        init(onResult: @escaping (String, String) -> Void, onError: @escaping () -> Void) {
            self.onResult = onResult; self.onError = onError
        }
    }
}

/// WKWebView 的 JS 消息处理器。极验页 postMessage 一个字典。
final class GeetestMessageHandler: NSObject, WKScriptMessageHandler {
    var onResult: ((String, String) -> Void)?
    var onError: (() -> Void)?

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let d = message.body as? [String: Any] else { onError?(); return }
        if let validate = d["validate"] as? String, let seccode = d["seccode"] as? String {
            onResult?(validate, seccode)
        } else {
            onError?()
        }
    }
}
#endif
