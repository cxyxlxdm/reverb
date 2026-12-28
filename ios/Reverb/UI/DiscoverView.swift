import SwiftUI

private enum SearchFocus: Hashable { case input, remove(String) }

/// 发现页分类。genreId 为 nil 表示综合推荐。key 与 macOS / 手机两端同义。
struct DiscoverCategory: Identifiable, Hashable {
    let key: String
    let name: String
    let genreId: Int?
    var id: String { key }

    static let all: [DiscoverCategory] = [
        .init(key: "recommend", name: "推荐", genreId: nil),
        .init(key: "news", name: "新闻", genreId: 1489),
        .init(key: "business", name: "商业", genreId: 1321),
        .init(key: "tech", name: "科技", genreId: 1318),
        .init(key: "culture", name: "文化", genreId: 1324),
        .init(key: "knowledge", name: "知识", genreId: 1533),
        .init(key: "education", name: "教育", genreId: 1304),
        .init(key: "comedy", name: "喜剧", genreId: 1303),
        .init(key: "health", name: "健康", genreId: 1512),
        .init(key: "history", name: "历史", genreId: 1487),
        .init(key: "sports", name: "体育", genreId: 1545),
        .init(key: "food", name: "美食", genreId: 1306),
        .init(key: "travel", name: "旅行", genreId: 1320),
        .init(key: "anime", name: "动漫", genreId: 1499),
        .init(key: "relationship", name: "情感", genreId: 1517),
        .init(key: "arts", name: "艺术", genreId: 1301),
        .init(key: "music", name: "音乐", genreId: 1310),
        .init(key: "kids", name: "亲子", genreId: 1305),
        .init(key: "tv", name: "影视", genreId: 1309)
    ]

    static var allGenreIds: [Int?] { all.compactMap { $0.genreId }.map { Optional($0) } }

    /// 口径与 Android `loadOrdered()` / 鸿蒙 `CategoryStore.ordered()` / macOS 逐条一致。
    static func ordered(by keys: [String]) -> [DiscoverCategory] {
        guard !keys.isEmpty else { return all }
        let byKey = Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0) })
        var seen = Set<String>()
        var out: [DiscoverCategory] = []
        for k in keys {
            guard let c = byKey[k], seen.insert(k).inserted else { continue }
            out.append(c)
        }
        for c in all where !seen.contains(c.key) { out.append(c) }
        return out
    }
}

