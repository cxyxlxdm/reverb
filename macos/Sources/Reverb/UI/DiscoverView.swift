import SwiftUI
import AppKit

/// 发现页分类。genreId 为 nil 表示综合推荐。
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

    /// 全部分类的 genreId(用于播客随心听)。
    static var allGenreIds: [Int?] { all.compactMap { $0.genreId }.map { Optional($0) } }

    /// 按用户存下的 key 顺序排列(`SettingsStore.categoryOrder`),口径与 Android
    /// `DiscoverViewModel.loadOrdered()` / 鸿蒙 `CategoryStore.ordered()` 逐条一致:
    ///
    /// - 没存过(空数组)→ 原序;
    /// - 存过的按序取,**表里已经不在的 key 直接丢**(分类下线时不会留空位),重复的 key 只取第一次;
    /// - **新增的分类挂在末尾** —— 加了新分类不至于插到用户最看重的那个前面。
    ///   这一条同时兜住了"存的 key 全都不认识":它们全被丢掉,末尾补回原序的全部(与 Android
    ///   `loadOrdered()` 末尾那句 `+ DISCOVER_CATEGORIES.filter { … }` 同一个结果)。
    ///
    /// 用字典查而不是 `first(where:)`,因为本函数每次重渲都要跑一遍(19 项,仍是 O(n))。
    static func ordered(by keys: [String]) -> [DiscoverCategory] {
        guard !keys.isEmpty else { return all }
        let byKey = Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0) })
        var seen = Set<String>()
        var out: [DiscoverCategory] = []
        out.reserveCapacity(all.count)
        for k in keys {
            guard let c = byKey[k], seen.insert(k).inserted else { continue }
            out.append(c)
        }
        for c in all where !seen.contains(c.key) { out.append(c) }
        return out
    }
}

struct DiscoverView: View {
    @Environment(\.columnActive) private var columnActive
    @Environment(\.desktopLayout) private var layout
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore

    /// 详情页或播放页盖住发现页时,录音必须立即取消。
    var active: Bool = true

    @State private var selected: DiscoverCategory = DiscoverCategory.all[0]
    @State private var showReorder = false
    @State private var popular: [Podcast] = []
    @State private var loading = false
    /// 当前列表来自随包内置清单(而非联网榜单),据此改标题
    @State private var isSeed = false

    @State private var searchText = ""
    @State private var submittedQuery = ""
    @State private var searchPodcasts: [Podcast] = []
    @State private var searchEpisodes: [Episode] = []
    /// 节目那一路的来源短名(`Bilibili` / `Apple Podcasts` / …),仓储层给的原始标识。
    @State private var searchSource = ""
    @State private var searching = false
    /// 用户粘的是一路直播流时它非空(见 `LiveStream`)。它与三个搜索结果数组互斥:
    /// 直播流不是节目也不是单集,单独一条渲染。
    @State private var liveEpisode: Episode?
    /// 私有订阅源的 401 挑战(见 `FeedAuthChallenge` / H253)。
    @State private var authPrompt: FeedAuthChallenge?
    /// 搜索框焦点:只有聚焦且输入为空时展示历史记录。
    @FocusState private var searchFocused: Bool
    /// 用户是否**主动点过**搜索框。macOS 冷启动时窗口成为 key window,SwiftUI 会把
    /// 首个 TextField 自动聚焦 —— 若只看 `searchFocused`,每次打开都直接落到「最近搜索」,
    /// 而不是推荐首页(1.1.1)。加这道闸门后,系统自动聚焦不显示历史,用户点一下才显示。
    @State private var searchActivated = false
    /// 语音搜索:录音 → 本机识别 → 回填查询词并直接搜(点一下开始、再点一下结束)。
    @StateObject private var voice = VoiceSearchController()
    @State private var confirmClearHistory = false
    /// 搜索结果的「加载更多视频」:只翻 B 站那一列,Apple 那一列不动。
    @State private var episodesPage = 1
    @State private var loadingMoreEpisodes = false
    @State private var noMoreEpisodes = false
    @State private var toast: String?
    @State private var toastToken = 0

