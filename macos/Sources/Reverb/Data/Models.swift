import Foundation

/// 一档播客节目(频道)。
struct Podcast: Codable, Identifiable, Hashable {
    var id: String            // Apple collectionId,或 feedUrl(RSS 直接导入时)
    var title: String
    var author: String
    var artworkUrl: String
    var feedUrl: String
    var description: String = ""
    var genre: String = ""
    var isPaid: Bool = false
    var fundingUrl: String = ""
    var fundingLabel: String = ""
    /// 同一节目的备用 RSS 地址,按优先级排序(可达源在前)。
    /// 由种子清单的 `altFeeds` 读入;主源被判定为平台拦截时按此顺序逐个重试(见 H311)。
    /// 默认空数组,旧缓存/备份解码仍兼容(见下方自定义 init(from:))。
    var altFeeds: [String] = []
}

// 自定义解码放在 extension:写在类型体内会吞掉成员初始化器(H86 同一个坑)。
// 每个键都 decodeIfPresent —— Podcast 会被写进订阅/备份/榜单缓存/推荐缓存,
// 旧文件没有 altFeeds,缺一个键就整份解码失败会让老用户冷启动丢订阅。
extension Podcast {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        artworkUrl = try c.decodeIfPresent(String.self, forKey: .artworkUrl) ?? ""
        feedUrl = try c.decodeIfPresent(String.self, forKey: .feedUrl) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        genre = try c.decodeIfPresent(String.self, forKey: .genre) ?? ""
        isPaid = try c.decodeIfPresent(Bool.self, forKey: .isPaid) ?? false
        fundingUrl = try c.decodeIfPresent(String.self, forKey: .fundingUrl) ?? ""
        fundingLabel = try c.decodeIfPresent(String.self, forKey: .fundingLabel) ?? ""
        altFeeds = try c.decodeIfPresent([String].self, forKey: .altFeeds) ?? []
    }
}

struct MusicArtist: Codable, Hashable, Identifiable {
    let id: String
    let name: String

