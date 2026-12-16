#if os(iOS)
import SwiftUI
import WebKit

/// 极验滑块验证视图(iOS)。与 macOS 版同一套 HTML / JS 桥,只是用 UIViewRepresentable。
struct GeetestViewIOS: UIViewRepresentable {
    let gt: String
    let challenge: String
    let onResult: (String, String) -> Void
    let onError: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let handler = GeetestMessageHandlerIOS()
        context.coordinator.handler = handler
        handler.onResult = onResult
        handler.onError = onError
        config.userContentController.add(handler, name: "geetest")
        config.applicationNameForUserAgent = "Version/17.0 Mobile/15E148 Safari/604.1"
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        context.coordinator.loadedKey = "\(gt)|\(challenge)"
        web.loadHTMLString(GeetestPage.html(gt: gt, challenge: challenge),
                           baseURL: URL(string: "https://passport.bilibili.com/"))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        let key = "\(gt)|\(challenge)"
        if context.coordinator.loadedKey != key {
            context.coordinator.loadedKey = key
            web.loadHTMLString(GeetestPage.html(gt: gt, challenge: challenge),
                               baseURL: URL(string: "https://passport.bilibili.com/"))
        }
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "geetest")
    }

    final class Coordinator {
        var handler: GeetestMessageHandlerIOS?
        var loadedKey: String = ""
    }
}

final class GeetestMessageHandlerIOS: NSObject, WKScriptMessageHandler {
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
