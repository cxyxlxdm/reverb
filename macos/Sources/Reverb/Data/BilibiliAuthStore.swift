import Foundation

/// B 站扫码登录的本地凭证(两端共用同一份 `bilibili_auth.json`)。
///
/// 三条硬口径(与 Android / 鸿蒙同名文件、同形字段):
///  1. **只存本机,不进备份、不进局域网同步、不上传**。零后端约束不因此破坏 ——
///     这是用户主动关联的外部平台账号,凭证只在这台设备上用。
///  2. **只发给视频站自己的主机。** `cookieHeader()` 只被 `BilibiliSource` 取用,
///     不会进普通 feed / 音频 / 逐字稿的请求头(那条走 `FeedAuthStore`,按主机匹配)。
///  3. **日志只记 mid / uname**,Cookie 一个字符都不写。
///
/// 不存 `refresh_token`:过期就重新扫码,少存一份凭证少一处泄露面。
/// `@MainActor` 与其余本地账本一致 —— UI 要直接观察登录态。
@MainActor
final class BilibiliAuthStore: ObservableObject {
    struct Auth: Codable, Equatable {
        var cookie: String
        var mid: String
        var uname: String
        var face: String
        var savedAt: Date
    }

    private static let fileName = "bilibili_auth.json"

    @Published private(set) var auth: Auth?

    init() {
        let url = AppSupport.dir.appendingPathComponent(Self.fileName)
        // 老版本写出的文件不会因为新代码自动补标记,启动时先修一次。
        AppSupport.excludeFromBackup(url)
        auth = AppSupport.load(Self.fileName, as: Auth.self)
        if auth != nil { Log.i("BiliAuth", "装载本机登录态") }
    }

    /// 需要登录的接口才取这份头;返回的串形如 `SESSDATA=…; bili_jct=…; DedeUserID=…`。
    func cookieHeader() -> String? {
        guard let auth, !auth.cookie.isEmpty else { return nil }
        return auth.cookie
    }

    func currentMid() -> String? {
        guard let auth, !auth.mid.isEmpty else { return nil }
        return auth.mid
    }

    func save(cookie: String, mid: String, uname: String, face: String) {
        guard !cookie.isEmpty, !mid.isEmpty else { return }
        auth = Auth(cookie: cookie, mid: mid, uname: uname, face: face, savedAt: Date())
        // 同步写盘:用户刚扫完码,紧接着就会去点关注列表 —— 进程这会儿被杀掉,
        // 让用户输入一遍口令重新扫码比省这一次写盘糟糕得多。
        let url = AppSupport.dir.appendingPathComponent(Self.fileName)
        if let data = try? JSONEncoder().encode(auth) {
            try? data.write(to: url, options: .atomic)
            AppSupport.excludeFromBackup(url)
        }
        Log.i("BiliAuth", "登录成功 mid=\(mid) uname=\(uname)")
    }

    func clear() {
        guard auth != nil else { return }
        auth = nil
        try? FileManager.default.removeItem(at: AppSupport.dir.appendingPathComponent(Self.fileName))
        Log.i("BiliAuth", "退出登录")
    }
}