struct DiscoverView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.scenePhase) private var scenePhase

    /// 双击底部「发现」时外壳递增这个数(见 RootView)。默认 0,除根视图外没有别的调用点。
    var scrollTopToken: Int = 0
    /// tab、详情页或全屏播放页盖住发现页时,录音必须立即取消。
    var active: Bool = true
    /// 榜单与搜索结果两个 `ScrollView` 共用这一个锚点 id:它们互斥(屏上永远只有一个),
    /// 所以 `scrollTo` 不会指到屏外那个容器上。
    private static let topAnchor = "discover-top"
    /// 「单集」那一节的锚点,只给 Debug 的 `-search-episodes` 验收钩子用:模拟器没有触摸注入,
    /// 搜索结果里的单集行(带「B 站」/「Apple」来源角标)在首屏之下,滚不到就截不到。
    private static let episodesAnchor = "discover-episodes"

    @State private var selected = DiscoverCategory.all[0]
    @State private var showReorder = false
    @State private var popular: [Podcast] = []
    @State private var loading = false
    @State private var isSeed = false

    @State private var searchText = ""
    @State private var submittedQuery = ""
    @State private var searchPodcasts: [Podcast] = []
    @State private var searchEpisodes: [Episode] = []
    @State private var searchSource = ""
    @State private var searching = false
    @State private var liveEpisode: Episode?
    /// 仅 Debug:`-search` 钩子写下的查询词,用来挡住搜索框复位带来的清空。
    @State private var debugQuery = ""
    /// 仅 Debug:`-search-episodes` 带上它之后,搜索完成即滚到「单集」那一节(模拟器无法注入触摸)。
    @State private var debugScrollEpisodes = false
    /// 私有订阅源的 401 挑战(见 `FeedAuthChallenge` / H253)。
    @State private var authPrompt: FeedAuthChallenge?
    /// 「加入待播」的结果提示:入队落在待播页,当前页看不出任何变化,不提示等于没按上。
    @State private var toast: String?
    @State private var toastToken = 0
    /// 搜索框焦点:只有聚焦且输入为空时展示历史记录。
    @FocusState private var searchFocused: Bool
    @AccessibilityFocusState private var historyFocus: SearchFocus?
    /// 用户是否主动点过搜索框:冷启动的系统自动聚焦不算,默认仍落在推荐首页(与 macOS 同口径)。
    @State private var searchActivated = false
    /// 语音搜索:录音 → 本机识别 → 回填查询词并直接搜(点一下开始、再点一下结束)。
    @StateObject private var voice = VoiceSearchController()
    @State private var confirmClearHistory = false
    @State private var episodesPage = 1
    @State private var loadingMoreEpisodes = false
    @State private var noMoreEpisodes = false

    private var accent: Color { Theme.accent(settings.accentIndex) }
    private var isSearchActive: Bool { !submittedQuery.isEmpty }
    private var voiceActive: Bool {
        active && !showReorder && authPrompt == nil && !confirmClearHistory
    }
    private var categories: [DiscoverCategory] { DiscoverCategory.ordered(by: settings.categoryOrder) }

    private let columns = [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 14)]

    var body: some View {
        ScrollViewReader { proxy in
            page
                .onChange(of: scrollTopToken) { _, _ in
                    // 瞬时回顶、不做动画:连点两下的诉求是"立刻看到最上面",
                    // 一段滚动动画反而让"到底回没回到"变得要靠等(与另两端同口径)。
                    proxy.scrollTo(Self.topAnchor, anchor: .top)
                }
        }
    }

    private var page: some View {
        // 固定外壳:搜索条是第一个子视图,正文分支是第二个,两者的位置与类型永远不变。
        // 正文内部再怎么切分支,也只更新第二个子视图,不会重建搜索条(见 `SearchBarView` 头注)。
        VStack(spacing: 0) {
            searchBar
            branchContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // 1.1.8:页头只写「发现」,与追更 / 音阁同形(原先写「余音」当品牌位)。
        // iOS 没有侧边栏,品牌与标语留在「关于余音」页(AboutView),这里不再占位。
        .pageSurface()
        .navigationTitle("发现")
        // 标题与右侧按钮同处工具栏一行,不再另起一行大标题(四个 tab 同口径)。
        .toolbarTitleDisplayMode(.inlineLarge)
        .onChange(of: searchText) { _, v in
            // `-search` 验收钩子设进去的查询词会被 `.searchable` 的初始绑定复位成空串;
            // 那一轮空串不能把已提交的查询也清掉(否则跑完搜索又退回榜单页)。
            if v.trimmingCharacters(in: .whitespaces).isEmpty && debugQuery.isEmpty {
                submittedQuery = ""
                searchPodcasts = []
                searchEpisodes = []
                searchSource = ""
                liveEpisode = nil
                episodesPage = 1
                noMoreEpisodes = false
                loadingMoreEpisodes = false
            }
        }
        .onChange(of: voiceActive) { visible in
            if !visible { voice.cancel() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active || !voiceActive { voice.cancel() }
        }
        .onDisappear { voice.cancel() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { refreshButton }
            ToolbarItem(placement: .topBarTrailing) { radioButton }
        }
        .task {
            await loadPopular(initial: true)
            #if DEBUG
            // 与 RootView 的 `-start-tab` 同一类验收钩子:中文关键词没法用 `simctl`
            // 或 adb 注入,所以留一个启动即搜索的参数,Release / TestFlight 里不存在。
            let args = ProcessInfo.processInfo.arguments
            debugScrollEpisodes = args.contains("-search-episodes")
            if let i = args.firstIndex(of: "-search"), i + 1 < args.count {
                // 必须等 `.searchable` 挂上再赋值:`.task` 先跑时设进去的值会被搜索框的
                // 初始绑定复位成空串,连带 `onChange` 把 `submittedQuery` 也清掉。
                try? await Task.sleep(nanoseconds: 800_000_000)
                let q = args[i + 1]
                debugQuery = q
                searchText = q
                runSearch(q)
            }
            #endif
        }
        .sheet(isPresented: $showReorder) {
            CategoryOrderSheet(initial: categories) { ordered in
                if !ordered.isEmpty { settings.categoryOrder = ordered.map(\.key) }
                showReorder = false
            } onCancel: {
                showReorder = false
            }
        }
        // 只认**用户刚粘的那条地址**:追更的后台巡检也会触发 401,那一路不该在发现页弹框。
        .onReceive(env.repository.authRequired) { challenge in
            guard FeedCredential.splitUrl(submittedQuery).url == challenge.feedUrl else { return }
            authPrompt = challenge
        }
        .sheet(item: $authPrompt) { challenge in
            FeedAuthSheet(
                feedUrl: challenge.feedUrl,
                failed: challenge.failed,
                initialUsername: env.repository.credential(for: challenge.feedUrl)?.username ?? "",
                onSubmit: { user, pass in
                    env.repository.saveAuth(challenge.feedUrl, username: user, password: pass)
                    authPrompt = nil
                    runSearch(submittedQuery)
                },
                onCancel: { authPrompt = nil }
            )
        }
        .overlay(alignment: .top) { TopToast(text: toast) }
        // 地区换了榜单就该跟着换:数据是按 region 取的缓存键,不重载会把上一地区的
        // 「每日热门」原地留到下次冷启动(与 macOS 设置页那条 onChange 同一理由)。
        .onChange(of: settings.regionOverride) { _, _ in
            Task { await loadPopular(initial: false) }
        }
    }

    /// 正文三分支:榜单 / 最近搜索 / 搜索结果。它自身是固定外壳里的第二个子视图,
    /// 内部切分支不会波及第一个子视图(搜索条),这正是原先失焦的根因所在。
    @ViewBuilder
    private var branchContent: some View {
        if isSearchActive { searchContent }
        else if showingHistory { historyContent }
        else { popularContent }
    }

    private func showToast(_ text: String) {
        toastToken += 1
        let token = toastToken
        toast = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if toastToken == token { toast = nil }
        }
    }

    // MARK: - 榜单

    private var continueItems: [HistoryEntry] {
        Array(env.history.history
            .filter { e in
                e.durationMs > 0
                    && e.positionMs >= 10_000
                    && e.positionMs <= Int(Double(e.durationMs) * 0.95)
                    && !e.played
                    && !e.episode.isLive
            }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(15))
    }

    private var firstRun: Bool {
        env.subscriptions.subscriptions.isEmpty && env.history.history.isEmpty
    }

    @ViewBuilder
    private var guideCard: some View {
        if let ep = GuideEpisode.make() {
            Button {
                player.playQueue([ep], startIndex: 0)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.circle")
                        .font(.title2)
                        .foregroundStyle(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("余音使用引导").font(.body)
                        Text("30 秒 · 内置音频，不联网也能播")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }

    private var continueStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("继续收听").font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(continueItems) { entry in
                        ContinueCard(entry: entry, accent: accent) {
                            player.playQueue([entry.episode], startIndex: 0)
                        }
                        .contextMenu {
                            Button {
                                player.playNext(entry.episode)
                            } label: {
                                Label("下一个播放", systemImage: "text.line.first.and.arrowtriangle.forward")
                            }
                            Button {
                                player.enqueue(entry.episode)
                                showToast(NSLocalizedString("已加入待播", comment: "入队结果提示"))
                            } label: {
                                Label("加入待播", systemImage: "text.badge.plus")
                            }
                            // 卡片能出现在这条横里就说明它未播完(过滤条件如此),所以只给单向的
                            // 「标记已播完」;撤销入口在音阁 · 历史(reverse 才是那条列的本分)。
                            Button {
                                env.history.markPlayed(entry.episode.id, true)
                            } label: {
                                Label("标记为已播完", systemImage: "checkmark.circle")
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var popularContent: some View {
        ScrollView {
            Color.clear.frame(height: 0).id(Self.topAnchor)
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                if !continueItems.isEmpty {
                    continueStrip
                } else if firstRun {
                    guideCard
                }

                HStack(spacing: 10) {
                    Text(isSeed ? "内置精选" : "每日热门")
                        .font(.title3).fontWeight(.semibold)
                    if loading { ProgressView().controlSize(.small) }
                    Spacer(minLength: 10)
                    categoryMenu
                }

                if popular.isEmpty {
                    StateView(loading: loading, symbol: "square.stack.3d.up.slash", text: "暂无内容")
                        .frame(minHeight: 260)
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(popular) { p in
                            NavigationLink(value: p) { PodcastCard(podcast: p) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.pagePadding)
            .padding(.top, 8)
            .padding(.bottom, Metrics.sectionSpacing)
        }
        .refreshable { await loadPopular(initial: false) }
    }

    private var categoryMenu: some View {
        Menu {
            ForEach(categories) { c in
                Button {
                    guard c.id != selected.id else { return }
                    selected = c
                    Task { await loadPopular(initial: false) }
                } label: {
                    if c.id == selected.id { Label(LocalizedStringKey(c.name), systemImage: "checkmark") }
                    else { Text(LocalizedStringKey(c.name)) }
                }
            }
            PageDivider()
            Button {
                showReorder = true
            } label: {
                Label("自定义分类排序…", systemImage: "arrow.up.arrow.down")
            }
        } label: {
            HStack(spacing: 4) {
                Text("分类").foregroundStyle(.secondary)
                Text(LocalizedStringKey(selected.name)).foregroundStyle(accent)
                Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
            }
            .font(.callout)
        }
    }

    private func loadPopular(initial: Bool) async {
        let genreId = selected.genreId
        let region = env.region
        popular = env.repository.cachedPopular(genreId: genreId, region: region)
        isSeed = env.repository.isSeedList(genreId: genreId, region: region)
        loading = true
        let fresh = await env.repository.refreshPopular(genreId: genreId, region: region)
        guard selected.genreId == genreId else { return }
        if !fresh.isEmpty {
            popular = fresh
            isSeed = false
        }
        loading = false
    }

    // MARK: - 搜索

    /// 搜索条:固定外壳里的第一个子视图,身份不随正文分支与榜单刷新变化。
    /// 自绘搜索条替代 `.searchable`:.searchable 的搜索框里放不进麦克风按钮,
    /// 也挂不出「最近搜索」面板;这里改为常驻在正文上方,行为与原来一致。
    private var searchBar: some View {
        SearchBarView(query: $searchText, focus: $searchFocused, historyFocus: $historyFocus,
                      onSubmit: { runSearch() },
                      onClear: { searchText = ""; searchFocused = false; searchActivated = false },
                      onActivate: { searchActivated = true },
                      trailing: voiceButton)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, Metrics.pagePadding)
        .padding(.vertical, 6)
        .background(.bar)
    }

    @ViewBuilder
    private var voiceButton: some View {
        if VoiceSearchController.isSupported {
            Button(action: toggleVoice) {
                switch voice.state {
                case .idle:
                    Image(systemName: "mic.fill")
                case .recording:
                    Image(systemName: "stop.circle.fill").foregroundStyle(.red)
                case .transcribing:
                    ProgressView().controlSize(.small)
                }
            }
            .buttonStyle(.borderless)
            .disabled(voice.state == .transcribing)
            .accessibilityLabel(Text(voice.state == .recording ? "停止录音" : "语音搜索"))
        }
    }

    private var showingHistory: Bool {
        searchActivated   // 冷启动自动聚焦不算,必须用户主动点过搜索框
            && searchFocused
            && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !env.searchHistory.items.isEmpty
    }

    private var historyContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("最近搜索").font(.headline)
                    Spacer()
                    Button("清空") { confirmClearHistory = true }
                        .font(.callout)
                }
                .padding(.vertical, 10)
                ForEach(env.searchHistory.items, id: \.self) { q in
                    HStack(spacing: 12) {
                        Button {
                            searchText = q
                            searchFocused = false
                            runSearch(q)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "clock.arrow.circlepath").foregroundStyle(.secondary)
                                Text(q).lineLimit(1).foregroundStyle(.primary)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button {
                            let next = env.searchHistory.items.drop { $0 != q }.dropFirst().first
                            env.searchHistory.remove(q)
                            historyFocus = next.map(SearchFocus.remove) ?? .input
                        } label: {
                            Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(Text("删除搜索记录，\(q)"))
                        .accessibilityFocused($historyFocus, equals: .remove(q))
                    }
                    .padding(.vertical, 2)
                    PageDivider()
                }
            }
            .padding(.horizontal, Metrics.pagePadding)
            .padding(.top, 4)
        }
        .confirmationDialog("清空搜索历史？", isPresented: $confirmClearHistory, titleVisibility: .visible) {
            Button("清空全部", role: .destructive) { env.searchHistory.clear(); historyFocus = .input }
            Button("取消", role: .cancel) {}
        } message: {
            Text("清空后无法恢复。")
        }
    }

    private func toggleVoice() {
        switch voice.state {
        case .idle:
            searchFocused = false
            Task {
                switch await voice.start() {
                case .started:
                    break
                case .permissionDenied:
                    showToast(NSLocalizedString("没有麦克风权限，请到系统设置里允许余音使用麦克风。", comment: "语音搜索权限提示"))
                case .unsupported:
                    showToast(NSLocalizedString("这台设备不支持本机语音识别。", comment: "语音搜索能力提示"))
                case .failed:
                    showToast(NSLocalizedString("无法开始录音，请重试。", comment: "语音搜索失败提示"))
                }
            }
        case .recording:
            Task {
                let text = await voice.stopAndTranscribe(locale: TranscriptStore.locale(for: settings.language))
                guard let text, !text.isEmpty else {
                    showToast(NSLocalizedString("没听清，再试一次。", comment: "语音搜索空结果提示"))
                    return
                }
                searchText = text
                runSearch(text)
            }
        case .transcribing:
            break
        }
    }

    private var searchContent: some View {
        ScrollViewReader { proxy in
            ScrollView { searchResults }
                // 仅 Debug:模拟器没有触摸注入,`-search-episodes` 让「单集」那一节滚进首屏。
                .onChange(of: searchEpisodes) { _, eps in
                    #if DEBUG
                    guard debugScrollEpisodes, !eps.isEmpty else { return }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        proxy.scrollTo(Self.episodesAnchor, anchor: .top)
                    }
                    #endif
                }
        }
    }

    @ViewBuilder
    private var searchResults: some View {
                Color.clear.frame(height: 0).id(Self.topAnchor)
            if let live = liveEpisode, searchPodcasts.isEmpty && searchEpisodes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("直播流").font(.headline)
                    RoomyEpisodeRow(
                        episode: live,
                        isCurrent: player.current?.id == live.id,
                        isPlaying: player.isPlaying,
                        // 行内已经有 `isLive` 那颗强调色「直播」角标,这里不再传来源标签 ——
                        // 两行都传会并排出现两颗一模一样的「直播」(2026-11-10 模拟器截图抓出来的)。
                        sourceTag: nil,
                        coverOpensChannel: false,
                        onPlay: { player.playOrToggle(live, queue: [live]) }
                    )
                    Text("点一下开始收听。直播不记录播放进度,也不能快进或回看。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, Metrics.pagePadding)
                .padding(.top, 8)
            } else if searching {
                StateView(loading: true, text: "搜索中…").frame(minHeight: 320)
            } else if searchPodcasts.isEmpty && searchEpisodes.isEmpty {
                StateView(symbol: "magnifyingglass",
                          text: "没有找到「\(submittedQuery)」").frame(minHeight: 320)
            } else {
                VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                    if !searchPodcasts.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                Text("节目").font(.headline)
                                if !searchSource.isEmpty {
                                    Text(String(format: NSLocalizedString("来自 %@", comment: ""),
                                                searchSourceLabel))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            LazyVGrid(columns: columns, spacing: 16) {
                                ForEach(searchPodcasts) { p in
                                    NavigationLink(value: p) { PodcastCard(podcast: p) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    if !searchEpisodes.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("单集").font(.headline).padding(.bottom, 4).id(Self.episodesAnchor)
                            ForEach(searchEpisodes) { ep in
                                RoomyEpisodeRow(
                                    episode: ep,
                                    isCurrent: player.current?.id == ep.id,
                                    isPlaying: player.isPlaying,
                                    showPodcast: true,
                                    played: env.history.isPlayed(ep.id),
                                    accent: accent,
                                    sourceTag: BilibiliSource.isPseudo(ep.audioUrl) ? "B 站" : "Apple",
                                    onPlay: { player.playOrToggle(ep, queue: searchEpisodes) }
                                )
                            }
                            if hasSearchVideos && !noMoreEpisodes {
                                HStack {
                                    Spacer()
                                    if loadingMoreEpisodes {
                                        ProgressView()
                                    } else {
                                        Button(NSLocalizedString("加载更多视频", comment: "")) {
                                            Task { await loadMoreEpisodes() }
                                        }
                                        .buttonStyle(.borderless)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 8)
                            }
                        }
                    }
                }
                .padding(.horizontal, Metrics.pagePadding)
                .padding(.top, 8)
            }
    }

    private var searchSourceLabel: String {
        if searchSource.hasPrefix("Bilibili") { return "B 站" }
        if searchSource.hasPrefix("Apple") { return "Apple" }
        return searchSource
    }

    private var hasSearchVideos: Bool {
        searchEpisodes.contains { BilibiliSource.isPseudo($0.feedUrl) }
    }

    /// 只追加一页视频站结果。`submittedQuery` 当 generation 用,换词后旧页不盖新结果。
    private func loadMoreEpisodes() async {
        guard !loadingMoreEpisodes, !noMoreEpisodes else { return }
        let q = submittedQuery
        guard !q.isEmpty, !q.hasPrefix("http://"), !q.hasPrefix("https://") else { return }
        let next = episodesPage + 1
        loadingMoreEpisodes = true
        let more = await env.repository.searchMoreEpisodes(q, page: next)
        loadingMoreEpisodes = false
        guard submittedQuery == q else { return }
        if more.isEmpty {
            noMoreEpisodes = true
        } else {
            episodesPage = next
            searchEpisodes.append(contentsOf: more)
        }
    }

    private func runSearch(_ raw: String? = nil) {
        let q = (raw ?? searchText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        submittedQuery = q
        episodesPage = 1
        noMoreEpisodes = false
        loadingMoreEpisodes = false
        // 只在真正发起检索时记历史(输入到一半、粘贴了却不提交都不记),与另三端同口径。
        env.searchHistory.record(q)
        searching = true
        liveEpisode = nil
        searchPodcasts = []
        searchEpisodes = []
        searchSource = ""
        if LiveStream.looksLikeStream(q) {
            // 探针与目录检索**并行发**,这一支不许 return。
            // `looksLikeStream` 是廉价预判(任何 http(s) 都算候选),真正的判据在探针里;
            // 早退会把"粘 RSS / 粘视频链接"这两条路一起吞掉 —— 探针必然判它不是流,
            // 用户看到的就是「没有找到」(2026-11-10 模拟器验 401 流程时抓出来的,见 H256)。
            // 与 Android `ViewModels.kt` / macOS `DiscoverView.runSearch` 同一条形状。
            Task {
                let live = await LiveStream.resolve(q)
                guard submittedQuery == q else { return }
                liveEpisode = live
            }
        }
        Task {
            async let podsTask = env.repository.search(q, region: env.region)
            async let epsTask = env.repository.searchEpisodes(q, region: env.region)
            let pods = await podsTask
            let eps = await epsTask
            guard submittedQuery == q else { return }
            searchPodcasts = pods.podcasts
            searchSource = pods.source
            searchEpisodes = eps
            searching = false
        }
    }

    // MARK: - 发现与随心听

    private var refreshButton: some View {
        Button {
            Task { await loadPopular(initial: false) }
        } label: {
            Image(systemName: "arrow.clockwise")
        }
        .disabled(loading || isSearchActive)
        .accessibilityLabel(Text("刷新"))
    }

    private var radioButton: some View {
        Menu {
            if player.radioMode {
                Button { player.next() } label: {
                    Label("换一集", systemImage: "forward.end.fill")
                }
                Button("结束随心听") {
                    firstMixTask?.cancel()
                    if player.isPlaying, !player.recentRadioIds().isEmpty { player.togglePlayPause() }
                    player.stopRadio()
                }
            } else {
                Button { startRadio() } label: {
                    Label(settings.contextualRadio ? "随心听 · 情境连播" : "随心听 · 随机连播",
                          systemImage: "play.fill")
                }
            }
        } label: {
            // 系统工具栏会把 Label 收成单独的图标，直接显示功能名。
            Text("随心听")
        }
        .accessibilityLabel(Text("随心听"))
        .accessibilityValue(settings.contextualRadio ? Text("情境连播") : Text("随机连播"))
    }

    @State private var firstMixTask: Task<Void, Never>?

    private func contextualGenreIds() -> [Int?] {
        let h = Calendar.current.component(.hour, from: Date())
        let ids: [Int]
        switch h {
        case 5...8: ids = [1489, 1321, 1533]
        case 9...11: ids = [1489, 1318, 1321]
        case 12...13: ids = [1303, 1324, 1306]
        case 14...17: ids = [1318, 1533, 1324]
        case 18...21: ids = [1303, 1310, 1517, 1324]
        default: ids = [1512, 1310, 1324]
        }
        return ids.map { Optional($0) }
    }

    private func startRadio() {
        let region = env.region
        let genreIds = settings.contextualRadio ? contextualGenreIds() : DiscoverCategory.allGenreIds
        let repo = env.repository
        let playerRef = player
        player.startRadio {
            await repo.randomEpisode(region: region, genreIds: genreIds,
                                     exclude: playerRef.recentRadioIds())
        }
        firstMixTask?.cancel()
        firstMixTask = Task {
            let first = await repo.randomEpisode(region: region, genreIds: genreIds,
                                                 exclude: playerRef.recentRadioIds())
            guard !Task.isCancelled, playerRef.radioMode, playerRef.recentRadioIds().isEmpty else { return }
            if let first {
                playerRef.playRadioEpisode(first)
            } else {
                playerRef.stopRadio()
            }
        }
    }
}

/// 独立搜索条:固定为发现页 body 的第一个子视图,身份不随正文三分支切换而重建。
///
/// 为什么必须独立成视图:原先它是 `.safeAreaInset` 的内容,与 `Group { if … else if … }`
/// 挂在同一视图上。点输入框 → `showingHistory` 翻转 → 正文分支切换 → inset 内容连同
/// TextField 被整体换掉(AX 编号从 2~47 跳到 74~107),`@FocusState` 随之重建,
/// 表现就是输入框闪一下后失焦、再也输不进字(键盘还会收起)。拆成独立视图并固定为
/// 外层 `VStack` 的第一个子视图后,它的身份只由自身类型与位置决定,正文分支与
/// 榜单刷新都碰不到它。焦点由不会被重建的父视图持有(`@FocusState searchFocused`),
/// 这里只通过 `FocusState.Binding` 把输入框接上去;不另加会变化的 `.id(...)`,
/// 也不把输入框放进任何 if/else 分支。
private struct SearchBarView<Trailing: View>: View {
    @Binding var query: String
    /// 父视图持有的焦点绑定,这里是透传端点;父视图不随正文分支重建,焦点得以保留。
    var focus: FocusState<Bool>.Binding
    var historyFocus: AccessibilityFocusState<SearchFocus?>.Binding
    var onSubmit: () -> Void
    var onClear: () -> Void
    /// 用户主动点击搜索框时回调(区分系统自动聚焦与用户交互,见 DiscoverView.searchActivated)。
    var onActivate: () -> Void
    /// 语音按钮作为尾随内容传入,避免把 `VoiceSearchController` 的状态耦合成搜索条参数。
    var trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索播客/视频或粘贴 RSS、直播流、视频链接", text: $query)
                .focused(focus)
                .accessibilityFocused(historyFocus, equals: .input)
                .simultaneousGesture(TapGesture().onEnded { onActivate() })
                .onChange(of: focus.wrappedValue) { _, focused in
                    if focused && UIAccessibility.isVoiceOverRunning { onActivate() }
                }
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit {
                    focus.wrappedValue = false
                    onSubmit()
                }
            if !query.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("清除"))
            }
            trailing
        }
    }
}

/// 分类排序弹窗:拖动行调整顺序,完成才落盘。
private struct CategoryOrderSheet: View {
    @State private var items: [DiscoverCategory]
    var onDone: ([DiscoverCategory]) -> Void
    var onCancel: () -> Void

    init(initial: [DiscoverCategory],
         onDone: @escaping ([DiscoverCategory]) -> Void,
         onCancel: @escaping () -> Void) {
        _items = State(initialValue: initial)
        self.onDone = onDone
        self.onCancel = onCancel
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(items) { c in
                    Text(LocalizedStringKey(c.name))
                }
                .onMove { from, to in items.move(fromOffsets: from, toOffset: to) }
            }
            .environment(\.editMode, .constant(.active))
            .pageSurface()
            .navigationTitle("自定义分类排序")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { onDone(items) }
                }
            }
        }
    }
}

/// 「继续收听」横向卡片:封面 + 标题(两行) + 细进度条。点按续播。
private struct ContinueCard: View {
    let entry: HistoryEntry
    var accent: Color
    var onTap: () -> Void
    private let width: CGFloat = 122

    private var progress: Double {
        guard entry.durationMs > 0 else { return 0 }
        return min(1, max(0, Double(entry.positionMs) / Double(entry.durationMs)))
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                Artwork(url: entry.episode.artworkUrl, size: width, corner: 10)
                Text(entry.episode.title)
                    .font(.callout).fontWeight(.medium)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(width: width, height: 38, alignment: .topLeading)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.10))
                        Capsule().fill(accent).frame(width: geo.size.width * progress)
                    }
                }
                .frame(width: width, height: 3)
            }
        }
        .buttonStyle(.plain)
    }
}