    init?(provider: String, number: String, name: String) {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.count <= 120,
              provider == "netease" ? number.wholeMatch(of: #/[1-9][0-9]{0,18}/#) != nil :
                  provider == "audius" && number.wholeMatch(of: #/[A-Za-z0-9_-]{1,64}/#) != nil else { return nil }
        id = provider + ":" + number
        self.name = value
    }
}

/// 播客中的一集。audioUrl 为 RSS enclosure 中发布方的原始直链。
struct Episode: Codable, Identifiable, Hashable {
    var id: String            // guid,缺失时回退为 audioUrl
    var title: String
    var description: String
    var audioUrl: String
    var artworkUrl: String
    var podcastTitle: String
    var durationSec: Int = 0
    var pubDate: String = ""
    var feedUrl: String = ""   // 所属频道的 RSS 地址,用于从播放页跳转频道主页
    /// 直播流(用户直接粘进搜索框的音频流地址,**没有 RSS、没有时长、不可回退**)。
    ///
    /// 它不是"一集节目",只是一条正在播的流:缓存、下载、历史、收听时长、断点续播、
    /// 已播标记、队列自动跳过 —— 一律不参与(见 PlayerController 里以 isLive 为闸的几处)。
    /// 落盘时也刻意不存 current(与电台同口径):流地址隔天多半已经失效。
    var isLive: Bool = false
    /// 发布方自己提供的逐字稿(Podcasting 2.0 的 `podcast:transcript`)。
    /// 空串 = 这一集没有官方稿,界面才退回本机识别。字段名与 Android / 鸿蒙同义同名
    /// (Android `EpisodeJson` 一直在备份里写 `transcriptUrl`)。
    var transcriptUrl: String = ""
    /// feed 里声明的 MIME 类型。**只当提示**:同一条链接标错 type 很常见,
    /// 真正用哪种解析器由内容嗅探决定(见 `TranscriptFetcher.parse`)。
    /// 这一键桌面独有(Android `EpisodeJson` 不存),所以缺省必须能解成空串。
    var transcriptType: String = ""
    /// 发布方给的**章节表**地址(Podcasting 2.0 `podcast:chapters`,指向一份 JSON 章表)。
    /// 空串 = 这一集没有章表 ⇒ 播放页**不出现**章节入口(与 Android / 鸿蒙同一口径)。
    /// 与 `transcriptUrl` 一样会被写进历史 / 下载 / 批注 / 播放态 —— 每处复制都要带上,
    /// 漏一处就静默丢(Android 2026-11-11 装机验收抓到过)。
    var chaptersUrl: String = ""
    /// 章表的 MIME,目前只认 JSON(`application/json+chapters` / `application/json`)
    var chaptersType: String = ""
    // 仅在在线结果和歌单视图中使用，不把歌手元数据写进播客备份。
    var artists: [MusicArtist] = []

    enum CodingKeys: String, CodingKey {
        case id, title, description, audioUrl, artworkUrl, podcastTitle
        case durationSec, pubDate, feedUrl, isLive, transcriptUrl, transcriptType
        case chaptersUrl, chaptersType
    }
}

// 自定义解码必须放在 extension:写在类型体内会吞掉成员初始化器(H86 同一个坑)。
extension Episode {
    var isOnlineMusic: Bool { id.hasPrefix("audius-track:") || id.hasPrefix("netease-track:") }
    var isNeteaseMusic: Bool { id.hasPrefix("netease-track:") }
    var isMusic: Bool { isOnlineMusic || id.hasPrefix("local-music:") }

    /// 逐键 `decodeIfPresent`:Episode 会被写进历史 / 下载 / 批注 / 播放态 / 备份,
    /// 而旧文件(以及鸿蒙早期版本)没有 `transcriptUrl` / `transcriptType`。
    /// Swift 合成解码里「字段有默认值」**不等于「键可缺省」**,一个缺键就会让整份
    /// 历史或备份解码失败 —— 这条教训已经用 H86 付过一次学费。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        description = (try? c.decode(String.self, forKey: .description)) ?? ""
        audioUrl = (try? c.decode(String.self, forKey: .audioUrl)) ?? ""
        artworkUrl = (try? c.decode(String.self, forKey: .artworkUrl)) ?? ""
        podcastTitle = (try? c.decode(String.self, forKey: .podcastTitle)) ?? ""
        durationSec = (try? c.decode(Int.self, forKey: .durationSec)) ?? 0
        pubDate = (try? c.decode(String.self, forKey: .pubDate)) ?? ""
        feedUrl = (try? c.decode(String.self, forKey: .feedUrl)) ?? ""
        // 缺键必须解成 false:历史 / 下载 / 备份里都是旧文件,而 isLive 只要一集都不该冒出来
        isLive = (try? c.decode(Bool.self, forKey: .isLive)) ?? false
        transcriptUrl = (try? c.decode(String.self, forKey: .transcriptUrl)) ?? ""
        transcriptType = (try? c.decode(String.self, forKey: .transcriptType)) ?? ""
        chaptersUrl = (try? c.decode(String.self, forKey: .chaptersUrl)) ?? ""
        chaptersType = (try? c.decode(String.self, forKey: .chaptersType)) ?? ""
    }
}

/// 发布方给的一章(Podcasting 2.0 `podcast:chapters` 的 JSON 表)。
///
/// `startMs` 是**这一章从哪一秒开始**,不是区间:一章一直延续到下一章开头,
/// 最后一章延续到结尾。所以章表只需要起点,结束时刻由列表本身决定。
///
/// **不变式:按 `startMs` 严格递增且 ≥0**(在解析出口保证,不在渲染侧兜底 ——
/// 渲染找当前章用的是「从后往前找第一个 `startMs <= now`」,只在单调时才正确,硬规矩 10)。
/// 字段名与 Android / 鸿蒙同名,缓存 JSON 的字段形状也一致。
struct Chapter: Codable, Hashable {
    var startMs: Int
    var title: String
    var imageUrl: String = ""
    var url: String = ""
}

/// 解析 RSS 后的结果:频道元信息 + 分集列表。
struct FeedResult {
    var podcast: Podcast
    var episodes: [Episode]
}

/// 播放历史一条。
struct HistoryEntry: Codable, Identifiable, Hashable {
    var episode: Episode
    var positionMs: Int
    var durationMs: Int
    var updatedAt: Double     // 时间戳(秒)
    var played: Bool = false  // 是否已播完(自然播放到结尾,或手动标记)
    var id: String { episode.id }

