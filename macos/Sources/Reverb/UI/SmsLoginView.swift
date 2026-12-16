import SwiftUI

/// 短信验证码登录面板。三步:手机号 → 极验滑块 → 填验证码。
/// 与扫码登录并列,由 `BilibiliFollowSheet` 的登录方式切换进入。
struct SmsLoginView: View {
    @EnvironmentObject private var env: AppEnvironment
    /// 登录成功回调(面板据此切到已登录态)。
    let onSuccess: () -> Void

    @State private var tel = ""
    @State private var code = ""
    @State private var captcha: SmsCaptcha?
    @State private var captchaKey = ""
    @State private var stage: Stage = .phone
    @State private var message = ""
    @State private var busy = false

    private enum Stage { case phone, slider, code }

    private var source: BilibiliSource { env.repository.bilibili }

    var body: some View {
        VStack(spacing: 14) {
            Text(NSLocalizedString("短信验证码登录", comment: "短信登录标题"))
                .font(.headline)

            switch stage {
            case .phone:
                TextField(NSLocalizedString("手机号", comment: ""), text: $tel)
                    #if os(iOS)
                    .keyboardType(.phonePad)
                    .textFieldStyle(.roundedBorder)
                    #else
                    .textFieldStyle(.roundedBorder)
                    #endif
                Button(NSLocalizedString("下一步", comment: "")) {
                    Task { await fetchCaptcha() }
                }
                .disabled(tel.count < 11 || busy)
            case .slider:
                if let c = captcha {
                    #if os(macOS)
                    GeetestView(gt: c.gt, challenge: c.challenge,
                                onResult: { validate, seccode in
                                    Task { await sendSms(validate: validate, seccode: seccode) }
                                }, onError: {
                                    message = NSLocalizedString("验证加载失败，请重试", comment: "")
                                })
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .border(Color.secondary.opacity(0.3))
                    #else
                    GeetestViewIOS(gt: c.gt, challenge: c.challenge,
                                   onResult: { validate, seccode in
                                       Task { await sendSms(validate: validate, seccode: seccode) }
                                   }, onError: {
                                       message = NSLocalizedString("验证加载失败，请重试", comment: "")
                                   })
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .border(Color.secondary.opacity(0.3))
                    #endif
                }
            case .code:
                Text(NSLocalizedString("验证码已发送，请查收短信", comment: ""))
                    .font(.caption).foregroundStyle(.secondary)
                TextField(NSLocalizedString("6 位验证码", comment: ""), text: $code)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button(NSLocalizedString("重新发送", comment: "")) {
                        Task { await fetchCaptcha() }
                    }
                    .disabled(busy)
                    Button(NSLocalizedString("登录", comment: "")) {
                        Task { await login() }
                    }
                    .disabled(code.count < 6 || busy)
                }
            }

            if busy { ProgressView().controlSize(.small) }
            if !message.isEmpty {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func fetchCaptcha() async {
        busy = true
        message = ""
        code = ""
        captchaKey = ""
        if let c = await source.smsCaptcha() {
            captcha = c
            stage = .slider
        } else {
            message = NSLocalizedString("获取验证失败，请重试", comment: "")
        }
        busy = false
    }

    private func sendSms(validate: String, seccode: String) async {
        guard var c = captcha else { return }
        busy = true
        c.validate = validate
        c.seccode = seccode.isEmpty ? "\(validate)|jordan" : seccode
        captcha = c
        let result = await source.smsSend(tel: tel, captcha: c)
        switch result {
        case .sent(let key):
            captchaKey = key
            stage = .code
            message = ""
        case .captchaFailed:
            message = NSLocalizedString("验证未通过，请重试", comment: "")
        case .tooFrequent:
            message = NSLocalizedString("发送太频繁，请稍后再试", comment: "")
        case .error(let e):
            message = NSLocalizedString("发送失败，请重试", comment: "") + " (\(e))"
        }
        busy = false
    }

    private func login() async {
        busy = true
        let result = await source.smsLogin(tel: tel, code: code, captchaKey: captchaKey)
        switch result {
        case .success:
            message = ""
            onSuccess()
        case .wrongCode:
            message = NSLocalizedString("验证码错误或已过期", comment: "")
        case .expired:
            message = NSLocalizedString("验证码已过期，请重新发送", comment: "")
        case .error(let e):
            message = NSLocalizedString("登录失败，请重试", comment: "") + " (\(e))"
        }
        busy = false
    }
}
