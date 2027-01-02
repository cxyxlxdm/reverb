#if os(iOS)
import SwiftUI
import WebKit

struct GeetestView: UIViewRepresentable {
    let captcha: SmsCaptcha
    let onResult: (SmsProof?) -> Void

    func makeCoordinator() -> GeetestHandler { GeetestHandler(onResult: onResult) }

    func makeUIView(context: Context) -> WKWebView {
        context.coordinator.makeWebView(captcha)
    }

    // 父视图按 token 切换实例，普通 SwiftUI 更新不应重新载入验证页。
    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: GeetestHandler) {
        coordinator.cancel(web)
    }
}
#endif
