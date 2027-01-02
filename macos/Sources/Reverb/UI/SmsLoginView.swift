import SwiftUI
import WebKit

@MainActor
final class GeetestHandler: NSObject, WKScriptMessageHandler {
    private var onResult: ((SmsProof?) -> Void)?

    init(onResult: @escaping (SmsProof?) -> Void) { self.onResult = onResult }

    func makeWebView(_ captcha: SmsCaptcha) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self, name: "geetest")
        let web = WKWebView(frame: .zero, configuration: config)
        web.loadHTMLString(GeetestPage.html(gt: captcha.gt, challenge: captcha.challenge),
                           baseURL: URL(string: "https://passport.bilibili.com/"))
        return web
    }

    func cancel(_ web: WKWebView) {
        onResult = nil
        web.stopLoading()
        web.configuration.userContentController.removeScriptMessageHandler(forName: "geetest")
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        receive(message.body, isMainFrame: message.frameInfo.isMainFrame)
    }

    func receive(_ body: Any, isMainFrame: Bool) {
        guard isMainFrame else { return }
        let callback = onResult
        onResult = nil
        callback?(SmsProof(body))
    }
}

struct SmsLoginView: View {
    @EnvironmentObject private var env: AppEnvironment
    let onSuccess: () -> Void

    @State private var tel = ""
    @State private var code = ""
    @State private var captcha: SmsCaptcha?
    @State private var captchaKey = ""
    @State private var message = ""
    @State private var pending: Task<Void, Never>?
    @State private var sentAt: Date?
    @State private var remaining = 0

    private var source: BilibiliSource { env.repository.bilibili }
    private var phone: String { tel.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 14) {
            Text(NSLocalizedString("短信验证码登录", comment: "")).font(.headline)

            if let captcha {
                GeetestView(captcha: captcha) { proof in
                    guard pending == nil, self.captcha?.token == captcha.token else { return }
                    guard let proof else {
                        reset(NSLocalizedString("验证加载失败，请重试", comment: ""))
                        return
                    }
                    start { await sendSms(token: captcha.token, proof: proof) }
                }
                .id(captcha.token)
                .frame(minHeight: 180)
                .task(id: captcha.token) {
                    try? await Task.sleep(for: .seconds(180))
                    guard !Task.isCancelled, pending == nil, self.captcha?.token == captcha.token else { return }
                    reset(NSLocalizedString("验证已过期，请重试", comment: ""))
                }
            } else if !captchaKey.isEmpty {
                Text(NSLocalizedString("验证码已发送，请查收短信", comment: ""))
                    .font(.caption).foregroundStyle(.secondary)
                TextField(NSLocalizedString("6 位验证码", comment: ""), text: $code)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    #endif
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button { start { await fetchCaptcha() } } label: {
                        Text(NSLocalizedString("重新发送", comment: "") + (remaining > 0 ? " (\(remaining)s)" : ""))
                    }
                    .disabled(remaining > 0)
                    Button(NSLocalizedString("登录", comment: "")) { start { await login() } }
                        .disabled(!BiliSms.validCode(code))
                }
            } else {
                HStack {
                    Text("+86")
                    TextField(NSLocalizedString("手机号", comment: ""), text: $tel)
                        #if os(iOS)
                        .keyboardType(.phonePad)
                        #endif
                        .textFieldStyle(.roundedBorder)
                }
                Button(NSLocalizedString("下一步", comment: "")) { start { await fetchCaptcha() } }
                    .disabled(!BiliSms.validPhone(phone))
            }
            if captcha != nil || (!captchaKey.isEmpty && remaining == 0) {
                Button(NSLocalizedString("返回", comment: "")) { reset("") }
            }
            if pending != nil { ProgressView().controlSize(.small) }
            if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.secondary) }
        }
        .disabled(pending != nil)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: sentAt) {
            guard let sentAt else { return }
            while !Task.isCancelled {
                let elapsed = Int(Date().timeIntervalSince(sentAt))
                remaining = max(0, 60 - elapsed)
                if elapsed >= 300 && pending == nil {
                    reset(NSLocalizedString("验证码已过期，请重新发送", comment: ""))
                    return
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onDisappear {
            pending?.cancel()
            pending = nil
            reset("")
            tel = ""
        }
    }

    private func reset(_ text: String) {
        captcha = nil
        captchaKey = ""
        code = ""
        sentAt = nil
        remaining = 0
        message = text
    }

    private func start(_ action: @escaping @MainActor () async -> Void) {
        guard pending == nil else { return }
        message = ""
        pending = Task { @MainActor in
            guard !Task.isCancelled else { return }
            await action()
            if !Task.isCancelled { pending = nil }
        }
    }

    private func fetchCaptcha() async {
        let result = await source.smsCaptcha()
        guard !Task.isCancelled else { return }
        guard let result else {
            message = NSLocalizedString("获取验证失败，请重试", comment: "")
            return
        }
        reset("")
        captcha = result
    }

    private func sendSms(token: String, proof: SmsProof) async {
        let result = await source.smsSend(tel: phone, token: token, proof: proof)
        guard !Task.isCancelled else { return }
        captcha = nil
        switch result {
        case .sent(let key):
            captchaKey = key
            sentAt = Date()
            remaining = 60
        case .captchaFailed:
            message = NSLocalizedString("验证未通过，请重试", comment: "")
        case .tooFrequent:
            message = NSLocalizedString("发送太频繁，请稍后再试", comment: "")
        case .rejected:
            message = NSLocalizedString("B 站未确认短信发送，请稍后再试或切换扫码登录。", comment: "") + " (86005)"
        case .error(let e):
            message = NSLocalizedString("发送失败，请重试", comment: "") + " (\(e))"
        }
    }

    private func login() async {
        let result = await source.smsLogin(tel: phone, code: code, captchaKey: captchaKey)
        guard !Task.isCancelled else { return }
        switch result {
        case .success: onSuccess()
        case .wrongCode:
            message = NSLocalizedString("验证码错误，请重试", comment: "")
        case .expired:
            reset(NSLocalizedString("验证码已过期，请重新发送", comment: ""))
        case .error(let e):
            message = NSLocalizedString("登录失败，请重试", comment: "") + " (\(e))"
        }
    }
}