    enum CodingKeys: String, CodingKey { case episode, positionMs, durationMs, updatedAt, played }
}

// 自定义解码必须放在 extension:写在类型体内会**吞掉成员初始化器**,
// 而 Stores.record() 等处仍在用 `HistoryEntry(episode:…:)` 逐参构造(H86)。
extension HistoryEntry {
    /// 见 H86:
    /// ① Swift 合成解码里「有默认值」不等于「键可缺省」,Android 旧版导出的历史
    ///    没有 played 键,曾让整份备份解码失败、恢复静默无效 —— 这里逐键 decodeIfPresent;
    /// ② Android 备份的 updatedAt 是毫秒,本端口径是秒,在此统一归一(阈值 1e11,
    ///    毫秒级时间戳远大于它,而秒级时间戳到 5138 年都够不着)。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        episode = try c.decode(Episode.self, forKey: .episode)
        positionMs = (try? c.decode(Int.self, forKey: .positionMs)) ?? 0
        durationMs = (try? c.decode(Int.self, forKey: .durationMs)) ?? 0
        var ts = (try? c.decode(Double.self, forKey: .updatedAt)) ?? 0
        if ts > 100_000_000_000 { ts /= 1000 }
        updatedAt = ts
        played = (try? c.decode(Bool.self, forKey: .played)) ?? false
    }
}

/// 单个频道的累计收听时长(累计"实际播放过的内容毫秒")。
/// key 为频道键:feedUrl 非空时用它,否则回退频道名。
///
/// 时长**按设备分账**存放于 perDevice(设备ID → 毫秒),展示值为各设备之和。
/// 这样备份恢复的合并规则可取「按设备取 max」而非相加,重复恢复同一份备份不会重复统计
/// (等价于 G-Counter CRDT);跨设备恢复则天然把两台的时长加总。
struct ChannelListen: Codable, Identifiable, Hashable {
    var key: String
    var title: String
    var artworkUrl: String
    var feedUrl: String
    var perDevice: [String: Int] = [:]
    var id: String { key }

    /// 展示用总时长 = 各设备之和。
    var listenedMs: Int { perDevice.values.reduce(0, +) }

    enum CodingKeys: String, CodingKey { case key, title, artworkUrl, feedUrl, perDevice, listenedMs }

    init(key: String, title: String, artworkUrl: String, feedUrl: String, perDevice: [String: Int] = [:]) {
        self.key = key; self.title = title; self.artworkUrl = artworkUrl
        self.feedUrl = feedUrl; self.perDevice = perDevice
    }

    /// 兼容旧格式:无 perDevice 时,把扁平的 listenedMs 归入 legacyFlatMs,由 store 迁移到本机名下。
    var legacyFlatMs: Int = 0

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decode(String.self, forKey: .key)
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        artworkUrl = (try? c.decode(String.self, forKey: .artworkUrl)) ?? ""
        feedUrl = (try? c.decode(String.self, forKey: .feedUrl)) ?? ""
        if let pd = try? c.decode([String: Int].self, forKey: .perDevice), !pd.isEmpty {
            perDevice = pd
        } else {
            perDevice = [:]
            legacyFlatMs = (try? c.decode(Int.self, forKey: .listenedMs)) ?? 0
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(key, forKey: .key)
        try c.encode(title, forKey: .title)
        try c.encode(artworkUrl, forKey: .artworkUrl)
        try c.encode(feedUrl, forKey: .feedUrl)
        try c.encode(perDevice, forKey: .perDevice)
        try c.encode(listenedMs, forKey: .listenedMs)   // 便于人读/旧版本兼容读取
    }
}

