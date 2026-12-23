import Foundation
import CryptoKit

/// Spotify Web API 客户端(1.1.9)。与 Android `SpotifySource.kt` / 鸿蒙 `SpotifySource.ets`
/// 同一口径、同一套接口。
///
/// 授权走 OAuth 2.0 授权码 + PKCE(公开客户端,无 client secret),授权页由系统
/// `ASWebAuthenticationSession` 打开,回调地址 `reverb-spotify://callback` 由系统截获。
/// token 只存本机 `spotify_auth.json`,只发给 `accounts.spotify.com` 与 `api.spotify.com`。
///
/// 两条平台边界(不是没做完):
///  1. Client ID 需要每个应用自己的;仓库不内置,未登录时面板里让用户填。
///  2. Spotify Web API 不提供完整单集音频流,单集点击交给系统在 Spotify 打开。
struct SpotifyShow: Identifiable, Hashable {
    let id: String
    let name: String
    let publisher: String
    let description: String
    let imageUrl: String
    let externalUrl: String
}

struct SpotifyEpisode: Identifiable, Hashable {
    let id: String
    let showId: String
    let showName: String
    let title: String
    let description: String
    let releaseDate: String
    let durationSec: Int
    let imageUrl: String
    let externalUrl: String
}

struct SpotifyShowPage {
    let shows: [SpotifyShow]
    let total: Int
    let hasMore: Bool
    let nextOffset: Int
}

struct SpotifyEpisodePage {
    let episodes: [SpotifyEpisode]
    let total: Int
    let hasMore: Bool
    let nextOffset: Int
}

struct SpotifySearchResult {
    let shows: [SpotifyShow]
    let episodes: [SpotifyEpisode]
    let hasMore: Bool
    let nextOffset: Int
}

struct SpotifyAuthRequest {
    let url: URL
    let verifier: String
    let state: String
}

@MainActor
final class SpotifySource {
    static let api = "https://api.spotify.com/v1"
    static let auth = "https://accounts.spotify.com"
    static let redirectUri = "reverb-spotify://callback"
    static let scopes = "user-library-read user-read-private"
    private static let ua = "Reverb/1.1.9"

    private let store: SpotifyAuthStore

    init(store: SpotifyAuthStore) {
        self.store = store
    }

    // MARK: - PKCE 纯函数

