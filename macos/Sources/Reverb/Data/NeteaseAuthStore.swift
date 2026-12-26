import Foundation

/// 网易云账号登录态（只存本机，不进备份、不进局域网同步）。
///
/// 与 B 站账号账本同一套边界：Cookie 只发给网易云自己的接口域，日志不写 Cookie。
/// 没有登录也能搜索和播放免费曲目；登录只用于取得账号本来就有权播放的曲目地址。
@MainActor
final class NeteaseAuthStore: ObservableObject {
    struct Auth: Codable, Equatable {
        var cookie: String
        var userId: String
        var nickname: String
        var savedAt: Date
    }

    private struct Device: Codable {
        var deviceId: String
    }

    private static let fileName = "netease_auth.json"
    private static let deviceFile = "netease_device.json"

    @Published private(set) var auth: Auth?
    let deviceId: String

    init() {
        let authURL = AppSupport.dir.appendingPathComponent(Self.fileName)
        AppSupport.excludeFromBackup(authURL)
        auth = AppSupport.load(Self.fileName, as: Auth.self)
        let saved = AppSupport.load(Self.deviceFile, as: Device.self)?.deviceId
        if let saved, saved.wholeMatch(of: #/[0-9A-Fa-f]{52}/#) != nil {
            deviceId = saved.uppercased()
        } else {
            var rng = SystemRandomNumberGenerator()
            let hex = "0123456789ABCDEF"
            let generated = String((0..<52).map { _ in
                let index = hex.index(hex.startIndex, offsetBy: Int.random(in: 0..<16, using: &rng))
                return hex[index]
            })
            deviceId = generated
            let url = AppSupport.dir.appendingPathComponent(Self.deviceFile)
            if let data = try? JSONEncoder().encode(Device(deviceId: generated)) {
                try? data.write(to: url, options: .atomic)
                AppSupport.excludeFromBackup(url)
            }
        }
    }

    var isLoggedIn: Bool { auth != nil }

    /// 带客户端身份的 Cookie。服务端按这组字段判断客户端类型和可下发的音质。
    func cookieHeader() -> String {
        Self.withIdentity(auth?.cookie ?? "", deviceId: deviceId)
    }

    /// 只带客户端身份、不带登录态的 Cookie；生成登录二维码时用。
    func identityCookie() -> String { Self.withIdentity("", deviceId: deviceId) }

    func save(cookie: String, userId: String, nickname: String) {
        let clean = cookie.split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.contains("=") }
        guard !clean.isEmpty else { return }
        auth = Auth(cookie: clean.joined(separator: "; "), userId: userId.trimmingCharacters(in: .whitespaces),
                    nickname: nickname.trimmingCharacters(in: .whitespaces), savedAt: Date())
        guard let auth else { return }
        let url = AppSupport.dir.appendingPathComponent(Self.fileName)
        if let data = try? JSONEncoder().encode(auth) {
            try? data.write(to: url, options: .atomic)
            AppSupport.excludeFromBackup(url)
        }
        Log.i("NeteaseAuth", "登录成功 user=\(auth.userId) nickname=\(auth.nickname)")
    }

    func clear() {
        guard auth != nil else { return }
        auth = nil
        try? FileManager.default.removeItem(at: AppSupport.dir.appendingPathComponent(Self.fileName))
        Log.i("NeteaseAuth", "退出登录")
    }

    nonisolated static func withIdentity(_ cookie: String, deviceId: String) -> String {
        let identity: [(String, String)] = [
            ("os", "pc"), ("appver", "3.0.6"), ("osver", "10.0.19045"),
            ("channel", "netease"), ("deviceId", deviceId),
            ("buildver", String(Int(Date().timeIntervalSince1970)))
        ]
        var pairs: [(String, String)] = []
        for part in cookie.split(separator: ";") {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = trimmed.split(separator: "=", maxSplits: 1).first.map(String.init) ?? ""
            let value = trimmed.contains("=") ? String(trimmed.split(separator: "=", maxSplits: 1)[1]) : ""
            if !key.isEmpty, !value.isEmpty { pairs.append((key, value)) }
        }
        for (key, value) in identity {
            if let index = pairs.firstIndex(where: { $0.0.caseInsensitiveCompare(key) == .orderedSame }) {
                if key != "deviceId" { pairs[index] = (pairs[index].0, value) }
            } else {
                pairs.append((key, value))
            }
        }
        return pairs.map { "\($0.0)=\($0.1)" }.joined(separator: "; ")
    }
}