/// 一枚听觉印记。
struct Stamp: Codable, Identifiable, Hashable {
    var episodeId: String
    var seal: String
    var title: String
    var podcastTitle: String
    var createdAt: Double
    var id: String { episodeId }
}

/// 一条听觉批注:**某一集的某一秒 + 自己写的一句话**。
///
/// 落盘格式与 Android `EpisodeNote` / 鸿蒙 `EpisodeNote` 逐字同构(三端共用同一份 `notes.json`):
/// `{noteId, positionMs, text, createdAt, episode:{…整条快照}}`。两条口径都不是随手定的:
/// ① **自有 id 叫 `noteId` 而不是 `id`** —— 内嵌的 `episode` 体里已经有一个 `id`(= guid,
///    全仓按它查历史进度与下载状态)。摊平在同一个对象里时后写的键会静默盖掉先写的,
///    读回来还看不出写坏了(见 H127)。
/// ② **存整条快照而不是 `episodeId` 引用** —— 零后端、无云同步,发布方从 RSS 删了旧集就无处找回,
///    引用式存储的"点回那一秒"会永久失效且用户没有自救入口。
struct EpisodeNote: Codable, Identifiable, Hashable {
    var noteId: String
    var episode: Episode
    /// 那一秒,毫秒(字段名带单位是刻意的,见 H86)
    var positionMs: Int
    var text: String
    /// 落笔时刻,毫秒。**跟本端 Stamp / HistoryEntry 的「秒」口径不一致是有意为之**:
    /// 这一份文件三端共用、时间线按它排序,而三端写入点实测都是毫秒
    /// (Android `System.currentTimeMillis()`、鸿蒙 `Date.now()`、此处 `timeIntervalSince1970 * 1000`)。
    /// **不做秒/毫秒归一**:没有任何一端写秒,加了只会把真正的单位 bug 悄悄吃掉 ——
    /// 真要改口径,按硬规矩 11 加版本号让旧数据作废,而不是在解码侧兜住。
    var createdAt: Int
    var id: String { noteId }

    enum CodingKeys: String, CodingKey { case noteId, episode, positionMs, text, createdAt }

    init(noteId: String, episode: Episode, positionMs: Int, text: String, createdAt: Int) {
        self.noteId = noteId; self.episode = episode
        self.positionMs = positionMs; self.text = text; self.createdAt = createdAt
    }
}

// 自定义解码必须放在 extension:写在类型体内会**吞掉成员初始化器**(同 HistoryEntry,H86)。
extension EpisodeNote {
    /// 逐键 `decodeIfPresent`:备份 JSON 是跨端边界,任何一个非可选键缺失都会让
    /// **整份** notes 解码失败、恢复静默无效(H86 就是这个坑)。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        episode = (try? c.decode(Episode.self, forKey: .episode))
            ?? Episode(id: "", title: "", description: "", audioUrl: "", artworkUrl: "", podcastTitle: "")
        positionMs = (try? c.decode(Int.self, forKey: .positionMs)) ?? 0
        text = (try? c.decode(String.self, forKey: .text)) ?? ""
        let ts = (try? c.decode(Int.self, forKey: .createdAt)) ?? 0
        createdAt = ts
        // noteId 缺失时给一个确定性的兜底,而不是留空串 ——
        // 空 id 让"删除哪一条"无从分辨,列表里就会有一条删不掉的记录。
        let raw = (try? c.decode(String.self, forKey: .noteId)) ?? ""
        noteId = raw.isEmpty ? "legacy-\(ts)" : raw
    }
}

// 早期备份可能没有日期。保留印记，不能让一条缺字段的记录使整份数组解码失败。
extension Stamp {
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        self.init(episodeId: try fields.decode(String.self, forKey: .episodeId),
                  seal: try fields.decode(String.self, forKey: .seal),
                  title: try fields.decode(String.self, forKey: .title),
                  podcastTitle: try fields.decodeIfPresent(String.self, forKey: .podcastTitle) ?? "",
                  createdAt: try fields.decodeIfPresent(Double.self, forKey: .createdAt) ?? 0)
    }
}
