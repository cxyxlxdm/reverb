import Foundation

/// 小宇宙源自动换址(H320)。
///
/// 榜单与搜索拿到的 `feed.xyzfm.space/<短码>` 对非白名单 IP 一律返回 HTML 拦截页,
/// 逐档往种子里补 `aliases` 只能覆盖内置精选,覆盖不了 Apple 榜单 / 用户搜索进来的
/// 任意节目。这里把换源做成**通类能力**:只对小宇宙地址,调用公开的
/// `cgi.getpodcast.xyz/cgi/parse?url=...` 换出 `rssgen.podwise.ai` 的公开 RSS。
///
/// 该接口对 UA / Referer 敏感:默认客户端 UA 会被 Cloudflare 挡掉,必须带浏览器 UA。
/// 它只收到一个**公开 feed 地址**,不带账号、标识符或收听内容(见隐私政策)。
/// 返回值必须落在白名单 host 与路径前缀内,避免把任意地址塞进 feed 抓取链。
final class FeedAliasResolver {
    static let endpoint = "https://cgi.getpodcast.xyz/cgi/parse"
    static let browserUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) " +
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"

    private let lock = NSLock()
    private var cache: [String: String] = [:]
    private let fetch: @Sendable (String, [String: String]) async -> Data?

    /// 注入 fetch 只为单测;生产走 `HTTP.fetch`,超时 shortening 到 12 秒。
    init(fetch: @escaping @Sendable (String, [String: String]) async -> Data? = { url, headers in
        guard let got = await HTTP.fetch(url, headers: headers, timeout: 12), got.code == 200 else {
            return nil
        }
        return got.data
    }) {
        self.fetch = fetch
    }

    /// 只认 `feed.xyzfm.space/<短码>`,其它源一律不碰。
    static func isXyzFeed(_ raw: String) -> Bool {
        guard let u = URL(string: raw),
              let host = u.host?.lowercased(), host == "feed.xyzfm.space" else { return false }
        return !u.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).isEmpty
    }

    /// 只允许 podwise 的 xyz 转接路径:解析接口若哪天返回别的 host,宁可放弃也不跟随。
    static func isAllowedTarget(_ raw: String) -> Bool {
        guard let u = URL(string: raw), u.scheme?.lowercased() == "https",
              let host = u.host?.lowercased() else { return false }
        return host == "rssgen.podwise.ai" && u.path.hasPrefix("/rss/xyz/")
    }

    /// 换址失败返回 nil,调用方把它当作"没有这个候选",不影响主源/种子备用源的原有链路。
    func resolve(_ feedUrl: String) async -> String? {
        guard Self.isXyzFeed(feedUrl) else { return nil }
        lock.lock()
        let cached = cache[feedUrl]
        lock.unlock()
        if let cached { return cached }

        var comps = URLComponents(string: Self.endpoint)
        comps?.queryItems = [URLQueryItem(name: "url", value: feedUrl)]
        guard let endpoint = comps?.string else { return nil }
        let headers = [
            "User-Agent": Self.browserUA,
            "Referer": "https://getpodcast.xyz/",
            "Accept": "application/json,text/plain,*/*"
        ]
        guard let data = await fetch(endpoint, headers),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let code = obj["code"] as? Int, code == 0,
              let rss = obj["rss"] as? String, Self.isAllowedTarget(rss) else { return nil }

        lock.lock()
        cache[feedUrl] = rss
        lock.unlock()
        Log.i("Alias", "xyz feed 自动换址 \(Log.endpoint(feedUrl)) → \(Log.endpoint(rss))")
        return rss
    }
}
