import Foundation

struct NeteaseSong: Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let seconds: Int
    let artwork: String
    let fee: Int
    var artists: [MusicArtist] = []
}

/// 网易云只读接口。搜索、详情、歌单走明文 `/api/`；播放地址走 EAPI。
///
/// 匿名时服务端只给免费曲目整曲，付费/会员曲目回 `freeTrialInfo`。余音不把试听片段
/// 当整曲播放，也不冒充完整时长；扫码登录后，账号本来有权播放的曲目才会拿到整曲地址。
/// 不保存密码、不调用收藏/歌单修改/播放上报等写接口。
@MainActor
final class NeteaseSource {
    static let ua = "Mozilla/5.0 (Windows NT 10.0; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) "
        + "Safari/537.36 Chrome/91.0.4472.164 NeteaseMusicDesktop/3.0.6"

    private let auth: NeteaseAuthStore
    private static let maxResponse = 4 * 1024 * 1024
    private static let maxPlaylist = 500

    init(auth: NeteaseAuthStore) { self.auth = auth }

    struct QrState {
        let code: Int
        let nickname: String
        let avatar: String
    }

    // MARK: - 读写接口

    struct Collection: Identifiable, Equatable {
        let id: String
        let name: String
        let liked: Bool
        let subscribed: Bool
    }

