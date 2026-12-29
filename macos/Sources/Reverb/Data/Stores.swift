import Foundation
import CryptoKit

/// 应用私有目录 + 通用 JSON 读写。持久化到 ~/Library/Application Support/Reverb/。
enum AppSupport {
    static let dir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let d = base.appendingPathComponent("Reverb", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    /// iOS 的 iCloud/电脑备份默认整份带上 Application Support。音频下载、自动缓存、
    /// 封面与逐字稿动辄数百 MB,进备份等于白占用户的 iCloud 空间;而它们全都可以重建,
    /// 丢了最多重下一次。与 Android/鸿蒙的备份白名单同一个口径:**只备份清单与元数据**
    /// (订阅、收藏、历史、下载账本、印记、批注、收听时长、设置),大块可再生文件一律排除。
    ///
    /// macOS 不调用(`#if os(iOS)` 里是空实现):Time Machine 排除项由用户自己管,
    /// 而且 `TimeMachineExclusion` 那类标记会改用户备份策略,不该由 App 单方面决定。
    static func excludeFromBackup(_ url: URL) {
        #if os(iOS)
        var u = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? u.setResourceValues(values)
        #else
        _ = url
        #endif
    }

    static func load<T: Decodable>(_ file: String, as type: T.Type) -> T? {
        let url = dir.appendingPathComponent(file)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    // ── 落盘:去抖 + 离开主线程 ────────────────────────────────────────────────
    //
    // 为什么需要:这些 store 都是 `@MainActor`,而 `save` 原先在主 actor 上
    // **同步**做 `JSONEncoder().encode` + `write(to:)`。播放中每 5 秒
    // `history.updatePosition` 就会整份写回一次 —— 本机实测 history.json **270 KB**;
    // inbox.json 自 2026-10-25 起按三端口径落 300 条(Android 同规模实测 741 KB),
    // 每轮刷新写一次。这些编码与写盘都是主线程上的固定开销。
    // 与鸿蒙那一轮同一个道理(TROUBLESHOOTING H65):去抖要连"生成数据"一起去抖,
    // 只把写盘挪走、编码还留在主线程是没解决问题。
    //
    // 做法:值类型先被闭包捕获(数组是值语义,拷贝即快照),编码与写盘都在后台队列;
    // 同一文件在 debounce 窗口内的多次调用只落最后一次。
    // **代价**:进程被杀时最多丢窗口内的一次写入 —— 所以退出前必须 `flushPending()`
    // (见 `ReverbApp` 的 willTerminate 钩子)。

    private static let ioQueue = DispatchQueue(label: "cn.cxyxl.reverb.appsupport-io", qos: .utility)
    private static let debounce: TimeInterval = 0.4
    private static let lock = NSLock()
    /// 文件名 → 待执行的"编码并写盘";同一文件只保留最新一份
    nonisolated(unsafe) private static var pending: [String: () -> Void] = [:]

    static func save<T: Encodable>(_ file: String, _ value: T, excludeFromBackup: Bool = false) {
        let work: () -> Void = {
            let url = dir.appendingPathComponent(file)
            if let data = try? JSONEncoder().encode(value) {
                try? data.write(to: url, options: .atomic)
                if excludeFromBackup { Self.excludeFromBackup(url) }
            }
        }
        lock.lock()
        pending[file] = work
        lock.unlock()
        ioQueue.asyncAfter(deadline: .now() + debounce) {
            lock.lock()
            let w = pending.removeValue(forKey: file)
            lock.unlock()
            w?()          // 已被更新的那次取走时,这里就是 nil,天然去抖
        }
    }

    /// 立刻把待写内容落盘(同步)。退出前必须调,否则会丢最后一次进度。
    // 固定对象前必须先落盘对象标识，队列中更旧的延迟写不得覆盖新标识。
    static func persistShelf<T: Encodable>(_ file: String, _ value: T) throws {
        try ioQueue.sync {
            lock.lock()
            let prior = pending.removeValue(forKey: file)
            lock.unlock()
            let url = dir.appendingPathComponent(file)
            do {
                try JSONEncoder().encode(value).write(to: url, options: .atomic)
                excludeFromBackup(url)
            } catch { prior?(); throw error }
        }
    }

    static func flushPending() {
        lock.lock()
        let all = pending
        pending.removeAll()
        lock.unlock()
        for (_, w) in all { w() }
        if !all.isEmpty { Log.i("Store", "退出前落盘 \(all.count) 个文件") }
    }
}

/// 本地订阅。
@MainActor final class SubscriptionStore: ObservableObject {
    @Published private(set) var subscriptions: [Podcast]
    init() {
        subscriptions = AppSupport.load("subscriptions.json", as: [Podcast].self) ?? []
        Log.i("Store", "订阅加载 \(subscriptions.count) 条")
    }

    func isSubscribed(_ id: String) -> Bool { subscriptions.contains { $0.id == id } }

    /// 取消订阅时通知外面:私有订阅源的凭据要跟着删(见 `FeedAuthStore` / H253)。
    /// 用回调而不是让本类直接持有 `FeedAuthStore`,是因为本类只该认识"订阅"这一件事,
    /// 而凭据账本与它的生命周期并无从属关系。
    var onRemoved: ((Podcast) -> Void)?

    func toggle(_ p: Podcast) {
        let tombKey = LanSyncTombstones.subscriptionKey(feedUrl: p.feedUrl, id: p.id)
        if let i = subscriptions.firstIndex(where: { $0.id == p.id }) {
            subscriptions.remove(at: i)
            Log.i("Store", "取消订阅 id=\(p.id) title=\"\(p.title)\"")
            NavigationStore.shared.removed([.channel(p.id)])
            onRemoved?(p)
            // 删除墓碑:下一次同步时对端不能把这条再带回来;重新订阅则清掉墓碑。
            LanSyncTombstones.record(LanSyncTombstones.subscriptions, tombKey)
        } else {
            subscriptions.insert(p, at: 0)
            Log.i("Store", "订阅 id=\(p.id) title=\"\(p.title)\"")
            LanSyncTombstones.clear(LanSyncTombstones.subscriptions, tombKey)
        }
        persist()
    }

    func addAll(_ items: [Podcast]) {
        let before = subscriptions.count
        for p in items where !subscriptions.contains(where: { $0.id == p.id }) { subscriptions.append(p) }
        Log.i("Store", "订阅批量合并 +\(subscriptions.count - before)(共 \(subscriptions.count))")
        // 备份恢复与同步并入都是「把外部条目重新加进来」= 重新订阅:不清墓碑的话,下一次同步会再删一遍。
        // 同步路径上走到这里的条目已过 `LanSyncMerge` 的墓碑过滤,这一步对它是空转。
        for p in items {
            LanSyncTombstones.clear(LanSyncTombstones.subscriptions, LanSyncTombstones.subscriptionKey(feedUrl: p.feedUrl, id: p.id))
        }
        persist()
    }
    private func persist() { AppSupport.save("subscriptions.json", subscriptions) }
}

/// 单集收藏,最近置顶。
@MainActor final class FavoriteStore: ObservableObject {
    @Published private(set) var favorites: [Episode]
    init() {
        favorites = AppSupport.load("favorites.json", as: [Episode].self) ?? []
        Log.i("Store", "收藏加载 \(favorites.count) 条")
    }

    func isFavorite(_ id: String) -> Bool { favorites.contains { $0.id == id } }

    func toggle(_ e: Episode) {
        if let i = favorites.firstIndex(where: { $0.id == e.id }) {
            favorites.remove(at: i)
            Log.i("Store", "取消收藏 id=\(e.id) title=\"\(e.title)\"")
            LanSyncTombstones.record(LanSyncTombstones.favorites, e.id)
        } else {
            favorites.insert(e, at: 0)
            Log.i("Store", "收藏 id=\(e.id) title=\"\(e.title)\"")
            LanSyncTombstones.clear(LanSyncTombstones.favorites, e.id)
        }
        persist()
    }

    func addAll(_ items: [Episode]) {
        let before = favorites.count
        for e in items where !favorites.contains(where: { $0.id == e.id }) { favorites.append(e) }
        Log.i("Store", "收藏批量合并 +\(favorites.count - before)(共 \(favorites.count))")
        // 恢复/同步并入 = 重新收藏,清掉墓碑(理由同 SubscriptionStore.addAll)。
        for e in items { LanSyncTombstones.clear(LanSyncTombstones.favorites, e.id) }
        persist()
    }
    private func persist() { AppSupport.save("favorites.json", favorites) }
}

/// 与可见历史分开的续播位置。备份和同步统一采用毫秒。
struct ResumePoint: Codable, Equatable {
    let positionMs: Int
    let durationMs: Int
    let updatedAtMs: Int64

    // 与 Android ShortHash.hex16 相同，避免把可能是私有地址的 episode.id 写入独立进度。
    static func key(_ id: String) -> String {
        SHA256.hash(data: Data(id.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    var isValid: Bool { positionMs > 0 && (durationMs <= 0 || positionMs < durationMs) }
}

extension HistoryEntry {
    var hasResumePoint: Bool { !played && positionMs > 0 && (durationMs <= 0 || positionMs < durationMs) }
}

@MainActor final class HistoryStore: ObservableObject {
    @Published private(set) var history: [HistoryEntry]
    @Published private(set) var resumePoints: [String: ResumePoint]
    private let maxCount = 100
    private let inMemory: Bool

    init(inMemory: Bool = false) {
        self.inMemory = inMemory
        let rows = inMemory ? [] : AppSupport.load("history.json", as: [HistoryEntry].self) ?? []
        history = rows
        var points = inMemory ? [:] : AppSupport.load("resume_points.json", as: [String: ResumePoint].self) ?? [:]
        if !points.isEmpty {
            for row in rows { points.removeValue(forKey: ResumePoint.key(row.id)) }
        }
        resumePoints = points.filter { $0.value.isValid }
    }

    var unfinishedCount: Int { history.filter(\.hasResumePoint).count + resumePoints.count }

    func positionFor(_ id: String) -> Int {
        if let h = history.first(where: { $0.id == id }) { return h.positionMs }
        return resumePoints.isEmpty ? 0 : resumePoints[ResumePoint.key(id)]?.positionMs ?? 0
    }

    func record(_ e: Episode, at now: Double) {
        let existing = history.first { $0.episode.id == e.id }
        let saved = resumePoints.isEmpty ? nil : resumePoints.removeValue(forKey: ResumePoint.key(e.id))
        history.removeAll { $0.episode.id == e.id }
        history.insert(HistoryEntry(episode: e, positionMs: existing?.positionMs ?? saved?.positionMs ?? 0,
                                    durationMs: existing?.durationMs ?? saved?.durationMs ?? 0, updatedAt: now), at: 0)
        if history.count > maxCount { history = Array(history.prefix(maxCount)) }
        persist()
        if saved != nil { persistPoints() }
    }

    func updatePosition(_ id: String, positionMs: Int, durationMs: Int) {
        guard let i = history.firstIndex(where: { $0.episode.id == id }) else {
            // 清历史后正在播放的单集仍可推进进度，但不能重新创建已清掉的历史行。
            guard !resumePoints.isEmpty else { return }
            let key = ResumePoint.key(id)
            guard resumePoints[key] != nil else { return }
            let point = ResumePoint(positionMs: positionMs, durationMs: durationMs,
                                    updatedAtMs: Int64(Date().timeIntervalSince1970 * 1000))
            resumePoints[key] = point.isValid ? point : nil
            persistPoints()
            return
        }
        history[i].positionMs = positionMs
        history[i].durationMs = durationMs
        persist()
    }

    /// 备份恢复用的**批量**合并入口(见 REVIEW-2026-10-25 中-7)。
    ///
    /// 与「逐条 `record`」的差别有两层,第二层才是加它的原因:
    /// ① **合并语义完全相同** —— 同 id 冲突取 `updatedAt` 较新者,平局留在场那一份(不回退进度);
    ///    来入条目胜出时 episode / positionMs / durationMs / played 整体覆盖,与原来
    ///    `record` + `updatePosition` + `markPlayed` 三连的净效果一致。
    /// ② **上限的作用域不同** —— `record` 每插一条就 `prefix(maxCount)` 夹一次并 persist 一次。
    ///    恢复是"一次进来几十上百条",于是每插一条就踢掉表尾一条:
    ///    一份 100 条的备份能把**本机既有历史整批顶掉**(和来入条目的 updatedAt 无关,纯粹是被
    ///    "插入即截断"挤的),同时写盘 100 次(每次都是整份 history.json)。
    ///    这里改成:先在全量集合上合并 → 排一次序 → 截断一次 → 落盘一次。
    ///    「只留最近 100 条」这条上限本身没动,动的是它**在整批之后才生效一次**。
    ///
    /// `record` 原样保留:日常起播走它,那条路径一次只加一条,"插入即截断"在那里是正确行为。
    func mergeForRestore(_ incoming: [HistoryEntry], points: [String: ResumePoint] = [:]) {
        guard !incoming.isEmpty || !points.isEmpty else { return }
        var merged: [String: HistoryEntry] = [:]
        for h in history { merged[h.episode.id] = h }
        for inc in incoming {
            let id = inc.episode.id
            if let cur = merged[id], inc.updatedAt <= cur.updatedAt { continue }
            if !resumePoints.isEmpty {
                let key = ResumePoint.key(id)
                if let point = resumePoints[key], Double(point.updatedAtMs) >= inc.updatedAt * 1000 { continue }
                resumePoints[key] = nil
            }
            merged[id] = inc
        }
        // 对端的独立续播点不产生历史，若本机已有历史，只更新较新的播放位置。
        if !points.isEmpty {
            let visible = Dictionary(merged.keys.map { (ResumePoint.key($0), $0) }, uniquingKeysWith: { a, _ in a })
            for (key, point) in points where point.isValid && key.count == 16 && key.allSatisfy(\.isHexDigit) {
                if let id = visible[key], var row = merged[id] {
                    guard Double(point.updatedAtMs) > row.updatedAt * 1000 else { continue }
                    row.positionMs = point.positionMs
                    row.durationMs = point.durationMs
                    row.played = false
                    row.updatedAt = Double(point.updatedAtMs) / 1000
                    merged[id] = row
                } else if point.updatedAtMs > (resumePoints[key]?.updatedAtMs ?? 0) {
                    resumePoints[key] = point
                }
            }
        }
        // 最近置顶;`sorted(by:)` 是稳定排序,同一时间戳的两条保持它们在各自列表里的原有先后。
        let ordered = merged.values.sorted { $0.updatedAt > $1.updatedAt }
        history = Array(ordered.prefix(maxCount))
        Log.i("Store", "历史批量合并恢复 来入\(incoming.count) 合并后\(merged.count) 保留\(history.count)")
        persistPoints()
        persist()
    }

    /// 是否已播完。
    func isPlayed(_ id: String) -> Bool { history.first { $0.episode.id == id }?.played ?? false }

    /// 标记单集已播完 / 未播完。
    func markPlayed(_ id: String, _ played: Bool) {
        guard let i = history.firstIndex(where: { $0.episode.id == id }) else { return }
        guard history[i].played != played else { return }
        history[i].played = played
        Log.i("Store", "标记\(played ? "已" : "未")播完 id=\(id)")
        persist()
    }

    func clear(onlyPlayed: Bool = false, keepPositions: Bool = false) {
        if onlyPlayed {
            history.removeAll { $0.played }
        } else {
            if keepPositions {
                let now = Int64(Date().timeIntervalSince1970 * 1000)
                var points = resumePoints
                for h in history where h.hasResumePoint {
                    points[ResumePoint.key(h.id)] = ResumePoint(positionMs: h.positionMs,
                        durationMs: h.durationMs, updatedAtMs: now)
                }
                resumePoints = points
            } else {
                resumePoints = [:]
            }
            persistPoints()
            history = []
        }
        persist()
    }

    private func persistPoints() {
        if !inMemory { AppSupport.save("resume_points.json", resumePoints) }
    }

    private func persist() {
        if !inMemory { AppSupport.save("history.json", history) }
    }
}

/// 听觉印记:每集最多一枚,最近置顶。
@MainActor final class StampStore: ObservableObject {
    @Published private(set) var stamps: [Stamp]
    init() {
        stamps = AppSupport.load("stamps.json", as: [Stamp].self) ?? []
        Log.i("Store", "印记加载 \(stamps.count) 条")
    }

    func sealFor(_ episodeId: String) -> String? { stamps.first { $0.episodeId == episodeId }?.seal }

    struct Change: Equatable {
        let saved: Stamp
        let previous: Stamp?
        let index: Int

        func restored(in stamps: [Stamp]) -> [Stamp]? {
            guard stamps.first(where: { $0.episodeId == saved.episodeId }) == saved else { return nil }
            var restored = stamps.filter { $0.episodeId != saved.episodeId }
            if let previous { restored.insert(previous, at: min(index, restored.count)) }
            return restored
        }
    }

    func undo(_ change: Change) {
        guard let restored = change.restored(in: stamps) else { return }
        if change.previous == nil {
            remove(change.saved.episodeId)
        } else {
            stamps = restored
            persist()
        }
    }

    @discardableResult
    func set(episodeId: String, seal: String, title: String, podcastTitle: String, at now: Double) -> Change {
        let index = stamps.firstIndex { $0.episodeId == episodeId }
        let previous = index.map { stamps[$0] }
        stamps.removeAll { $0.episodeId == episodeId }
        stamps.insert(Stamp(episodeId: episodeId, seal: seal, title: title, podcastTitle: podcastTitle, createdAt: now), at: 0)
        Log.i("Store", "设置印记 id=\(episodeId) seal=\(seal)")
        // 盖章=重新添加:清掉删除墓碑,否则同步时会被另一端的旧删除压回去。
        LanSyncTombstones.clear(LanSyncTombstones.stamps, episodeId)
        persist()
        return Change(saved: stamps[0], previous: previous, index: index ?? 0)
    }

    func remove(_ episodeId: String) {
        Log.i("Store", "移除印记 id=\(episodeId)")
        stamps.removeAll { $0.episodeId == episodeId }
        LanSyncTombstones.record(LanSyncTombstones.stamps, episodeId)
        persist()
    }

    func addAll(_ items: [Stamp]) {
        let before = stamps.count
        for s in items where !stamps.contains(where: { $0.episodeId == s.episodeId }) { stamps.append(s) }
        Log.i("Store", "印记批量合并 +\(stamps.count - before)(共 \(stamps.count))")
        // 恢复/同步并入 = 重新盖章,清掉墓碑。
        for s in items { LanSyncTombstones.clear(LanSyncTombstones.stamps, s.episodeId) }
        persist()
    }
    private func persist() { AppSupport.save("stamps.json", stamps) }
}

/// 听觉批注:一集可以有很多条,新写的置顶,落盘 `notes.json`(与 Android / 鸿蒙同格式)。
@MainActor final class NoteStore: ObservableObject {
    @Published private(set) var notes: [EpisodeNote]
    init() {
        // 没有可播音频地址的条目丢掉,而不是留一条"点不动"的批注 ——
        // 列表里躺一条永远播不了的记录,比少一条更让人怀疑是 bug(与另两端同一口径)。
        let all = AppSupport.load("notes.json", as: [EpisodeNote].self) ?? []
        notes = NoteStore.normalize(all.filter { !$0.episode.audioUrl.isEmpty })
        Log.i("Store", "批注加载 \(notes.count) 条" + (all.count > notes.count ? " 丢弃 \(all.count - notes.count) 条无音频" : ""))
    }

    /// 从盘上或备份里读来的批注过一次**归一**:按落笔时刻倒序,并把 `positionMs` 的负值归 0。
    ///
    /// 为什么补在「读盘 + 恢复」这一道:时间线和"点一句跳到那一秒"直接吃这个列表,而
    /// `notes.json` 是**三端共用**的文件 —— 本端的写入点管不住它的前任(另一端写的顺序、
    /// 手工编辑过的内容、系统级云备份还原那种**整份文件覆盖回来**的路径,压根不经过 `addAll`)。
    /// 硬规矩 10 说的"不变式在数据出口一次性保证",对读盘而言那个出口就是这份文件的**入口**。
    /// `Array.sorted` 走的是稳定排序,同一毫秒写下的两条保持原有先后。
    ///
    /// **刻意不套用 `add` 那条「上限夹到该集时长」**:`add` 里那个夹成立,是因为按下"写批注"的
    /// 那一刻手上有播放器实时位置作真值参照;而读盘时唯一可比的是 **RSS 元数据时长** ——
    /// 它是发布方自报的近似值,常常比真实音频短。拿一个近似上限去改写用户早就写下的那一秒,
    /// 比留着那个越界值更糟(界面上的时间戳自己跳了位,而用户无从知道是谁改的)。
    /// 越界值走到播放那一步,由播放器按真实时长夹。与 Android / 鸿蒙同一口径,三端逐字对齐。
    private static func normalize(_ list: [EpisodeNote]) -> [EpisodeNote] {
        list.map { $0.positionMs < 0 ? EpisodeNote(noteId: $0.noteId, episode: $0.episode,
                                                   positionMs: 0, text: $0.text, createdAt: $0.createdAt) : $0 }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// 落一条批注。返回 nil 表示文字为空而放弃(空批注没有意义,还会在列表里成一个无法分辨的空行)。
    ///
    /// `positionMs` 在**这里**夹进 `[0, 该集时长]`:界面上那个时间要能代表"那一秒真的在这一集里"。
    /// 拖进度条与 prepare 之间有个窗口,那一刻播放器给的位置可能是上一集的时长或超出本集的值
    /// —— 硬规矩 10:不变式在数据出口一次性保证,不在渲染侧兜底。
    @discardableResult
    func add(_ e: Episode, positionMs: Int, text: String, at now: Int) -> EpisodeNote? {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return nil }
        let cap = e.durationSec > 0 ? e.durationSec * 1000 : Int.max
        let note = EpisodeNote(noteId: UUID().uuidString, episode: e,
                               positionMs: min(max(positionMs, 0), cap), text: body, createdAt: now)
        notes.insert(note, at: 0)
        Log.i("Store", "批注 add id=\(note.noteId) pos=\(note.positionMs)ms len=\(body.count) total=\(notes.count)")
        // 新批注不可能与旧删除同 id(UUID),这一行只是把"重新添加就清墓碑"的规则补齐。
        LanSyncTombstones.clear(LanSyncTombstones.notes, note.noteId)
        persist()
        return note
    }

    /// 只改正文。保留原时间、排序与跨设备身份，编辑中被删除的批注不复活。
    @discardableResult
    func edit(_ noteId: String, text: String) -> Bool {
        guard let i = notes.firstIndex(where: { $0.noteId == noteId }),
              let revision = Self.edited(notes[i], text: text) else { return false }
        notes[i] = revision
        persist()
        return true
    }

    static func edited(_ original: EpisodeNote, text: String) -> EpisodeNote? {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return nil }
        var copy = original
        copy.text = body
        return copy
    }

    func remove(_ noteId: String) {
        let before = notes.count
        notes.removeAll { $0.noteId == noteId }
        Log.i("Store", "批注 remove id=\(noteId) -\(before - notes.count) 共 \(notes.count)")
        LanSyncTombstones.record(LanSyncTombstones.notes, noteId)
        persist()
    }

    /// 备份恢复:按 `noteId` 去重(同一份备份重复恢复不会写出两份),再走同一条 `normalize`
    /// —— 与 `init()` 一个口径,这样"从备份恢复出来的列表"和"下次冷启动从盘上读到的列表"是同一份内容。
    func addAll(_ items: [EpisodeNote]) {
        let before = notes.count
        for n in items where !notes.contains(where: { $0.noteId == n.noteId }) { notes.append(n) }
        notes = NoteStore.normalize(notes)
        Log.i("Store", "批注批量合并 +\(notes.count - before)(共 \(notes.count))")
        // 恢复/同步并入 = 重新写回这条批注,清掉墓碑。
        for n in items { LanSyncTombstones.clear(LanSyncTombstones.notes, n.noteId) }
        persist()
    }

    private func persist() { AppSupport.save("notes.json", notes) }
}

/// 应用设置(UserDefaults)。theme:0 跟随系统 /1 浅色 /2 深色 /3 纯白。
@MainActor final class SettingsStore: ObservableObject {
    private let d = UserDefaults.standard

    @Published var themeMode: Int { didSet { d.set(themeMode, forKey: "theme_mode") } }
    @Published var accentIndex: Int { didSet { d.set(accentIndex, forKey: "accent_index") } }
    @Published var fontScale: Double { didSet { d.set(fontScale, forKey: "font_scale") } }
    @Published var regionOverride: String { didSet { d.set(regionOverride, forKey: "region_override") } } // "" = 自动
    @Published var defaultSpeed: Double { didSet { d.set(defaultSpeed, forKey: "default_speed") } }
    @Published var skipBackSec: Int { didSet { d.set(skipBackSec, forKey: "skip_back") } }
    @Published var skipForwardSec: Int { didSet { d.set(skipForwardSec, forKey: "skip_fwd") } }
    @Published var contextualRadio: Bool { didSet { d.set(contextualRadio, forKey: "contextual_radio") } }
    /// 以下三格**在本端没有界面**,只为了备份互通而存在:
    ///
    /// - `allowCellularDownload`:桌面没有蜂窝基带,"只能 Wi-Fi 下载"在 Mac 上无从谈起;
    /// - `updatesEnabled`:桌面没有常驻的订阅巡检/通知(追更页是拉取式,打开才刷);
    /// - `subsGrid`:订阅列表/宫格的切换,触屏上才有"切宫格"这个动作,桌面侧本来就没有这一视图开关
    ///   (见 REVIEW-2026-10-25 中-8 补的那一格)。
    ///
    /// 那为什么还存?因为备份 JSON 是三端共用的格式(见 `Data/BackupManager.swift` 顶部注释),
    /// 手机导出 → Mac 恢复 → 再从 Mac 导出回手机 这条路,原先会把这几格**静默抹掉**,
    /// 用户在手机上明明没动过"允许蜂窝下载",换回手机却变了。既然本端无对应行为,
    /// 唯一正确的处理就是**原样带过去**:读进来、存下来、导出时一字不改地写回去。
    @Published var allowCellularDownload: Bool { didSet { d.set(allowCellularDownload, forKey: "allow_cellular_download") } }
    @Published var updatesEnabled: Bool { didSet { d.set(updatesEnabled, forKey: "updates_enabled") } }
    @Published var subsGrid: Bool { didSet { d.set(subsGrid, forKey: "subs_grid") } }
    /// 发现页分类顺序(用户排过的 key 序列)。
    ///
    /// **这一格不是"只存不用"**:1.0.6 起发现页的分类下拉里有「自定义分类排序…」,
    /// 读写都在本端生效(见 `UI/DiscoverView.swift` `CategoryOrderSheet`)。
    /// 空数组 = 从没排过(按原序显示),**不是"恢复默认"** —— 与 Android
    /// `CategoryStore` / 鸿蒙 `CategoryStore` 同一条语义,所以恢复备份时也照这条读:
    /// 空数组不覆盖本机已排过的顺序(见 `BackupManager` 的 `applySettings`)。
    @Published var categoryOrder: [String] { didSet { d.set(categoryOrder, forKey: "category_order") } }
    /// 播放模式**按列**存:key 是 `ListTag` 的值,value 是 `PlayMode` 的 rawValue(ordinal)。
    /// 与 Android 的 `play_mode_map` / 鸿蒙同名同义(见 `PlayMode` 注释与 H119)。
    /// 这里用 dictionary 而不是 Android 那套 "k=v" 字符串集合:UserDefaults 原生支持字典,
    /// 也就不会有 Android 那边「feedUrl 含 `=` 时按最后一个 `=` 切」的读回坑(H118 记过)。
    @Published var playModeByTag: [String: Int] { didSet { d.set(playModeByTag, forKey: "play_mode_map") } }
    /// 回落值:没有列身份的入口(单播、迷你条、发现页)用它。空 tag 不落进上面那张表。
    @Published var playModeDefault: Int { didSet { d.set(playModeDefault, forKey: "play_mode") } }
    /// 语音转文字:开启后播放页出现"转录"轮播页。默认关(需 macOS 26 + 首次下载语言模型)。
    @Published var transcriptionEnabled: Bool { didSet { d.set(transcriptionEnabled, forKey: "transcription_enabled") } }
    /// 功能聚合开关的三格(与 Android `radio_enabled` / `cast_enabled` / `lan_sync_enabled`
    /// 同名同义、同默认 true)。**不进备份 settings 分区**:现有 `transcriptionEnabled` 同样不在,
    /// 保持四端 14 键的跨端契约,不为三个布尔值动一次 schema。
    @Published var radioEnabled: Bool { didSet { d.set(radioEnabled, forKey: "radio_enabled") } }
    @Published var castEnabled: Bool { didSet { d.set(castEnabled, forKey: "cast_enabled") } }
    @Published var lanSyncEnabled: Bool { didSet { d.set(lanSyncEnabled, forKey: "lan_sync_enabled") } }
    /// 是否已同意**当前版本**的隐私政策。
    ///
    /// 存的是「已同意的政策版本」而不是布尔:政策有实质变更时(新增网络访问点、新增权限、
    /// 改变数据用途…)按合规惯例要重新征求一次同意。**与 Android `SettingsStore.PRIVACY_VERSION`
    /// 同一个数,两边一起 +1** —— 手机与桌面说同一种话,不该一端的用户被重问、另一端没有。
    ///
    /// 门控在 `ReverbApp` 的 `PrivacyGate`:未同意时主界面树**根本不构建**,
    /// 发现页那些 `.task` 也就不会去请求 iTunes / fyyd / gpodder(与 Android 同一条理由)。
    ///
    /// 变更历史:1 = 首个版本;2 = 1.0.5(应用内更新带来的 `api.github.com`,桌面端没有这套机制,
    /// 但与手机端同一个数);3 = 1.0.6(视频站接口 `api.bilibili.com`、其 CDN、封面地址与短链);
    /// **4 = 1.0.6 macOS 补上应用内更新** —— 桌面端这时才真的开始请求 `api.github.com`,
    /// 对 macOS 用户来说是新增的网络访问点,按合规口径要重新征求一次。
    /// **5 = 未发版(私有订阅)** —— 不新增网络地址,但新增一类本机保存、并随请求发出去的数据
    /// (某个源的用户名与密码,HTTP Basic,只发给该源自己的主机)。四端同一轮一起 +1:
    /// Android / 鸿蒙从 3 到 4,macOS / iOS 从 4 到 5(它们此前多走了一档)。
    /// **6 = 未发版(跨设备播放交接,2026-11-15)** —— 同步配对后、页面不关闭期间,把当前这一集的
    /// 标题、封面与音频地址、播放位置、播放态与倍速发给对端;一类新的离开本机的数据,不属于原来
    /// 自述的六个备份分区。四端同一轮一起 +1:Android / 鸿蒙 4 → 5,macOS / iOS 5 → 6。
    /// **7 = 未发版(1.0.9 直播电台 + 投播)** —— 新增第三方目录地址 `radio-browser.info`
    /// (搜索词发给它),并在播放页接入系统 AirPlay 选路控件;后者由系统发现与传输,本应用
    /// 不自己扫网。同意页多一段「直播电台与投播」。四端同一轮 +1:Android / 鸿蒙 5 → 6。
    /// **8 = 未发版(1.1.0 搜索历史 + 语音搜索)** —— 新增一类本机数据:搜索历史(最近搜过的词,
    /// 最多 20 条,只存本机、不进备份、不走局域网同步、不上传,可单条删除或一键清空),
    /// 并新增麦克风用途:语音搜索只在用户点按麦克风时录音,识别在本机离线完成,
    /// 录音只活在内存里、用完即丢(NSMicrophoneUsageDescription 已同步改写)。
    /// 同意页多一段「搜索历史与语音搜索」。同轮 Android / 鸿蒙 6 → 7。
    /// **9 = 未发版(1.1.1)** —— 新增网络访问地址:开发者只读静态下载镜像
    /// `cxyxl.cn/reverb/downloads/releases.json` 与同域安装包直链(GitHub 降为兜底),
    /// 以及第三方转接源 `rssgen.podwise.ai` / 音频 CDN `media.xyzcdn.net`
    /// (部分内置精选节目的原始 feed 无法直接读取时才使用)。同意页「联网时」与
    /// 「应用内更新」两段同步改写。同轮 Android / 鸿蒙 7 → 8。
    /// **10 = 未发版(1.1.1,2026-12-05)** —— 自有镜像(cxyxl.cn)成为唯一正式更新服务口径,
    /// 隐私政策与同意页同步改写,四端一起重问。
    /// **11 = 未发版(1.1.2)** —— 逐字稿中英互译:用系统 Translation 框架在本机翻译,
    /// 语言包由**系统**在首次使用时下载(不占我们的包体、不上传给开发者),
    /// 首次使用需要 macOS 15 / iOS 18。同意页「离线语音转文字」那一段补写这一句。
    /// **12 = 未发版(1.1.2)** —— 语音识别模型改为按需下载:Android / 鸿蒙的安装包里
    /// 不再有 228 MB 的模型,首次使用「生成转录」或语音搜索时从本站静态镜像下载一次
    /// (`cxyxl.cn/reverb/models/...`),只下载、只进本机、不上传任何数据。
    /// 本端没有这份模型(Speech 框架的模型由系统下载),但**隐私政策文本是四端共用的一份**,
    /// 按仓库惯例四端一起重问,避免"已同意版本"语义分叉。
    /// 同轮 Android / 鸿蒙 10 → 11。
    /// **13 = 未发版(1.1.4)** —— 关联 B 站账号:扫码成功后把登录 Cookie(`SESSDATA` 等)
    /// 存进本机 `bilibili_auth.json`,不进备份 / 导出 / 日志;新增登录域名
    /// `passport.bilibili.com`,关注 / 动态 / 投稿请求带这份 Cookie,
    /// 关键词搜索与播放仍匿名。同意页新增一段,隐私政策同步。
    /// 同轮 Android / 鸿蒙 11 → 12。
    /// **14 = 未发版(1.1.7)** —— Android / 鸿蒙的端侧翻译模型改为按需下载
    /// (`docs/ON-DEVICE-TRANSLATION.md`):中英双向 Opus-MT 模型(每方向约 246 MB)
    /// 不在安装包里,首次翻译某个语言对时从 `cxyxl.cn/reverb/models/translate-opus-mt-{en,zh}-en/v1/`
    /// 下载一次,请求不携带账号、标识符或逐字稿内容。本端仍用系统 Translation 框架
    /// (语言包由系统下载),但**隐私政策文本是四端共用的一份**,按惯例四端一起重问。
    /// 同轮 Android / 鸿蒙 13 → 14。
    ///
    /// ⚠️ 4 是**唯一一次**桌面比手机先行:Android 自 1.0.5 起就在请求同一个接口,
    /// 它的同意页早就写过这件事,所以 Android / 鸿蒙的 `PRIVACY_VERSION` 当时停在 3 不动 ——
    /// 让手机用户为一件他们已经同意过的事再点一次同意,不是谨慎,是骚扰。
    /// **1.0.7 的直播流没有 +1**:它不引入任何有名有姓的第三方 —— 请求的就是用户自己
    /// 粘贴的那条流地址,与「粘 RSS」同一类,同意页正文早已写明「直接请求发布方或托管方」。
    /// **18 = 未发版(1.1.10)** —— 在线音乐:向 Audius 请求分类/关键词/曲目,
    /// 向 music.163.com 及其接口域请求网易云曲目;同轮 Android 一起 18。
    /// **19 = 未发版(1.1.10)** —— 网易云改用余音原生播放器取流:新增
    /// `interface.music.163.com` 的播放地址请求；扫码登录成功后可把 `MUSIC_U` /
    /// `__csrf` 存进本机 `netease_auth.json`(不进备份 / 导出 / 日志),只发给网易云。
    /// 同轮 Android 18 → 19。
    /// 20 增加本机音乐播放历史，最近 200 首，可单独清空。
    /// 21 网易云登录后预览收藏与歌单、本机关注歌手。
    /// 22 网易云展开时读取公开分类，按需使用登录凭证获取推荐。
    /// 23 打开网易云歌词时按曲目编号匿名请求同步歌词。
    static let privacyVersion = 23
    @Published private(set) var privacyAccepted: Bool
    /// 界面语言。"" = 跟随系统;否则为语言代码(zh-Hans/zh-Hant/en/fr/es)。写入 AppleLanguages,重启后生效。
    @Published var language: String {
        didSet {
            d.set(language, forKey: "app_language")
            if language.isEmpty {
                d.removeObject(forKey: "AppleLanguages")
            } else {
                d.set([language], forKey: "AppleLanguages")
            }
            d.synchronize()
        }
    }

    init() {
        // 清理已下线账号的本地授权，不读取文件内容。
        try? FileManager.default.removeItem(at: AppSupport.dir.appendingPathComponent("spotify_auth.json"))
        for key in ["spotify_client_id", "spotify_pending_verifier", "spotify_pending_state"] {
            d.removeObject(forKey: key)
        }
        themeMode = d.object(forKey: "theme_mode") as? Int ?? 0
        accentIndex = d.object(forKey: "accent_index") as? Int ?? 0
        fontScale = d.object(forKey: "font_scale") as? Double ?? 1.0
        regionOverride = d.string(forKey: "region_override") ?? ""
        defaultSpeed = d.object(forKey: "default_speed") as? Double ?? 1.0
        skipBackSec = d.object(forKey: "skip_back") as? Int ?? 10
        skipForwardSec = d.object(forKey: "skip_fwd") as? Int ?? 30
        contextualRadio = d.object(forKey: "contextual_radio") as? Bool ?? false
        // 这两格**默认关**,与 Android `SettingsStore.kt` / 鸿蒙 `SettingsStore.ets` 同一口径
        // (见 REVIEW-2026-10-25 高-2)。原先这里写的是 `?? true`,注释还自称「初值与另两端同口径」——
        // 那句话是错的:两端都是 false,于是"要和手机默认一致才不篡改备份"这个动机
        // 恰好被写成了反效果:一台从没恢复过手机备份的 Mac 导出的备份(导出弹窗默认全勾含 settings),
        // 拿到 Android 恢复时会**无条件把那两个开关打开**。
        // 默认关不是"桌面用不到所以随便填",而是合规要求:
        // - `updatesEnabled`:政策承诺「仅在你主动开启订阅更新提醒时征求同意」,默认开等于没经同意就去要通知权限;
        // - `allowCellularDownload`:默认开等于替用户在蜂窝网络下花流量。
        // 本端这两格仍然没有界面、只为了「手机 → Mac → 手机」不把手机那侧的设置抹掉(见上方属性注释)。
        allowCellularDownload = d.object(forKey: "allow_cellular_download") as? Bool ?? false
        updatesEnabled = d.object(forKey: "updates_enabled") as? Bool ?? false
        // 与 Android `subs_grid` / 鸿蒙 `Prefs.getBool('subs_grid', false)` 同一初值 false。
        // 本端没有这个开关的界面,这个数只可能是从备份里读回来的,所以初值要跟两端一致 ——
        // 一台从没恢复过备份的 Mac 导出时写 true,等于替手机那侧的用户打开了宫格视图。
        subsGrid = d.object(forKey: "subs_grid") as? Bool ?? false
        categoryOrder = d.stringArray(forKey: "category_order") ?? []
        transcriptionEnabled = Self.featureFlag(d, "transcription_enabled")
        radioEnabled = Self.featureFlag(d, "radio_enabled")
        castEnabled = Self.featureFlag(d, "cast_enabled")
        lanSyncEnabled = Self.featureFlag(d, "lan_sync_enabled")
        language = d.string(forKey: "app_language") ?? ""
        playModeByTag = (d.dictionary(forKey: "play_mode_map") as? [String: Int]) ?? [:]
        playModeDefault = d.object(forKey: "play_mode") as? Int ?? 0
        // 没存过 = 从没同意过(桌面端以前没有这一页,不存在 Android 那条
        // `privacy_accepted` 布尔的老格式要兼容)。
        privacyAccepted = (d.object(forKey: "privacy_version") as? Int ?? 0) >= Self.privacyVersion
    }

    /// 功能聚合开关的读取:持久化的是 Bool;而验收时用启动参数(`-radio_enabled NO`)
    /// 写进 NSArgumentDomain 的是**字符串**,只认 `as? Bool` 会被 `?? true` 静默吃掉
    /// (2026-11-23 真机验收时踩到:四项参数全给 NO,界面仍全开)。字符串也按 bool 语义读。
    private static func featureFlag(_ d: UserDefaults, _ key: String) -> Bool {
        if let b = d.object(forKey: key) as? Bool { return b }
        if let s = d.object(forKey: key) as? String { return (s as NSString).boolValue }
        return true
    }

    /// 同意当前版本的隐私政策。写入后主界面树才第一次构建。
    func acceptPrivacy() {
        d.set(Self.privacyVersion, forKey: "privacy_version")
        privacyAccepted = true
    }

    /// 写某一列的模式。**空 tag 不写这张表** —— 它表示「没有列身份」,走回落那一格。
    func setPlayMode(_ v: Int, for tag: String) {
        if tag.isEmpty { playModeDefault = v; return }
        playModeByTag[tag] = v
    }
}
