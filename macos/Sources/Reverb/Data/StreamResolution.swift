import Foundation

/// 伪地址（`bilibili://…` / `netease://…`）解析出的可播放直链。
///
/// 播放层原先只认识视频源这一种「起播前现取直链」的形态。音乐链接同样有效期短，
/// 不能写进 `Episode` 随历史或播放态快照落盘，所以把解析结果提成共用类型。
/// `headers` 由音源自己决定：B 站 CDN 缺 UA/Referer 会 403，网易云不需要额外头。
struct StreamResolution {
    let url: String
    let durationSec: Int
    let headers: [String: String]
    let mime: String?

    init(url: String, durationSec: Int = 0, headers: [String: String] = [:], mime: String? = nil) {
        self.url = url
        self.durationSec = durationSec
        self.headers = headers
        self.mime = mime
    }
}
