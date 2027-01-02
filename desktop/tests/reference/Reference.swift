import AppKit
import SwiftUI

// A real NSHostingView is required for the native pickers, scrolling and images.
// Only the app's content area is captured, with its macOS toolbar excluded.
@main @MainActor
enum Reference {
    static var showLyrics = false
    static let guideCues = [(0, "正在播放余音内置引导音频"), (1000, "高亮会跟随播放进度"),
                            (3500, "点击这一行可以回听"), (5000, "也可以拖动下方的进度条"),
                            (9000, "时间标记支持毫秒精度"), (15000, "暂停时高亮会留在当前行"),
                            (22000, "切换曲目后仍会停留在歌词页"), (28000, "即将自动播放下一首")]
    static var musicTab = 0
    static var codeEntry = false
    static var pinned = false
    static var query = ""
    static var results: [Episode] = []
    static var tags: [NeteaseSource.Category]?

    // 单独渲染 NavigationLink 时 SwiftUI 会把卡片置灰。提供与音阁相同的导航目标类型。
    static func navigable<V: View>(_ page: V) -> some View {
        NavigationStack {
            page.navigationDestination(for: DesktopPage.self) { _ in EmptyView() }
        }.environment(\.columnActive, false)
    }

    static func main() throws {
        let vars = ProcessInfo.processInfo.environment
        precondition(vars["GITHUB_ACTIONS"] == "true" && vars["REVERB_RUNNER_KIND"] == "github-hosted")
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.appearance = NSAppearance(named: .aqua)
        app.finishLaunching()
        let env = AppEnvironment()
        let out = URL(fileURLWithPath: CommandLine.arguments[1])
        precondition(env.subscriptions.subscriptions.isEmpty && env.history.history.isEmpty)
        func capture<V: View>(_ name: String, _ page: V, _ width: Int, _ height: Int) throws {
            NSLog("Rendering %@", name)
            let root = page
                .environmentObject(env).environmentObject(env.player).environmentObject(env.settings)
                .environmentObject(env.downloads).environmentObject(env.downloadManager)
                .environmentObject(env.listenStats)
                .tint(Theme.accent(env.settings.accentIndex))
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .frame(width: CGFloat(width), height: CGFloat(height))
                .background(Color(nsColor: .windowBackgroundColor))
            let view = NSHostingView(rootView: root)
            let rect = NSRect(x: 0, y: 0, width: width, height: height)
            let window = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = view
            window.orderFrontRegardless()
            // Advance only once the real ScrollViewReader has loaded its rows.
            // This mirrors the first time update of the second track in continuous.js.
            if name.hasSuffix("-lyrics") {
                RunLoop.main.run(until: Date().addingTimeInterval(0.45))
                env.player.offlineTick(1000)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(name.hasSuffix("-lyrics") ? 2.0 : 0.45))
            view.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let png = bitmap.representation(using: .png, properties: [:])!
            precondition(png.count > 2500, "Empty capture " + name)
            try png.write(to: out.appendingPathComponent(name + ".png"))
            print(name, bitmap.pixelsWide, bitmap.pixelsHigh, png.count)
            window.orderOut(nil)
        }
        func episode(_ i: Int, _ title: String, _ duration: Int, _ show: String) -> Episode {
            let url = "https://example.invalid/\(i).wav"
            return Episode(id: url, title: title, description: "", audioUrl: url, artworkUrl: "",
                           podcastTitle: show, durationSec: duration, feedUrl: "https://example.invalid/sample")
        }
        let feed = Podcast(id: "sample", title: "余音手记", author: "", artworkUrl: "",
                           feedUrl: "https://example.invalid/sample")
        for (os, width, height) in [("linux", 1240, 808), ("windows", 994, 638)] {
            try capture(os + "-stats-empty", ListenStatsView(), width, height)
            try capture(os + "-inbox-empty", InboxView(onDiscover: {}), width, height)
            try capture(os + "-stamps-empty", FootprintView(), width, height)
            for (name, section) in [("subscriptions", LibraryView.Section.subscriptions), ("favorites", .favorites),
                                    ("downloads", .downloads), ("recent", .history), ("notes", .notes)] {
                try capture(os + "-" + name + "-empty",
                            LibrarySectionPage(segment: section, historyRange: .constant(.all)), width-209, height)
            }
        }
        env.subscriptions.addAll([feed])
        env.inbox.fixture([], [feed])
        try capture("linux-inbox-unavailable", InboxView(onDiscover: {}), 1240, 808)
        try capture("windows-inbox-unavailable", InboxView(onDiscover: {}), 994, 638)
        env.listenStats.merge([("岛屿来信",7200000),("声音日记",3600000),("城市漫游",1800000),("",60000)]
            .enumerated().map { index, row in
                ChannelListen(key: String(index), title: row.0, artworkUrl: "", feedUrl: "", perDevice: ["fixture":row.1])
            })
        env.player.setSpeed(1.5)
        env.inbox.fixture([episode(0, "春天的第一封信", 360, "窗边闲谈"), episode(1, "雨声里的老书店", 540, "城市漫游"),
                           episode(2, "早班电车上的十分钟", 900, "岛屿来信"), episode(3, "沿着海岸，听风穿过松林", 1200, "岛屿来信"),
                           episode(4, "海边的日落", 1620, "声音日记")], [feed])
        try capture("fit-time", referenceBudget(), 470, 570)
        let names = ["清晨的街道", "听一场雨", "山谷里的回声", "夜晚的风"]
        let items = (0..<64).map { i -> Episode in
            var e = episode(i, i < 4 ? names[i] : "收听笔记 \(i+1)", 1080+i*300, feed.title)
            e.pubDate = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 1787616000-Double(i)*86400))
            return e
        }
        env.inbox.fixture(items, [feed])
        env.favorites.addAll(Array(items.prefix(4)))
        for i in [3,2,1] { env.downloads.add(items[i], localPath: "/nonexistent") }
        for i in [0,1,3,2] { env.history.record(items[i], at: Date().timeIntervalSince1970) }
        for (os, width, height) in [("linux", 1240, 808), ("windows", 994, 638)] {
            try capture(os + "-stats-channel", ListenStatsView(), width, height)
            try capture(os + "-list-inbox", InboxView(onDiscover: {}), width, height)
            for (name, section) in [("favorites", LibraryView.Section.favorites), ("downloads", .downloads), ("recent", .history)] {
                try capture(os + "-list-" + name,
                            LibrarySectionPage(segment: section, historyRange: .constant(.all)), width-209, height)
            }
        }
        // Exercise the real local-only availability check without starting
        // either transport. The second note intentionally has no local file.
        let guide = episode(401, "沿着海岸，听风穿过松林", 30, "岛屿来信")
        let talk = episode(402, "春天的第一封信", 900, "声音日记")
        env.downloads.add(guide, localPath: CommandLine.arguments[2])
        let first = env.notes.add(guide, positionMs: 6000, text: "听到这里，再回去听一次开头。", at: 1)!
        let unavailable = env.notes.add(talk, positionMs: 412000, text: "记录这一段关于城市声音的对话", at: 2)!
        let last = env.notes.add(guide, positionMs: 13000,
            text: "在熟悉的路上停一会儿，留意平常没有听见的声音。潮水退去以后，沙滩上还留着一串脚印。", at: 3)!
        let selected = [unavailable.noteId, first.noteId, last.noteId]
        for (os, width, height) in [("linux", 1240, 808), ("windows", 994, 638)] {
            let notes = LibrarySectionPage(segment: .notes, historyRange: .constant(.all))
            try capture(os + "-notes-list", navigable(notes), width-209, height)
        }
        try capture("notes-pick", referenceReplay(selected), 460, 500)
        for id in selected { env.notes.remove(id) }
        env.downloads.remove(guide.id)
        // Same illustrative metadata as preview/catalog.js, without fetching media.
        let videos = [("海风从哪里来？沿着潮汐散步", "海岸观察室"), ("声音日记 · 一场山间的雨", "林间电台"),
                      ("沿河漫游，黄昏的街角", "慢速城市"), ("寻访旧城里的手艺人", "风物志"),
                      ("在家搭一间小小的录音室", "轻舟工作室")].enumerated().map { i, row in
            episode(100+i, row.0, 1300+93*i, row.1)
        }
        let artists = ["星野来信", "云层之间", "湖畔三重奏", "远山", "散步的人"]
        let titles = ["天亮前的车站", "松针与露水", "午后慢行", "屋檐听雨", "小岛来信", "十月的林荫道", "晚风停靠"]
        let songs: [Episode] = titles.enumerated().map { i, title in
            Episode(id: "netease-track:\(100+i)", title: title, description: "",
                    audioUrl: "netease://track/\(100+i)", artworkUrl: "",
                    podcastTitle: artists[i % artists.count], durationSec: 192+7*i)
        }
        let lists = ["通勤 · 清晨的第一班车", "专注 · 午后书房", "晚安 · 安静的夜航"]
        for song in songs.prefix(3).reversed() { MusicShelf.shared.record(song) }
        try capture("music-login", NeteaseLoginView(), 360, 400)
        try capture("bili-login", BilibiliFollowSheet(offlineQR: "https://example.invalid/preview/3"), 420, 440)
        try capture("bili-sms", BilibiliFollowSheet(offlineVideos: videos, sms: true), 420, 440)
        codeEntry = true
        try capture("bili-code", BilibiliFollowSheet(offlineVideos: videos, sms: true), 420, 440)
        codeEntry = false
        let sizes = [("linux", 1240, 808), ("windows", 994, 638)]
        for (os, width, height) in sizes {
            try capture(os + "-bilibili", BilibiliFollowSheet(offlineVideos: videos), width-209, height)
            let creator = BiliUser(mid: "750", uname: "海岸观察室", face: "", sign: "")
            let uploads = [videos[0], episode(199, videos[0].title, 1300, creator.uname)]
            try capture(os + "-bili-uploads", navigable(BilibiliFollowSheet(offlineCreator: creator, uploads: uploads)),
                        width, height)
            let reading = LibraryReading()
            reading.videoTab = 1
            try capture(os + "-bili-search", BilibiliFollowSheet(offlineVideos: videos, search: "城市")
                .environment(\.libraryReading, reading), width-209, height)
            // providers.js retains the restored podcast bar from the upgrade test.
            try capture(os + "-netease", navigable(MusicDiscovery(offlineSongs: songs)), width, height-84)
            for personal in [false, true] {
                let names = personal ? lists + [String(repeating: "晨间收听与傍晚散步", count: 10)] : lists
                let page = MusicDiscovery(offlineLists: names, personal: personal)
                try capture(os + (personal ? "-music-cloud" : "-music-recommended"), navigable(page), width, height)
            }
        }
        func music(_ name: String, page: Int = 0, filter: String = "*") throws {
            for (os, width, height) in sizes {
                let reading = LibraryReading()
                musicTab = page
                reading.netEase = name != "music-audius"
                reading.musicPage = page
                reading.musicFilter = filter
                let store = NavigationStore.shared
                store.remember(page, scene: store.value.activeScene)
                let view = MusicLibraryView().environment(\.libraryReading, reading)
                try capture(os + "-" + name, navigable(view), width-209, name == "local-empty" ? height-84 : height)
            }
        }
        try music("music-home")
        try music("music-audius")
        tags = [.init(id: "风格", tags: ["流行", "民谣", "古典", "爵士"]),
                .init(id: "场景", tags: ["清晨", "旅行", "学习", "夜晚"])]
        try music("music-genres")
        tags = nil
        query = "星野"
        results = songs.filter { $0.podcastTitle.contains(query) }
        try music("music-search")
        query = ""
        results = []
        try music("local-empty", page: 1)
        for song in songs.reversed() { MusicShelf.shared.record(song) }
        MusicShelf.shared.toggle(songs[2])
        try music("music-history", page: 2, filter: "history")
        MusicShelf.shared.assign(songs[0], to: ["安静的夜晚", "午后书房", "清晨散步"])
        try music("music-mine", page: 2, filter: "list/安静的夜晚")
        for song in songs[1...2] { MusicShelf.shared.assign(song, to: ["清晨散步"]) }
        guard let id = MusicShelf.shared.data.listIDs?["清晨散步"] else { fatalError("missing playlist") }
        let route = NavRoute("playlist:" + id)
        var layout = NavigationStore.shared.value
        layout.scene.add(route)
        try NavigationStore.shared.commit(layout)
        try music("music-pin", page: 2, filter: "list/清晨散步")
        for (os, width, height) in sizes {
            let view = PinnedDestination(route: route)
            try capture(os + "-music-pinned", navigable(view), width, height)
        }
        for (os, width, height) in sizes {
            try capture(os + "-privacy", PrivacyConsentView(), width, height)
        }
        try capture("preferences", SettingsView(), 520, 680)
        try capture("about", AboutView(), 520, 680)
        try capture("licenses", LicensesView(), 520, 680)
        // Use only metadata. The live marker uses the same inert playback
        // state as the mini player, without resolving a stream.
        func directory(_ titles: [String]) -> [Station] {
            titles.enumerated().map { i, name in
                Station(id: "rb:fixture\(i)", name: name, url: "https://example.invalid/live\(i)",
                        country: "CN", source: Station.sourceDirectory)
            }
        }
        let results = directory(["城市电台", "城市之夜"])
        let hot = directory(["晨间新闻", "声音漫游", "周末访谈"])
        var saved = results[0]
        // SwiftUI List requires unique identities across sections, even when URLs match.
        saved.id = "local:fixture"
        saved.name = "城市之声"
        saved.logo = "https://example.invalid/logo.png"
        saved.group = "talk"
        precondition(env.stations.add(saved) && !env.stations.seedStations().isEmpty)
        try capture("radio-edit", RadioEditorView(existing: saved), 460, 344)
        for (os, width, height) in sizes {
            let reading = LibraryReading()
            reading.radioQuery = "城市"
            reading.radioResults = results
            try capture(os + "-radio-search", RadioView(offlinePopular: hot)
                .environment(\.libraryReading, reading), width-209, height)
        }
        let live = Episode(id: "live:" + saved.url, title: saved.name, description: "",
                           audioUrl: saved.url, artworkUrl: saved.logo, podcastTitle: "直播",
                           durationSec: 0, pubDate: "", feedUrl: "", isLive: true)
        env.player.offlinePlayback(live, at: 0)
        for (os, width, height) in sizes {
            try capture(os + "-radio-home", RadioView(offlinePopular: hot), width-209, height-84)
        }
        let marked = episode(203, "沿着海岸，听风穿过松林", 30, "岛屿来信")
        env.player.offlinePlayback(marked, at: 11)
        env.chapters.offlineChapters(marked)
        for second in [6, 13] {
            precondition(env.notes.add(marked, positionMs: second * 1000, text: "测试批注", at: second) != nil)
        }
        for (os, width, _) in sizes {
            try capture(os + "-notes-marks", NowPlayingBar(onExpand: {}), width, 88)
        }
        env.player.offlineQueue(songs)
        try capture("music-queue", MusicQueueSheet(), 480, 540)
        for (os, width, height) in sizes {
            env.player.offlinePlayback(episode(202, "山谷里的回声", 120, "余音手记"), at: 35)
            try capture(os + "-playback-bar", NowPlayingBar(onExpand: {}), width, 84)
            for lyrics in [false, true] {
                showLyrics = lyrics
                let track = Episode(id: "netease-track:201", title: lyrics ? "引导音频 · 2" : "听见余音",
                                    description: "", audioUrl: "netease://track/201", artworkUrl: "",
                                    podcastTitle: lyrics ? "余音" : "余音 · 声音实验室", durationSec: lyrics ? 32 : 120)
                env.player.offlinePlayback(track, at: lyrics ? 0 : 35, last: lyrics)
                env.player.setPlayMode(lyrics ? .sequential : .shuffle, for: "music")
                let player = PlayerView(onClose: {})
                    .environmentObject(env.transcripts).environmentObject(env.translator)
                try capture(os + (lyrics ? "-lyrics" : "-modes"), player, 440, min(700, height + 52 - 24))
            }
        }
        let source = Array(items.prefix(4))
        env.player.offlineManualQueue(source, extra: episode(403, "旅途中的声音", 0, "声音日记"), stop: false)
        for (os, width, height) in sizes {
            let queue = LibrarySectionPage(segment: .queue, historyRange: .constant(.all))
            try capture(os + "-queue-library", navigable(queue), width-209, height-84)
        }
        let extra = episode(403, "旅途中的声音 · 从清晨第一班列车出发，听城市苏醒与远方山谷里的回声", 0, "声音日记")
        for stop in [false, true] {
            env.player.offlineManualQueue(source, extra: extra, stop: stop)
            // Exclude the native window toolbar, as for other sheet bodies.
            try capture(stop ? "queue-stop" : "queue-sheet", QueueList(onOpenChannel: { _ in }), 480, 484)
        }

        // Reset library mutations from earlier pages before capturing a channel.
        for i in [3,2,1] { env.downloads.remove(items[i].id) }
        let preview = Podcast(id: "offline", title: feed.title, author: "余音编辑部", artworkUrl: "",
                              feedUrl: "https://example.invalid/feed",
                              description: "从一段声音开始，听见日常里的细节。每一期节目分享一次录音背后的故事。")
        let empty = Podcast(id: "empty", title: feed.title, author: "余音编辑部", artworkUrl: "",
                            feedUrl: "https://example.invalid/empty")
        for (os, width, height) in sizes {
            try capture(os + "-channel-empty", PodcastDetailView(offline: empty, items: []), width, height)
            try capture(os + "-channel-unavailable", PodcastDetailView(offline: empty, items: [], unavailable: true), width, height)
            try capture(os + "-channel-pick", PodcastDetailView(offline: feed, items: items, picking: true), width, height-84)
        }
        pinned = true
        env.subscriptions.addAll([preview])
        env.listenStats.merge([ChannelListen(key: preview.feedUrl, title: preview.title, artworkUrl: "",
                                              feedUrl: preview.feedUrl, perDevice: ["fixture":3720000])])
        let channelItems = source.enumerated().map { i, episode -> Episode in
            var e = episode
            e.feedUrl = preview.feedUrl
            e.pubDate = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 1787616000-Double(i)*604800))
            return e
        }
        env.player.offlinePlayback(channelItems[2], at: 0)
        for item in channelItems[1...2] { env.history.markPlayed(item.id, true) }
        for (os, width, height) in sizes {
            try capture(os + "-channel-detail", PodcastDetailView(offline: preview, items: channelItems), width, height-84)
        }
    }
}
