import Foundation
import Combine

/// Spotify 账号登录态(`spotify_auth.json`,1.1.9)。与 Android / 鸿蒙同名文件、同形字段。
///
/// 三条硬口径(同 `BilibiliAuthStore`):
///  1. **只存本机,不进备份、不进局域网同步、不上传**。
///  2. **只发给 Spotify 自己的接口域**(`accounts.spotify.com` / `api.spotify.com`),
///     由 `SpotifySource` 取用。
///  3. **日志只记 userId / displayName**,access / refresh token 一个字符都不写。
///
/// Client ID 是公开的 OAuth 应用标识(不是机密),存 `UserDefaults` 的
/// `spotify_client_id`,退出登录不丢;授权请求的 PKCE verifier / state 也先落这里,
/// 浏览器授权期间应用可能被系统回收。
@MainActor
final class SpotifyAuthStore: ObservableObject {
    struct Auth: Codable, Equatable {
        var accessToken: String
        var refreshToken: String
        var expiresAt: Date
        var userId: String
        var displayName: String
        var imageUrl: String
        var savedAt: Date
    }

    private static let fileName = "spotify_auth.json"
    private static let keyClientId = "spotify_client_id"
    private static let keyPendingVerifier = "spotify_pending_verifier"
    private static let keyPendingState = "spotify_pending_state"

    /// 可选的构建期内置 Client ID(公开标识)。留空时由用户在面板里填写。
    static let defaultClientId = ""

    @Published private(set) var auth: Auth?
    @Published private(set) var clientId: String

    private let defaults = UserDefaults.standard

    init() {
        let url = AppSupport.dir.appendingPathComponent(Self.fileName)
        AppSupport.excludeFromBackup(url)
        auth = AppSupport.load(Self.fileName, as: Auth.self)
        clientId = (defaults.string(forKey: Self.keyClientId) ?? "").trimmingCharacters(in: .whitespaces)
        if auth != nil { Log.i("SpotifyAuth", "装载本机登录态") }
    }

    var isLoggedIn: Bool { auth != nil }

    func currentClientId() -> String {
        let v = clientId.trimmingCharacters(in: .whitespaces)
        return v.isEmpty ? Self.defaultClientId : v
    }

    func saveClientId(_ id: String) {
        let v = id.trimmingCharacters(in: .whitespaces)
        clientId = v
        defaults.set(v, forKey: Self.keyClientId)
    }

    func savePending(verifier: String, state: String) {
        defaults.set(verifier, forKey: Self.keyPendingVerifier)
        defaults.set(state, forKey: Self.keyPendingState)
    }

    func pendingVerifier() -> String { defaults.string(forKey: Self.keyPendingVerifier) ?? "" }
    func pendingState() -> String { defaults.string(forKey: Self.keyPendingState) ?? "" }

    func clearPending() {
        defaults.removeObject(forKey: Self.keyPendingVerifier)
        defaults.removeObject(forKey: Self.keyPendingState)
    }

    func saveTokens(access: String, refresh: String, expiresInSec: TimeInterval,
                    userId: String, displayName: String, imageUrl: String) {
        guard !access.isEmpty, !refresh.isEmpty else { return }
        let a = Auth(
            accessToken: access.trimmingCharacters(in: .whitespaces),
            refreshToken: refresh.trimmingCharacters(in: .whitespaces),
            expiresAt: Date().addingTimeInterval(max(0, expiresInSec)),
            userId: userId,
            displayName: displayName,
            imageUrl: imageUrl,
            savedAt: Date()
        )
        auth = a
        persist(a)
        Log.i("SpotifyAuth", "登录成功 userId=\(userId) name=\(displayName)")
    }

    func updateTokens(access: String, refresh: String?, expiresInSec: TimeInterval) {
        guard var a = auth, !access.isEmpty else { return }
        a.accessToken = access.trimmingCharacters(in: .whitespaces)
        if let refresh, !refresh.isEmpty { a.refreshToken = refresh.trimmingCharacters(in: .whitespaces) }
        a.expiresAt = Date().addingTimeInterval(max(0, expiresInSec))
        a.savedAt = Date()
        auth = a
        persist(a)
    }

    func clear() {
        guard auth != nil else { return }
        auth = nil
        try? FileManager.default.removeItem(at: AppSupport.dir.appendingPathComponent(Self.fileName))
        Log.i("SpotifyAuth", "退出登录")
    }

    private func persist(_ a: Auth) {
        let url = AppSupport.dir.appendingPathComponent(Self.fileName)
        if let data = try? JSONEncoder().encode(a) {
            try? data.write(to: url, options: .atomic)
            AppSupport.excludeFromBackup(url)
        }
    }
}