    private var accent: Color { Theme.accent(settings.accentIndex) }
    private var isSearchActive: Bool { !submittedQuery.isEmpty }
    private var voiceActive: Bool {
        active && !showReorder && authPrompt == nil && !confirmClearHistory
    }
    /// 用户排过序就按它,没排过就是原序(见 `DiscoverCategory.ordered(by:)`)。
    private var categories: [DiscoverCategory] { DiscoverCategory.ordered(by: settings.categoryOrder) }

    private let columns = [GridItem(.adaptive(minimum: Metrics.cardMin, maximum: Metrics.cardMax),
                                    spacing: Metrics.gridSpacing)]

    var body: some View {
        // 固定外壳:搜索条是第一个子视图,正文分支是第二个,两者的位置与类型永远不变。
        // 正文内部再怎么切分支,也只更新第二个子视图,不会重建搜索条(见 `SearchBarView` 头注)。
        VStack(spacing: 0) {
            searchBar
            branchContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // 1.1.8:页头只写「发现」,与追更 / 音阁同形(原先写「余音」当品牌位)。
        // macOS 没有侧边栏,品牌与标语留在「关于余音」页(AboutView),这里不再占位。
        .onChange(of: searchText) { v in
            if v.trimmingCharacters(in: .whitespaces).isEmpty {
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            voice.cancel()
        }
        .onDisappear { voice.cancel() }
        .overlay(alignment: .top) { TopToast(text: toast) }
        .toolbar {
            if columnActive {
                if layout.compact {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            refreshButton
                            Button { playMix() } label: {
                                Label(mixAction, systemImage: radioIcon)
                            }
                            if player.radioMode { stopMixButton }
                        } label: {
                            Label("更多", systemImage: "ellipsis.circle")
                        }
                    }
                } else {
                    ToolbarItem(placement: .primaryAction) { refreshButton }
                    ToolbarItem(placement: .primaryAction) { radioButton }
                }
            }
        }
        .task { await loadPopular(initial: true) }
        // 只认**用户刚粘的那条地址**:追更的后台巡检也会触发 401,那一路不该在发现页弹框。
        .onReceive(env.repository.authRequired) { challenge in
            guard FeedCredential.splitUrl(submittedQuery).url == challenge.feedUrl else { return }
            guard columnActive else { return }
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
                    runSearch()
                },
                onCancel: { authPrompt = nil }
            )
        }
        .sheet(isPresented: $showReorder) {
            CategoryOrderSheet(initial: categories) { ordered in
                // 空表不落盘:与 Android `saveOrder` 的早退、鸿蒙 `CategoryStore.save` 同一条
                // —— 「空」在有备份参与的语境里表示"从没排过",不能当成"恢复默认序"。
                if !ordered.isEmpty { settings.categoryOrder = ordered.map(\.key) }
                showReorder = false
            } onCancel: {
                showReorder = false
            }
            // sheet 是独立呈现,不继承窗口的 preferredColorScheme(见 `themedSheet` 注释);
            // 漏掉的症状是深色主题下这份白底表格里的黑字看不见。
            .themedSheet(settings)
        }
    }

    /// 正文三分支:榜单 / 最近搜索 / 搜索结果。它自身是固定外壳里的第二个子视图,
    /// 内部切分支不会波及第一个子视图(搜索条),这正是原先失焦的根因所在。
    @ViewBuilder
    private var branchContent: some View {
        if isSearchActive {
            searchContent
        } else if showingHistory {
            historyContent
        } else {
            popularContent
        }
    }

    // MARK: - 榜单

    // MARK: - 继续收听

    /// 进行中的单集:有时长、进度在 10s 与 95% 之间、未播完;按更新时间倒序,至多 15 条。
    private var continueItems: [HistoryEntry] {
        Array(env.history.history
            .filter { e in
                e.durationMs > 0
                    && e.positionMs >= 10_000
                    && e.positionMs <= Int(Double(e.durationMs) * 0.95)
                    && !e.played
            }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(15))
    }

    /// 全新用户(既没订阅也没听过任何东西)才展示引导入口。
    /// 一旦有任何使用痕迹就不再出现 —— 它是引导,不是常驻功能。
    private var firstRun: Bool {
        env.subscriptions.subscriptions.isEmpty && env.history.history.isEmpty
    }

    /// 首次使用时的引导卡:点一下播放随包内置的 30 秒音频。
    /// 意义是让「全新安装 + 没网」也能走通完整播放链路,而不是对着空白猜是 App 坏了还是网不通。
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
        VStack(alignment: .leading, spacing: 14) {
            Text("继续收听").font(.title3).fontWeight(.semibold)
            // macOS 的横向 ScrollView 不响应鼠标滚轮 / 拖动(H321),用带左右箭头的容器补鼠标入口。
            HScrollRow(items: continueItems, pageSize: 3) { entry in
                ContinueCard(entry: entry, accent: accent) {
                    player.playQueue([entry.episode], startIndex: 0)
                }
                // 横条卡是全 App **唯一**保留正向「标记为已播完」的地方(H192 / D7):
                // 它按"未播完"过滤,这颗同时是把条目从横条上拿掉的入口。两端同口径。
                .episodeContextMenu(entry.episode,
                                    onMarkPlayed: { env.history.markPlayed(entry.episode.id, true) })
            }
        }
    }

    private var popularContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                if !continueItems.isEmpty {
                    continueStrip
                } else if firstRun {
                    guideCard
                }

                HStack(spacing: 12) {
                    // 内置清单是打包时的榜单快照,不是今天的榜,标成「每日热门」会误导
                    Text(isSeed ? "内置精选" : "每日热门")
                        .font(.title2).fontWeight(.semibold)
                    if loading { ProgressView().controlSize(.small) }
                    Spacer(minLength: 12)
                    categoryMenu
                }

                if popular.isEmpty {
                    StateView(loading: loading, symbol: "square.stack.3d.up.slash",
                              text: "暂无内容")
                        .frame(minHeight: 320)
                } else {
                    LazyVGrid(columns: columns, spacing: Metrics.gridSpacing) {
                        ForEach(popular) { p in
                            NavigationLink(value: p) { PodcastCard(podcast: p) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: Metrics.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Metrics.pagePadding)
            .padding(.top, Metrics.topPadding)
            .padding(.bottom, Metrics.sectionSpacing)
        }
    }

    /// 安静的分类下拉,取代原先密集的胶囊条。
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
            // 排序入口放在这份下拉里而不是单独一颗工具栏按钮:桌面没有那条密集的胶囊条可挂图标,
            // 而「分类」这一份菜单正是它在这端的等价物(Android 把它挂在胶囊条右端)。
            Divider()
            Button {
                showReorder = true
            } label: {
                Label("自定义分类排序…", systemImage: "arrow.up.arrow.down")
            }
        } label: {
            HStack(spacing: 4) {
                // 标签位只放**当前选中的分类名**:选完还是「分类 科技」两截并排,
                // 看起来就像没选中(1.1.2 用户反馈)。图标保留"这是一个筛选器"的线索,
                // 「分类」两个字退到无障碍标签与悬停提示里。
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(LocalizedStringKey(selected.name)).foregroundStyle(accent)
                Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
            }
            .font(.callout)
            .help(Text("分类"))
        }
        .accessibilityLabel(Text("分类：\(Text(LocalizedStringKey(selected.name)))"))
        .menuStyle(.borderlessButton)
        .fixedSize()
        .noFocusRing()
    }

    private func loadPopular(initial: Bool) async {
        let genreId = selected.genreId
        let region = env.region
        // 缓存为空时 cachedPopular 给出随包内置清单,首屏不空;联网刷新成功再替换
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
        SearchBarView(query: $searchText, focus: $searchFocused,
                      onSubmit: { runSearch() },
                      onClear: { searchText = ""; searchFocused = false; searchActivated = false },
                      onActivate: { searchActivated = true },
                      trailing: voiceButton)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.25)))
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.pagePadding)
        .padding(.vertical, 8)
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
        searchActivated   // 冷启动的自动聚焦不算,必须用户主动点过搜索框
            && searchFocused
            && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !env.searchHistory.items.isEmpty
    }

    private var historyContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("最近搜索").font(.title3).fontWeight(.semibold)
                    Spacer()
                    Button("清空") { confirmClearHistory = true }
                        .font(.callout)
                }
                .padding(.vertical, 12)
                ForEach(env.searchHistory.items, id: \.self) { q in
                    HStack(spacing: 12) {
                        Button {
                            searchText = q
                            searchFocused = false
                            runSearch()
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
                            env.searchHistory.remove(q)
                        } label: {
                            Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(Text("删除"))
                    }
                    .padding(.vertical, 10)
                    Divider()
                }
            }
            .frame(maxWidth: Metrics.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Metrics.pagePadding)
            .padding(.top, 4)
        }
        .confirmationDialog("清空搜索历史？", isPresented: $confirmClearHistory, titleVisibility: .visible) {
            Button("清空全部", role: .destructive) { env.searchHistory.clear() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("清空后无法恢复。")
        }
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
                runSearch()
            }
        case .transcribing:
            break
        }
    }

    private var searchContent: some View {
        ScrollView {
            if let live = liveEpisode, searchPodcasts.isEmpty && searchEpisodes.isEmpty {
                // 直播流只有一条、也不是"节目/单集":不复用下面那两个分段,单独一段渲染。
                // 放在 `searching` 之前:探针通常比目录检索先回来,而那一边对电台地址
                // 要白等到超时 —— 让用户先看到这一条、点下去就能听。
                VStack(alignment: .leading, spacing: 8) {
                    Text("直播流").font(.title3).fontWeight(.semibold)
                    RoomyEpisodeRow(
                        episode: live,
                        isCurrent: player.current?.id == live.id,
                        isPlaying: player.isPlaying,
                        sourceTag: NSLocalizedString("直播", comment: ""),
                        coverOpensChannel: false,
                        onPlay: { player.playOrToggle(live, queue: [live]) }
                    )
                    Text("点一下开始收听。直播不记录播放进度,也不能快进或回看。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: Metrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Metrics.pagePadding)
                .padding(.top, Metrics.topPadding)
                .padding(.bottom, Metrics.sectionSpacing)
            } else if searching {
                StateView(loading: true, text: "搜索中…").frame(minHeight: 360)
            } else if searchPodcasts.isEmpty && searchEpisodes.isEmpty {
                StateView(symbol: "magnifyingglass",
                          text: "没有找到「\(submittedQuery)」").frame(minHeight: 360)
            } else {
                VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                    if !searchPodcasts.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 8) {
                                Text("节目").font(.title3).fontWeight(.semibold)
                                if !searchSource.isEmpty {
                                    Text(String(format: NSLocalizedString("来自 %@", comment: ""),
                                                searchSourceLabel))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            LazyVGrid(columns: columns, spacing: Metrics.gridSpacing) {
                                ForEach(searchPodcasts) { p in
                                    NavigationLink(value: p) { PodcastCard(podcast: p) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    if !searchEpisodes.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("单集").font(.title3).fontWeight(.semibold)
                                .padding(.bottom, 4)
                            ForEach(searchEpisodes) { ep in
                                RoomyEpisodeRow(
                                    episode: ep,
                                    isCurrent: player.current?.id == ep.id,
                                    isPlaying: player.isPlaying,
                                    showPodcast: true,
                                    played: env.history.isPlayed(ep.id),
                                    accent: accent,
                                    // 单集是两路拼起来的(Apple 在前、视频站在后),表头装不下两个来源,
                                    // 所以来源落在行上。判据与另两端同一条:`bilibili://` 伪地址。
                                    sourceTag: BilibiliSource.isPseudo(ep.audioUrl)
                                        ? NSLocalizedString("B 站", comment: "") : "Apple",
                                    onPlay: { player.playOrToggle(ep, queue: searchEpisodes) })
                                    .episodeContextMenu(ep)
                            }
                            // 只有结果里出现视频源才需要翻页:纯 Apple 结果没有下一页。
                            // 空页后置 noMore,整行消失 —— 与 Android / 鸿蒙同口径。
                            if hasSearchVideos && !noMoreEpisodes {
                                HStack {
                                    Spacer()
                                    if loadingMoreEpisodes {
                                        ProgressView().controlSize(.small)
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
                .frame(maxWidth: Metrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Metrics.pagePadding)
                .padding(.top, Metrics.topPadding)
                .padding(.bottom, Metrics.sectionSpacing)
            }
        }
    }

    /// 节目那一路的来源短名。仓储给的是 `Bilibili` / `Apple Podcasts` 这种内部标识,
    /// 而单集行上标的是「B 站」/「Apple」—— 同一个屏幕上两种写法会显得像两个源,这里统一收口。
    private var searchSourceLabel: String {
        if searchSource.hasPrefix("Bilibili") { return NSLocalizedString("B 站", comment: "") }
        if searchSource.hasPrefix("Apple") { return "Apple" }
        return searchSource
    }

    /// 结果里至少有一条视频才显示翻页入口。`isPseudo` 判的是 feedUrl,
    /// 而 macOS 搜索行上的来源角标判的是 audioUrl —— 两条伪地址都由 BilibiliSource 写,
    /// 这里按 feedUrl 判与 Android / 鸿蒙完全一致。
    private var hasSearchVideos: Bool {
        searchEpisodes.contains { BilibiliSource.isPseudo($0.feedUrl) }
    }

    /// 只追加一页视频站结果,不重拉 Apple。generation 用 submittedQuery 兜住:
    /// 换词后旧页回来不许盖新结果(另两端同判据)。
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

    private func runSearch() {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        submittedQuery = q
        episodesPage = 1
        noMoreEpisodes = false
        loadingMoreEpisodes = false
        // 只在真正发起检索时记历史(输入到一半、粘贴了却不提交都不记),与另三端同口径。
        env.searchHistory.record(q)
        searching = true
        liveEpisode = nil
        // 上一轮的结果先清掉:下面直播那一支要拿「两个数组都空」当判据,
        // 留着旧数据会让它一直等到目录检索回来才肯显示。
        searchPodcasts = []
        searchEpisodes = []
        searchSource = ""
        /// 直播探针与目录检索**并行发**:粘一条电台地址时目录那边会先把它当 RSS 去拉、
        /// 一路白等到超时,串行等于让用户先干等十几秒。探针回来就先上屏,
        /// 目录若真有结果,下面那条 `searching = false` 之后它自然盖过去。
        if LiveStream.looksLikeStream(q) {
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

    // MARK: - 电台

    private var refreshButton: some View {
        Button {
            Task { await loadPopular(initial: false) }
        } label: {
            Label("刷新", systemImage: "arrow.clockwise")
        }
        .help("刷新")
        .disabled(loading || isSearchActive)
        .noFocusRing()
    }

    private var mixAction: LocalizedStringKey {
        if player.radioMode { return "换一集" }
        return settings.contextualRadio ? "随心听 · 情境连播" : "随心听 · 随机连播"
    }

    private func playMix() {
        if player.radioMode { player.next() } else { startRadio() }
    }

    private var stopMixButton: some View {
        Button("结束随心听", role: .destructive) { player.stopRadio() }
    }

    private var radioButton: some View {
        Button(action: playMix) {
            Label(mixAction, systemImage: radioIcon)
        }
        .help(Text(player.radioMode ? "换一集（右键结束随心听）" : mixAction))
        .contextMenu {
            if player.radioMode { stopMixButton }
        }
    }

    private var radioIcon: String {
        guard settings.contextualRadio else { return "shuffle" }
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5...10: return "sunrise"
        case 11...16: return "sun.max"
        case 17...19: return "sunset"
        default: return "moon.stars"
        }
    }

    /// 依据小时选择情境分类的 genreId。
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
        // 排除集合从播放器取(radioHistory 末尾 40 条)。原先两处都写死 `exclude: []`,
        // 于是「随机」没有任何记忆 —— 与 Android `RadioStation` 传 recent 的口径不一致
        // (见 REVIEW-2026-10-25 族 E)。
        // 这里把 player 收到局部变量再进闭包:escaping 闭包里直接写 `player` 会把整个 View 的
        // self 捕获进去,而这里要的只是那一个 ObservableObject。
        let playerRef = player
        player.startRadio { await repo.randomEpisode(region: region, genreIds: genreIds,
                                                     exclude: playerRef.recentRadioIds()) }
        Task {
            if let first = await repo.randomEpisode(region: region, genreIds: genreIds,
                                                    exclude: playerRef.recentRadioIds()) {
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
/// 表现就是输入框闪一下后失焦、再也输不进字。拆成独立视图并固定为外层 `VStack` 的
/// 第一个子视图后,它的身份只由自身类型与位置决定,正文分支与榜单刷新都碰不到它。
/// 焦点由不会被重建的父视图持有(`@FocusState searchFocused`),这里只通过
/// `FocusState.Binding` 把输入框接上去;不另加会变化的 `.id(...)`,也不把输入框
/// 放进任何 if/else 分支。
private struct SearchBarView<Trailing: View>: View {
    @Binding var query: String
    /// 父视图持有的焦点绑定,这里是透传端点;父视图不随正文分支重建,焦点得以保留。
    var focus: FocusState<Bool>.Binding
    var onSubmit: () -> Void
    var onClear: () -> Void
    /// 用户主动点击搜索框时回调(与系统冷启动自动聚焦区分开,见 DiscoverView.searchActivated)。
    var onActivate: () -> Void
    /// 语音按钮作为尾随内容传入,避免把 `VoiceSearchController` 的状态耦合成搜索条参数。
    var trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索播客/视频或粘贴 RSS、直播流、视频链接", text: $query)
                .textFieldStyle(.plain)
                .focused(focus)
                // 点击手势与 TextField 编辑并行,不拦截光标定位;只用来标记"用户主动要搜"。
                .onTapGesture { onActivate() }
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

/// 分类排序弹窗。
///
/// Android 的形态是「长按分类胶囊再拖动」—— 那是触屏独有的手势,桌面端没有长按。
/// 这里把同一个能力表达成两件 macOS 上本来就有的东西:**拖动行**与**行尾的上/下箭头**。
/// 箭头放在每一行上(而不是整表一颗「置顶」):它对键盘与读屏可达,拖动只能靠指针。
///
/// 两套操作都只改弹窗里的副本,点「完成」才交给调用方落盘 —— 与 Android
/// `ReorderCategoriesDialog` 的 draft 同口径:取消即全丢,不会边拖边写。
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
        VStack(alignment: .leading, spacing: 0) {
            Text("自定义分类排序").font(.headline).padding(.horizontal, 24).padding(.top, 24)
            Text("拖动行或用箭头调整顺序")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 24)
                .padding(.top, 6)
            // 用 List 而不是 ScrollView + 手搓行:`.onMove` 在 macOS 的 List 上直接
            // 提供拖动排序(本端没有 Android 那种"进入编辑模式"的一步)。
            List {
                ForEach(items) { c in
                    row(c)
                }
                .onMove { from, to in items.move(fromOffsets: from, toOffset: to) }
            }
            .listStyle(.inset)
            .padding(.top, 8)
            Divider()
            HStack(spacing: 12) {
                Spacer()
                Button("取消", role: .cancel, action: onCancel)
                Button("完成") { onDone(items) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(24)
        }
        .frame(width: 380, height: 480)
    }

    private func row(_ c: DiscoverCategory) -> some View {
        HStack(spacing: 10) {
            Text(LocalizedStringKey(c.name))
            Spacer(minLength: 12)
            arrow("chevron.up", label: "上移", disabled: items.first?.id == c.id) {
                move(c.id, by: -1)
            }
            arrow("chevron.down", label: "下移", disabled: items.last?.id == c.id) {
                move(c.id, by: 1)
            }
        }
        .padding(.vertical, 2)
    }

    /// `.borderless`:行内有指针交互时仍然允许整行被拖动(默认按钮样式会吃掉这次拖拽),
    /// 同时也让同一行里的两颗按钮都拿得到点击。
    private func arrow(_ symbol: String, label: LocalizedStringKey, disabled: Bool,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .imageScale(.small)
                .frame(width: 22, height: 22)
        }
        .buttonStyle(.borderless)
        .disabled(disabled)
        .help(label)
        .accessibilityLabel(label)
    }

    private func move(_ id: String, by delta: Int) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        let j = i + delta
        guard items.indices.contains(j) else { return }
        withAnimation(.easeOut(duration: 0.15)) { items.swapAt(i, j) }
    }
}

/// 「继续收听」横向卡片:封面 + 标题(两行) + 细进度条。点按续播。
private struct ContinueCard: View {
    let entry: HistoryEntry
    var accent: Color
    var onTap: () -> Void
    @State private var hover = false

    private let width: CGFloat = 132

    private var progress: Double {
        guard entry.durationMs > 0 else { return 0 }
        return min(1, max(0, Double(entry.positionMs) / Double(entry.durationMs)))
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                Artwork(url: entry.episode.artworkUrl, size: width, corner: 12)
                    .shadow(color: .black.opacity(hover ? 0.20 : 0.10),
                            radius: hover ? 12 : 6, y: hover ? 5 : 3)
                Text(entry.episode.title)
                    .font(.callout).fontWeight(.medium)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(width: width, height: 40, alignment: .topLeading)
                // 细进度条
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
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.18), value: hover)
    }
}