    static func newVerifier() -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return String((0..<64).map { _ in alphabet[Int.random(in: 0..<alphabet.count)] })
    }

    static func newState() -> String {
        (0..<32).map { _ in String(format: "%x", Int.random(in: 0..<16)) }.joined()
    }

    /// S256: BASE64URL(SHA-256(verifier)) 无填充。
    static func challenge(_ verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func buildAuthUrl(clientId: String, redirectUri: String = SpotifySource.redirectUri) -> SpotifyAuthRequest? {
        let verifier = newVerifier()
        let state = newState()
        var comps = URLComponents(string: "\(auth)/authorize")
        comps?.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectUri),
            URLQueryItem(name: "scope", value: scopes),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge(verifier))
        ]
        guard let url = comps?.url else { return nil }
        return SpotifyAuthRequest(url: url, verifier: verifier, state: state)
    }

    static func parseCallback(_ url: URL) -> (code: String, state: String, error: String) {
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = comps?.queryItems ?? []
        func val(_ name: String) -> String { items.first { $0.name == name }?.value ?? "" }
        return (val("code"), val("state"), val("error"))
    }

    // MARK: - OAuth

    func beginAuth() -> SpotifyAuthRequest? {
        let id = store.currentClientId()
        guard !id.isEmpty else { return nil }
        return Self.buildAuthUrl(clientId: id)
    }

    func exchangeCode(code: String, verifier: String) async -> Bool {
        let clientId = store.currentClientId()
        guard !clientId.isEmpty, !code.isEmpty, !verifier.isEmpty else { return false }
        let form = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectUri,
            "client_id": clientId,
            "code_verifier": verifier
        ]
        guard let json = await postToken(form) else { return false }
        let access = json["access_token"] as? String ?? ""
        let refresh = json["refresh_token"] as? String ?? ""
        let expires = (json["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        guard !access.isEmpty, !refresh.isEmpty else { return false }
        let profile = await fetchProfileWithToken(access)
        store.saveTokens(
            access: access, refresh: refresh, expiresInSec: expires,
            userId: profile?.userId ?? "", displayName: profile?.displayName ?? "",
            imageUrl: profile?.imageUrl ?? ""
        )
        Log.i("Spotify", "login ok userId=\(profile?.userId ?? "")")
        return true
    }

    private func postToken(_ form: [String: String]) async -> [String: Any]? {
        var req = URLRequest(url: URL(string: "\(Self.auth)/api/token")!)
        req.httpMethod = "POST"
        req.setValue(Self.ua, forHTTPHeaderField: "User-Agent")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = form
            .map { "\($0.key)=\(urlEncode($0.value))" }
            .sorted()
            .joined(separator: "&")
            .data(using: .utf8)
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(code), !data.isEmpty else {
                Log.w("Spotify", "token http \(code)")
                return nil
            }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            Log.w("Spotify", "token error")
            return nil
        }
    }

    private func urlEncode(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .rfc3986) ?? s
    }

    struct Profile {
        let userId: String
        let displayName: String
        let imageUrl: String
    }

    private func fetchProfileWithToken(_ access: String) async -> Profile? {
        guard let json = await getJsonWithToken("\(Self.api)/me", token: access) else { return nil }
        return parseProfile(json)
    }

    private func parseProfile(_ json: [String: Any]) -> Profile {
        let id = json["id"] as? String ?? ""
        let name = (json["display_name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? id
        let img = ((json["images"] as? [[String: Any]])?.first?["url"] as? String) ?? ""
        return Profile(userId: id, displayName: name, imageUrl: img)
    }

    func fetchProfile() async -> Profile? {
        guard let json = await getJson("\(Self.api)/me") else { return nil }
        return parseProfile(json)
    }

    /// 返回可用 access token;过期 / 强制刷新时用 refresh_token 换一份。失败清空登录态。
    private func ensureAccessToken(force: Bool = false) async -> String? {
        guard let auth = store.auth else { return nil }
        if !force, !auth.accessToken.isEmpty, auth.expiresAt.timeIntervalSinceNow > 60 {
            return auth.accessToken
        }
        let clientId = store.currentClientId()
        guard !clientId.isEmpty, !auth.refreshToken.isEmpty else { return nil }
        let json = await postToken([
            "grant_type": "refresh_token",
            "refresh_token": auth.refreshToken,
            "client_id": clientId
        ])
        let access = json?["access_token"] as? String ?? ""
        guard !access.isEmpty else {
            Log.w("Spotify", "refresh failed")
            store.clear()
            return nil
        }
        store.updateTokens(
            access: access,
            refresh: json?["refresh_token"] as? String,
            expiresInSec: (json?["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        )
        return access
    }

    private func getJsonWithToken(_ url: String, token: String) async -> [String: Any]? {
        guard let u = URL(string: url) else { return nil }
        var req = URLRequest(url: u)
        req.setValue(Self.ua, forHTTPHeaderField: "User-Agent")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(code), !data.isEmpty else { return nil }
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch {
            return nil
        }
    }

    private func getJson(_ url: String) async -> [String: Any]? {
        for attempt in 0..<2 {
            guard let token = await ensureAccessToken(force: attempt > 0) else { return nil }
            guard let u = URL(string: url) else { return nil }
            var req = URLRequest(url: u)
            req.setValue(Self.ua, forHTTPHeaderField: "User-Agent")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 401 && attempt == 0 { continue }
                guard (200...299).contains(code), !data.isEmpty else {
                    Log.w("Spotify", "http \(code) endpoint=\(Log.endpoint(url))")
                    return nil
                }
                return try JSONSerialization.jsonObject(with: data) as? [String: Any]
            } catch {
                Log.w("Spotify", "http error endpoint=\(Log.endpoint(url))")
                return nil
            }
        }
        return nil
    }

    // MARK: - 接口

    /// 收藏的节目(我的关注)。limit 上限 50,offset 翻页。
    func fetchSavedShows(offset: Int = 0, limit: Int = 50) async -> SpotifyShowPage? {
        guard let root = await getJson("\(Self.api)/me/shows?limit=\(limit)&offset=\(offset)") else { return nil }
        let items = root["items"] as? [[String: Any]] ?? []
        let shows = items.compactMap { ($0["show"] as? [String: Any]).flatMap { parseShow($0) } }
        let total = (root["total"] as? NSNumber)?.intValue ?? shows.count
        let hasMore = !(root["next"] as? String ?? "").isEmpty && !shows.isEmpty
        Log.i("Spotify", "saved shows offset=\(offset) count=\(shows.count) total=\(total)")
        return SpotifyShowPage(shows: shows, total: total > 0 ? total : shows.count,
                               hasMore: hasMore, nextOffset: hasMore ? offset + shows.count : -1)
    }

    /// 某档节目的一页单集(按发布时间倒序)。
    func fetchShowEpisodes(showId: String, showName: String = "", offset: Int = 0, limit: Int = 20) async -> SpotifyEpisodePage? {
        guard !showId.isEmpty else { return nil }
        let url = "\(Self.api)/shows/\(showId)/episodes?limit=\(limit)&offset=\(offset)&market=from_token"
        guard let root = await getJson(url) else { return nil }
        let items = root["items"] as? [[String: Any]] ?? []
        let fallback = SpotifyShow(id: showId, name: showName, publisher: "", description: "",
                                   imageUrl: "", externalUrl: "https://open.spotify.com/show/\(showId)")
        let out = items.compactMap { parseEpisode($0, fallback: fallback) }
        let total = (root["total"] as? NSNumber)?.intValue ?? out.count
        let hasMore = !(root["next"] as? String ?? "").isEmpty && !out.isEmpty
        return SpotifyEpisodePage(episodes: out, total: total > 0 ? total : out.count,
                                  hasMore: hasMore, nextOffset: hasMore ? offset + out.count : -1)
    }

    /// 最新动态:收藏节目各取最近两集,按发布日期倒序合并(Spotify 没有关注动态流接口)。
    func fetchLatestFeed(limitShows: Int = 60) async -> [SpotifyEpisode] {
        var shows: [SpotifyShow] = []
        var offset = 0
        while shows.count < limitShows {
            guard let page = await fetchSavedShows(offset: offset, limit: 50) else { break }
            shows.append(contentsOf: page.shows)
            if !page.hasMore || page.shows.isEmpty { break }
            offset = page.nextOffset
        }
        let picked = Array(shows.prefix(limitShows))
        guard !picked.isEmpty else { return [] }
        var lists: [[SpotifyEpisode]] = []
        // 4 路一批并发,避免一次把接口打爆;单档失败跳过。
        for batchStart in stride(from: 0, to: picked.count, by: 4) {
            let batch = Array(picked[batchStart..<min(batchStart + 4, picked.count)])
            let results = await withTaskGroup(of: [SpotifyEpisode].self) { group -> [[SpotifyEpisode]] in
                for show in batch {
                    group.addTask { @MainActor in
                        let p = await self.fetchShowEpisodes(showId: show.id, showName: show.name, offset: 0, limit: 2)
                        return p?.episodes ?? []
                    }
                }
                var out: [[SpotifyEpisode]] = []
                for await list in group { out.append(list) }
                return out
            }
            lists.append(contentsOf: results)
        }
        var seen = Set<String>()
        let merged = lists.flatMap { $0 }
            .sorted { $0.releaseDate > $1.releaseDate }
            .filter { seen.insert($0.id).inserted }
        Log.i("Spotify", "latest feed shows=\(picked.count) episodes=\(merged.count)")
        return merged
    }

    func search(query: String, offset: Int = 0) async -> SpotifySearchResult? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return SpotifySearchResult(shows: [], episodes: [], hasMore: false, nextOffset: -1) }
        let url = "\(Self.api)/search?q=\(urlEncode(q))&type=show,episode&limit=20&offset=\(offset)"
        guard let root = await getJson(url) else { return nil }
        let showsObj = root["shows"] as? [String: Any] ?? [:]
        let epsObj = root["episodes"] as? [String: Any] ?? [:]
        let shows = ((showsObj["items"] as? [[String: Any]]) ?? []).compactMap { parseShow($0) }
        let episodes = ((epsObj["items"] as? [[String: Any]]) ?? []).compactMap { parseEpisode($0, fallback: nil) }
        let hasMore = !(showsObj["next"] as? String ?? "").isEmpty || !(epsObj["next"] as? String ?? "").isEmpty
        let any = !shows.isEmpty || !episodes.isEmpty
        Log.i("Spotify", "search shows=\(shows.count) episodes=\(episodes.count) hasMore=\(hasMore)")
        return SpotifySearchResult(shows: shows, episodes: episodes,
                                   hasMore: hasMore && any, nextOffset: hasMore ? offset + 20 : -1)
    }

    // MARK: - 解析

    private func parseShow(_ o: [String: Any]) -> SpotifyShow? {
        let id = o["id"] as? String ?? ""
        guard !id.isEmpty else { return nil }
        let img = ((o["images"] as? [[String: Any]])?.first?["url"] as? String) ?? ""
        let ext0 = ((o["external_urls"] as? [String: Any])?["spotify"] as? String) ?? ""
        let ext = ext0.isEmpty ? "https://open.spotify.com/show/\(id)" : ext0
        return SpotifyShow(
            id: id,
            name: o["name"] as? String ?? "",
            publisher: o["publisher"] as? String ?? "",
            description: o["description"] as? String ?? "",
            imageUrl: img,
            externalUrl: ext
        )
    }

    private func parseEpisode(_ o: [String: Any], fallback: SpotifyShow?) -> SpotifyEpisode? {
        let id = o["id"] as? String ?? ""
        guard !id.isEmpty else { return nil }
        let show = o["show"] as? [String: Any]
        let showId = (show?["id"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallback?.id ?? ""
        let showName = (show?["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallback?.name ?? ""
        var img = ((o["images"] as? [[String: Any]])?.first?["url"] as? String) ?? ""
        if img.isEmpty {
            img = ((show?["images"] as? [[String: Any]])?.first?["url"] as? String) ?? ""
        }
        if img.isEmpty { img = fallback?.imageUrl ?? "" }
        let ext0 = ((o["external_urls"] as? [String: Any])?["spotify"] as? String) ?? ""
        let ext = ext0.isEmpty ? "https://open.spotify.com/episode/\(id)" : ext0
        let ms = (o["duration_ms"] as? NSNumber)?.doubleValue ?? 0
        return SpotifyEpisode(
            id: id,
            showId: showId,
            showName: showName,
            title: o["name"] as? String ?? "",
            description: o["description"] as? String ?? "",
            releaseDate: o["release_date"] as? String ?? "",
            durationSec: Int(ms / 1000),
            imageUrl: img,
            externalUrl: ext
        )
    }
}

private extension CharacterSet {
    static let rfc3986 = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