    nonisolated static func collection(_ row: [String: Any], uid: String) -> Collection? {
        let id = string(row["id"])
        guard trackIdMatches(id), let name = (row["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return nil }
        let owner = string(row["userId"] ?? (row["creator"] as? [String: Any])?["userId"])
        let saved = row["subscribed"] as? Bool == true || (!owner.isEmpty && owner != uid)
        return Collection(id: id, name: name, liked: !saved && int(row["specialType"]) == 5, subscribed: saved)
    }

    /// 只在歌词页请求原文，不发送账号 Cookie，不保留响应。
    func lyrics(for ep: Episode) async throws -> String {
        guard let number = Self.trackId(ep.audioUrl), ep.id == "netease-track:" + number else { return "" }
        let data = try await formData("https://music.163.com/api/song/lyric",
            [("id", number), ("lv", "-1"), ("kv", "1"), ("tv", "1")], cookie: "")
        let root = try json(data)
        guard Self.int(root["code"]) == 200 else { throw NeteaseError.badJSON }
        return Self.lyricText(root)
    }

    nonisolated static func lyricText(_ root: [String: Any]) -> String {
        guard root["nolyric"] as? Bool != true, root["uncollected"] as? Bool != true,
              let lrc = root["lrc"] as? [String: Any], let text = lrc["lyric"] as? String,
              text.utf8.count <= 1_048_576 else { return "" }
        return text
    }

    /// 二维码回调可能没有账号编号。只在用户主动打开时核实当前会话，不缓存私人歌单。
    func collections() async throws -> [Collection] {
        guard let session = auth.auth else { throw NeteaseError.http }
        let header = auth.cookieHeader()
        func request(_ path: String, _ fields: [(String, String)]) async throws -> [String: Any] {
            try Task.checkCancellation()
            let data = try await formData("https://music.163.com/api/" + path, fields, cookie: header)
            let root = try json(data)
            guard auth.auth == session, Self.int(root["code"]) == 200 else { throw NeteaseError.http }
            return root
        }
        let account = try await request("nuser/account/get", [])
        let id = Self.string((account["account"] as? [String: Any])?["id"])
        let uid = Self.trackIdMatches(id) ? id : Self.string((account["profile"] as? [String: Any])?["userId"])
        guard Self.trackIdMatches(uid) else { throw NeteaseError.http }
        var items: [Collection] = []
        var seen = Set<String>()
        var offset = 0
        while offset < 10000 {
            let root = try await request("user/playlist", [("uid", uid), ("limit", "200"), ("offset", String(offset))])
            guard let rows = root["playlist"] as? [[String: Any]] else { throw NeteaseError.badJSON }
            let count = items.count
            for row in rows {
                if let item = Self.collection(row, uid: uid), seen.insert(item.id).inserted { items.append(item) }
            }
            guard root["more"] as? Bool == true, items.count > count else { break }
            offset += rows.count
        }
        return items.sorted { $0.liked && !$1.liked }
    }

    struct Selection: Identifiable, Equatable {
        let id: String
        let title: String
        let cover: String
        let count: Int
    }

    private func discover(_ path: String, _ fields: [(String, String)] = []) async throws -> [String: Any] {
        let session = auth.auth
        let root = try json(await formData("https://music.163.com/api/" + path, fields))
        try Task.checkCancellation()
        guard session == auth.auth, Self.int(root["code"]) == 200 else { throw NeteaseError.http }
        return root
    }

    func daily() async throws -> [NeteaseSong] {
        let root = try await discover("v3/discovery/recommend/songs")
        guard let data = root["data"] as? [String: Any], let rows = data["dailySongs"] as? [[String: Any]] else {
            throw NeteaseError.badJSON
        }
        return Self.parseSongs(rows)
    }

    struct Category: Identifiable {
        let id: String
        let tags: [String]
    }

    func categories() async throws -> [Category] {
        let root = try json(await formData("https://music.163.com/api/playlist/catalogue", [], cookie: ""))
        guard Self.int(root["code"]) == 200 else { throw NeteaseError.http }
        return try Self.parseCategories(root)
    }

    nonisolated static func parseCategories(_ root: [String: Any]) throws -> [Category] {
        guard let groups = root["categories"] as? [String: String],
              let rows = root["sub"] as? [[String: Any]] else { throw NeteaseError.badJSON }
        return groups.keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }.compactMap { key in
            var seen = Set<String>()
            let tags: [String] = rows.compactMap { row in
                guard string(row["category"]) == key,
                      let tag = (row["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      (1...64).contains(tag.count), seen.insert(tag).inserted else { return nil }
                return tag
            }
            guard !tags.isEmpty, let name = groups[key] else { return nil }
            return Category(id: name, tags: tags)
        }
    }

    func selections(_ category: String?) async throws -> [Selection] {
        let root: [String: Any]
        if let category {
            root = try await discover("playlist/list", [("cat", category), ("limit", "30"), ("order", "hot"),
                                                       ("offset", "0"), ("total", "true")])
        } else {
            root = try await discover("personalized/playlist", [("limit", "30"), ("total", "true"), ("n", "1000")])
        }
        return try Self.parseSelections(root, category: category)
    }

    nonisolated static func parseSelections(_ root: [String: Any], category: String?) throws -> [Selection] {
        guard category == nil || root["cat"] as? String == category,
              let rows = root[category == nil ? "result" : "playlists"] as? [[String: Any]] else { throw NeteaseError.badJSON }
        var seen = Set<String>()
        return rows.compactMap { row in
            let id = string(row["id"])
            guard trackIdMatches(id), let name = (row["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty, seen.insert(id).inserted else { return nil }
            let url = string(row["coverImgUrl"] ?? row["picUrl"]).components(separatedBy: "?")[0]
            let cover = url.wholeMatch(of: #/https?://p[0-9]+\.music\.126\.net/[^?#\s]+/#) != nil
                ? url.replacingOccurrences(of: "http://", with: "https://") + "?param=200y200" : ""
            return Selection(id: id, title: name, cover: cover, count: max(0, int(row["trackCount"])))
        }
    }

    func search(_ term: String) async throws -> [NeteaseSong] {
        let data = try await formData("https://music.163.com/api/cloudsearch/pc", [
            ("s", term), ("type", "1"), ("limit", "30"), ("offset", "0")
        ])
        let root = try json(data)
        let result = root["result"] as? [String: Any]
        return Self.parseSongs(result?["songs"] as? [[String: Any]] ?? [])
    }

    func song(_ id: String) async throws -> NeteaseSong? {
        guard Self.trackIdMatches(id) else { return nil }
        return try await details([id]).first
    }

    func playlist(_ id: String, limit: Int = 500) async throws -> [NeteaseSong] {
        let bound = min(Self.maxPlaylist, max(1, limit))
        guard Self.trackIdMatches(id) else { return [] }
        let data = try await formData("https://music.163.com/api/v6/playlist/detail", [
            ("id", id), ("n", "0")
        ])
        let root = try json(data)
        guard let playlist = root["playlist"] as? [String: Any] else { return [] }
        var ids: [String] = []
        if let rows = playlist["trackIds"] as? [[String: Any]] {
            for row in rows {
                let trackId = Self.string(row["id"])
                if Self.trackIdMatches(trackId) { ids.append(trackId) }
                if ids.count >= bound { break }
            }
        }
        if ids.isEmpty {
            return Array(Self.parseSongs(playlist["tracks"] as? [[String: Any]] ?? []).prefix(bound))
        }
        return try await details(ids)
    }

    private func details(_ ids: [String]) async throws -> [NeteaseSong] {
        var found: [String: NeteaseSong] = [:]
        for chunk in stride(from: 0, to: ids.count, by: 200).map({ Array(ids[$0..<min($0 + 200, ids.count)]) }) {
            let c = "[\(chunk.map { "{\"id\":\($0)}" }.joined(separator: ","))]"
            let data = try await formData("https://music.163.com/api/v3/song/detail", [("c", c)])
            let root = try json(data)
            for song in Self.parseSongs(root["songs"] as? [[String: Any]] ?? []) where chunk.contains(song.id) {
                found[song.id] = song
            }
        }
        return ids.compactMap { found[$0] }
    }

    // MARK: - 取流

    /// 所有档位都拿不到整曲时返回 nil（无版权、需会员或地区限制）。
    func resolvePlayback(_ audioUrl: String) async -> StreamResolution? {
        guard let id = Self.trackId(audioUrl) else { return nil }
        for level in ["exhigh", "standard"] {
            if let result = await resolveLevel(id, level: level) { return result }
        }
        return nil
    }

    private func resolveLevel(_ id: String, level: String) async -> StreamResolution? {
        let header = "{\"os\":\"pc\",\"appver\":\"3.0.6\",\"osver\":\"10.0.19045\","
            + "\"deviceId\":\"\(auth.deviceId)\",\"requestId\":\"\(Int.random(in: 20_000_000...30_000_000))\"}"
        let payload = "{\"ids\":[\(id)],\"level\":\"\(level)\","
            + "\"encodeType\":\"\(level == "standard" ? "mp3" : "flac")\",\"header\":\(Self.quote(header))}"
        let params = NeteaseCrypto.encryptParams(apiPath: "/api/song/enhance/player/url/v1", payloadJson: payload)
        guard let data = try? await formData(
            "https://interface.music.163.com/eapi/song/enhance/player/url/v1", [("params", params)]
        ), let root = try? json(data),
            let rows = root["data"] as? [[String: Any]], let row = rows.first else { return nil }
        if Self.int(row["code"]) != 200 { return nil }
        guard let url = row["url"] as? String, !url.isEmpty, url != "null" else { return nil }
        if let trial = row["freeTrialInfo"], !(trial is NSNull) { return nil }
        return StreamResolution(url: url)
    }

    // MARK: - 扫码登录

    func qrKey() async -> String? {
        guard let data = try? await formData("https://music.163.com/api/login/qrcode/unikey", [("type", "3")], cookie: auth.identityCookie()),
              let root = try? json(data) else { return nil }
        let key = Self.string(root["unikey"])
        return key.isEmpty ? nil : key
    }

    func qrCheck(_ key: String) async -> QrState? {
        guard let result = try? await postForm(
            "https://music.163.com/api/login/qrcode/client/login", [("key", key), ("type", "3")],
            cookie: auth.identityCookie()
        ), let root = try? json(result.data) else { return nil }
        let code = Self.int(root["code"])
        if code == 803 {
            var pairs: [String: String] = [:]
            if let raw = root["cookie"] as? String { Self.collectCookies(raw, into: &pairs) }
            for (k, v) in result.headers {
                guard "\(k)".caseInsensitiveCompare("Set-Cookie") == .orderedSame else { continue }
                Self.collectCookies("\(v)", into: &pairs)
            }
            let kept = pairs.filter { ["MUSIC_U", "__csrf", "NMTID"].contains($0.key) }
            guard !Task.isCancelled, kept["MUSIC_U"]?.isEmpty == false else { return nil }
            if auth.auth == nil {
                auth.save(cookie: kept.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "; "),
                          userId: Self.string(root["userId"]),
                          nickname: root["nickname"] as? String ?? "")
            }
        }
        return QrState(code: code, nickname: root["nickname"] as? String ?? "",
                       avatar: (root["avatarUrl"] as? String) ?? (root["avatar"] as? String) ?? "")
    }

    // MARK: - 模型

    func episode(_ song: NeteaseSong) -> Episode {
        Episode(id: "netease-track:" + song.id, title: song.title, description: "",
                audioUrl: Self.pseudo(song.id), artworkUrl: song.artwork,
                podcastTitle: song.artist, durationSec: song.seconds, artists: song.artists)
    }

    nonisolated static func pseudo(_ id: String) -> String {
        precondition(trackIdMatches(id))
        return "netease://track/\(id)"
    }

    nonisolated static func isPseudo(_ url: String) -> Bool { url.hasPrefix("netease://track/") }

    nonisolated static func trackId(_ url: String) -> String? {
        guard url.hasPrefix("netease://track/") else { return nil }
        let id = String(url.dropFirst("netease://track/".count))
        return trackIdMatches(id) ? id : nil
    }

    nonisolated private static func trackIdMatches(_ id: String) -> Bool {
        id.wholeMatch(of: #/[1-9][0-9]{0,18}/#) != nil
    }

    nonisolated static func parseSongs(_ rows: [[String: Any]]) -> [NeteaseSong] {
        var songs: [NeteaseSong] = []
        var index: [String: Int] = [:]
        for row in rows {
            let id = string(row["id"])
            guard trackIdMatches(id) else { continue }
            let title = (row["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let artistRows = (row["ar"] as? [[String: Any]]) ?? (row["artists"] as? [[String: Any]]) ?? []
            let artists = artistRows.compactMap { $0["name"] as? String }.filter { !$0.isEmpty }
            let album = (row["al"] as? [String: Any]) ?? (row["album"] as? [String: Any])
            let ms = int(row["dt"]) > 0 ? int(row["dt"]) : int(row["duration"])
            var known = Set<String>()
            let credits = artistRows.compactMap { row -> MusicArtist? in
                guard let artist = MusicArtist(provider: "netease", number: string(row["id"]), name: string(row["name"])),
                      known.insert(artist.id).inserted else { return nil }
                return artist
            }
            let song = NeteaseSong(id: id, title: title, artist: artists.joined(separator: " / "),
                                   seconds: max(0, ms / 1000), artwork: album?["picUrl"] as? String ?? "",
                                   fee: int(row["fee"]), artists: credits)
            // 搜索结果的顺序就是平台给的顺序；用字典收集再 values 会丢这份顺序。
            if let i = index[id] { songs[i] = song } else { index[id] = songs.count; songs.append(song) }
        }
        return songs
    }

    // MARK: - HTTP

    private struct FormResult {
        let data: Data
        let headers: [AnyHashable: Any]
    }

    private func formData(_ urlString: String, _ fields: [(String, String)],
                          cookie: String? = nil) async throws -> Data {
        try await postForm(urlString, fields, cookie: cookie).data
    }

    private func postForm(_ urlString: String, _ fields: [(String, String)],
                          cookie: String? = nil) async throws -> FormResult {
        guard let url = URL(string: urlString) else { throw NeteaseError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.httpBody = fields.map { "\(HTTP.encode($0.0))=\(HTTP.encode($0.1))" }
            .joined(separator: "&").data(using: .utf8)
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.ua, forHTTPHeaderField: "User-Agent")
        request.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
        request.setValue(cookie ?? auth.cookieHeader(), forHTTPHeaderField: "Cookie")
        let (data, response) = try await HTTP.session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NeteaseError.http
        }
        guard data.count <= Self.maxResponse else { throw NeteaseError.tooLarge }
        return FormResult(data: data, headers: http.allHeaderFields)
    }

    private func json(_ data: Data) throws -> [String: Any] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NeteaseError.badJSON
        }
        return root
    }

    // MARK: - 小工具

    private enum NeteaseError: Error { case invalidURL, http, tooLarge, badJSON }

    nonisolated private static func string(_ value: Any?) -> String {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return ""
    }

    nonisolated private static func int(_ value: Any?) -> Int {
        if let n = value as? NSNumber { return n.intValue }
        if let s = value as? String { return Int(s) ?? 0 }
        return 0
    }

    private static func quote(_ raw: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [raw]),
              let wrapped = String(data: data, encoding: .utf8) else { return "\"\"" }
        return String(wrapped.dropFirst().dropLast())
    }

    private static func collectCookies(_ raw: String, into pairs: inout [String: String]) {
        for name in ["MUSIC_U", "__csrf", "NMTID"] {
            guard let range = raw.range(of: "\(name)=") else { continue }
            let tail = raw[range.upperBound...]
            let value = tail.prefix { $0 != ";" && $0 != "," && !$0.isWhitespace }
            if !value.isEmpty { pairs[name] = String(value) }
        }
    }
}
