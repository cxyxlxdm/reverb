import SwiftUI

/// 同一份选择驱动侧栏和窄窗目录，窗口变宽时恢复用户的折叠偏好。
struct LibraryView: View {
    @Environment(\.columnActive) private var columnActive
    enum Section: String, CaseIterable, Identifiable, Hashable {
        case subscriptions = "我的订阅"
        case favorites = "收藏"
        case downloads = "下载"
        case queue = "待播"
        case history = "播放历史"
        case notes = "批注"
        case bilibili = "哔哩哔哩"
        case music = "音乐"
        case radio = "直播电台"
        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .subscriptions: return "square.stack"
            case .favorites: return "heart"
            case .downloads: return "arrow.down.circle"
            case .queue: return "text.badge.plus"
            case .history: return "clock.arrow.circlepath"
            case .notes: return "square.and.pencil"
            case .music: return "music.note"
            case .bilibili: return "play.rectangle"
            case .radio: return "radio"
            }
        }
    }

    @ObservedObject private var navigation = NavigationStore.shared
    struct Directory {
        static let width: CGFloat = 208
        let sidebar: Bool
        let sections: [Section]

        init(compact: Bool, collapsed: Bool, radioEnabled: Bool, disabled: Set<String> = []) {
            sidebar = !compact && !collapsed
            sections = Section.allCases.filter { (radioEnabled || $0 != .radio) && !disabled.contains(String(describing: $0)) }
        }
    }

    @Environment(\.desktopLayout) private var layout
    @SceneStorage("library.sidebar.collapsed") private var collapsed = false
    @FocusState private var directoryFocused: Bool
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var settings: SettingsStore
    @Binding var path: [Podcast]
    @State private var historyRange = LibraryHistoryRange.all
    @State private var reading = LibraryReading()
    @State private var selected: Section = .subscriptions
    @State private var showListenStats = false

    private var directory: Directory {
        Directory(compact: layout.compact, collapsed: collapsed, radioEnabled: settings.radioEnabled, disabled: navigation.value.disabled)
    }

    private var sidebar: some View {
        List(directory.sections, selection: Binding<Section?>(
            get: { selected }, set: { if let value = $0 { selected = value } }
        )) { section in
            Label(LocalizedStringKey(section.rawValue), systemImage: section.symbol)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 4)
                .tag(section)
        }
        .listStyle(.sidebar)
        .accessibilityLabel(Text("音阁目录"))
        .frame(width: Directory.width)
    }

    private var dropdown: some View {
        HStack {
            Picker("音阁目录", selection: $selected) {
                ForEach(directory.sections) { section in
                    Label(LocalizedStringKey(section.rawValue), systemImage: section.symbol)
                        .tag(section)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: Directory.width)
            Spacer()
        }
        .padding(.horizontal, Metrics.pagePadding)
        .padding(.vertical, 8)
    }

    private var focusBorder: some View {
        RoundedRectangle(cornerRadius: 6)
            .strokeBorder(Color.accentColor, lineWidth: directoryFocused ? 2 : 0)
            .allowsHitTesting(false)
    }

    var body: some View {
        HStack(spacing: 0) {
            if directory.sidebar {
                // 隐藏列仍保持详情滚动位置，但原生 List 即使禁用也能被 Tab 选中。
                if columnActive {
                    sidebar.focused($directoryFocused)
                        .overlay { focusBorder }
                } else {
                    Color.clear.frame(width: Directory.width)
                }
                Divider()
            }
            VStack(spacing: 0) {
                if !directory.sidebar {
                    dropdown.focused($directoryFocused)
                        .overlay { focusBorder }
                    Divider()
                }
                LibrarySectionPage(segment: selected, historyRange: $historyRange)
                    .environment(\.libraryReading, reading)
                    .id(selected)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: selected) { _ in path = [] }
        .onChange(of: directory.sections) { sections in
            if !sections.contains(selected) { selected = .subscriptions; path = [] }
        }
        .onChange(of: settings.radioEnabled) { enabled in
            if !enabled && selected == .radio {
                selected = .subscriptions
                path = []
            }
        }
        .toolbar {
            if columnActive {
                if !layout.compact {
                    ToolbarItem(placement: .navigation) {
                        Button { collapsed.toggle() } label: {
                            Label(collapsed ? "显示音阁侧栏" : "隐藏音阁侧栏", systemImage: "sidebar.left")
                        }
                        .help(collapsed ? Text("显示音阁侧栏") : Text("隐藏音阁侧栏"))
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showListenStats = true } label: {
                        Label("收听时长", systemImage: "chart.bar.xaxis")
                    }
                    .help("收听时长")
                }
            }
        }
        .sheet(isPresented: $showListenStats) {
            ListenStatsView()
                .environmentObject(env.listenStats)
                .environmentObject(settings)
                .themedSheet(settings)
                .neutralInitialFocus()
        }
    }
}

/// 音阁某个 tab 的内容:订阅 / 收藏 / 下载 / 待播 / 历史 / 批注 / 哔哩哔哩 / 电台。
/// 由侧栏或下拉目录直接切换(不再推子页);工具栏只放当前 tab 自己的动作。
struct LibrarySectionPage: View {
    @Environment(\.columnActive) private var columnActive
    let segment: LibraryView.Section
    @Binding var historyRange: LibraryHistoryRange

    private var historyEpisodes: [Episode] {
        guard let interval = historyRange.interval(at: Date()) else { return env.history.history.map(\.episode) }
        let start = interval.start.timeIntervalSince1970
        let end = interval.end.timeIntervalSince1970
        return env.history.history.compactMap { (start..<end).contains($0.updatedAt) ? $0.episode : nil }
    }

    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var downloads: DownloadStore
    @EnvironmentObject var downloadManager: DownloadManager

    @State private var pendingDelete: Episode?
    @State private var pendingNoteDelete: EpisodeNote?
    @State private var confirmClearHistory = false
    @State private var confirmClearQueue = false
    /// 多选批量加入待播。桌面形态:工具栏「选择」进入,不做手机那条长按浮条(见 M5)。
    /// 状态放在 `EpisodeSelection` 里,每个子页各持一份(离开子页即清空)。
    @StateObject private var selection = EpisodeSelection()

    /// 当前分段里**能批量处理的那一份**列表。订阅/待播/批注不在内:订阅不是单集列表、
    /// 待播本身就是队列本体(往里加自己没有意义)、批注是用户手写的字
    /// (范围与 Android / 鸿蒙同一口径)。
    private var selectableEpisodes: [Episode] {
        switch segment {
        case .favorites: return env.favorites.favorites
        case .downloads: return downloads.downloads.map { $0.episode }
        case .history: return historyEpisodes
        case .subscriptions, .queue, .notes, .music, .bilibili, .radio: return []
        }
    }

    private var accent: Color { Theme.accent(settings.accentIndex) }
    /// 订阅网格列宽:adaptive 只给 minimum、**不给 maximum**。
    /// 给了 maximum 后 SwiftUI 会按卡片内容的 intrinsic size 在 [min, max] 区间里挑列宽,
    /// 首行那张 16:9 封面就把自己那一列顶宽约 36%,后面各行才等宽(见 H307)。
    /// 去掉 maximum 后,列数由可用宽度与 minimum 决定,可用宽度再等分给各列:
    /// 窗口缩放时列数可增减,但同一行的列宽始终相等,也不依赖封面像素尺寸。
    private let columns = [GridItem(.adaptive(minimum: Metrics.cardMin),
                                    spacing: Metrics.gridSpacing)]

    /// 收藏 / 下载两段的「列身份」。同一个串用在**两处**:工具栏那颗模式按钮按它读写
    /// 自己那一格,段内某一行起播时把它随 `playQueue` 传下去(日志里 `tag='…'` 读到的就是它)。
    /// 订阅 / 待播 / 历史三段返回 nil:订阅不是单集列表;待播段右端是「清空」而不是模式
    /// (这一列就是 `player.userQueue` 本体,换模式没有意义);历史的按钮位置也是「清空」。
    ///
    /// **批注段也刻意返回 nil,而且段尾什么都不放**(与 Android / 鸿蒙同一条口径,装机时别当成漏做):
    /// 不放播放模式按钮 —— 点一条批注是「播那一集并跳到那一秒」,它不参与列表播放;
    /// 也不放「清空」—— 用户手写的字不该一键清光,`NoteStore` 因此压根没有 clear。
    private var segmentTag: String? {
        switch segment {
        case .favorites: return ListTag.fav
        case .downloads: return ListTag.dl
        case .subscriptions, .queue, .history, .notes, .music, .bilibili, .radio: return nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch segment {
                case .subscriptions: subscriptionsGrid
                case .favorites: favoritesList
                case .downloads: downloadsList
                case .queue: queueSegment
                case .history: historyList
                case .notes: notesList
                case .music: MusicLibraryView()
                case .bilibili: BilibiliFollowSheet(embedded: true)
                case .radio: RadioView()
                }
            }
        }
        .confirmationDialog("删除此单集的离线文件?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let ep = pendingDelete { downloadManager.delete(ep.id) }
                pendingDelete = nil
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
        // 批注的二次确认:**正文里带上被删的那句话**(与 Android / 鸿蒙同一口径)。
        // 删的是用户自己写的字,只说"确定删除吗"等于让他凭记忆核对。
        .confirmationDialog("删除批注", isPresented: Binding(
            get: { pendingNoteDelete != nil },
            set: { if !$0 { pendingNoteDelete = nil } }
        ), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let n = pendingNoteDelete { env.notes.remove(n.noteId) }
                pendingNoteDelete = nil
            }
            Button("取消", role: .cancel) { pendingNoteDelete = nil }
        } message: {
            Text(noteDeleteMessage)
        }
        // 清空历史:正文照抄 Android `confirm_clear_history`。这里清掉的是收听记录与
        // 续播位置 —— 桌面没有第二条路径能把它们补回来(见 docs/MACOS-GAPS.md M1)。
        .confirmationDialog("清空播放历史?", isPresented: $confirmClearHistory, titleVisibility: .visible) {
            Button("清空", role: .destructive) { env.history.clear() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空全部收听记录与续播位置。")
        }
        // 待播清空:与队列页那颗同一段正文(那份是一次性清单,清光没有找回办法)。
        .confirmationDialog("清空播放队列?", isPresented: $confirmClearQueue, titleVisibility: .visible) {
            Button("清空", role: .destructive) { player.clearQueue() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清空待播队列中的全部单集，无法恢复。")
        }
        .overlay(alignment: .top) { TopToast(text: selection.toast) }
        .toolbar {
            if columnActive {
                if let tag = segmentTag {
                    ToolbarItem(placement: .primaryAction) {
                        PlayModeButton(tag: tag)
                    }
                }
                if segment == .queue && !player.userQueue.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button(role: .destructive) { confirmClearQueue = true } label: {
                            Label("清空", systemImage: "trash")
                        }
                        .help("清空待播")
                    }
                }
                if segment == .history && !env.history.history.isEmpty && !selection.selecting {
                    ToolbarItem(placement: .primaryAction) {
                        Picker("筛选播放历史", selection: $historyRange) {
                            ForEach(LibraryHistoryRange.allCases, id: \.self) { range in
                                Text(LocalizedStringKey(range.rawValue)).tag(range)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                }
                // 清空会删除所有续播位置，只在全量历史下提供。
                if segment == .history && historyRange == .all && !env.history.history.isEmpty && !selection.selecting {
                    ToolbarItem(placement: .primaryAction) {
                        Button(role: .destructive) { confirmClearHistory = true } label: {
                            Label("清空", systemImage: "trash")
                        }
                        .help("清空播放历史")
                    }
                }
                // 多选只在有单集的三段里出现(订阅是宫格、待播是队列本体、批注不是单集行)。
                if !selectableEpisodes.isEmpty {
                    if selection.selecting {
                        EpisodeBatchToolbar(episodes: selectableEpisodes,
                                            selecting: $selection.selecting, picked: $selection.picked) {
                            selection.enqueue(from: selectableEpisodes, using: player, log: "列=音阁")
                        }
                    } else {
                        ToolbarItem(placement: .primaryAction) {
                            Button { selection.selecting = true } label: {
                                Label("选择", systemImage: "checklist")
                            }
                            .help("选择多集")
                        }
                    }
                }
            }
        }
    }

    // MARK: - 待播

    /// 待播段与队列页共用**同一份 body**(`QueueList`):两端也是这样,
    /// 一份清单两处显示,不各写一遍。区别只在推频道页的方式 —— 这里就在根栈里,
    /// 走 `NavigationLink`;队列页那张 sheet 交给根视图(见 `QueueList` 的参数注释)。
    private var queueSegment: some View {
        QueueList().libraryList(.section(segment))
    }

    // MARK: - 订阅

    private var subscriptionsGrid: some View {
        Group {
            if env.subscriptions.subscriptions.isEmpty {
                StateView(symbol: "books.vertical", text: "还没有订阅任何节目")
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: Metrics.gridSpacing) {
                        ForEach(env.subscriptions.subscriptions) { p in
                            NavigationLink(value: p) { PodcastCard(podcast: p) }
                                .buttonStyle(.plain)
                                .libraryRow(p.id)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.top, 4)
                    .padding(.bottom, Metrics.sectionSpacing)
                }
                .libraryList(.section(segment))
            }
        }
    }

    // MARK: - 收藏

    private var favoritesList: some View {
        Group {
            if env.favorites.favorites.isEmpty {
                StateView(symbol: "heart", text: "还没有收藏的单集")
            } else {
                let items = env.favorites.favorites
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { ep in
                            HStack(spacing: 12) {
                                RoomyEpisodeRow(
                                    episode: ep,
                                    isCurrent: player.current?.id == ep.id,
                                    isPlaying: player.isPlaying,
                                    showPodcast: true,
                                    played: env.history.isPlayed(ep.id),
                                    accent: accent,
                                    selecting: selection.selecting,
                                    selected: selection.picked.contains(ep.id),
                                    onPlay: {
                                        if selection.selecting { selection.toggle(ep) }
                                        else { player.playOrToggle(ep, queue: items, tag: ListTag.fav) }
                                    })
                                    .episodeContextMenu(ep, enabled: !selection.selecting)
                                if !selection.selecting {
                                    Button { env.favorites.toggle(ep) } label: {
                                        Image(systemName: "heart.fill").foregroundStyle(accent)
                                    }
                                    .buttonStyle(.plain)
                                    .help("取消收藏")
                                }
                            }
                            .libraryRow(ep.id)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
                .libraryList(.section(segment))
            }
        }
    }

    // MARK: - 历史

    /// 历史列的反向撤销:只有 `played` 为真的行给(H192 / D7)。
    /// 未播完的行给"标记为未播完"没有意义;而未播完的行也**不该给正向** ——
    /// 浏览列的那颗正向被摘掉的理由见 `EpisodeContextMenu` 注释。
    private func markUnplayedAction(_ ep: Episode) -> (() -> Void)? {
        env.history.isPlayed(ep.id) ? { env.history.markPlayed(ep.id, false) } : nil
    }

    private var historyList: some View {
        let items = historyEpisodes
        return Group {
            if env.history.history.isEmpty {
                StateView(symbol: "clock.arrow.circlepath", text: "暂无播放历史")
            } else if items.isEmpty {
                StateView(symbol: "clock", text: "这段时间没有播放记录")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { ep in
                            RoomyEpisodeRow(
                                episode: ep,
                                isCurrent: player.current?.id == ep.id,
                                isPlaying: player.isPlaying,
                                showPodcast: true,
                                played: env.history.isPlayed(ep.id),
                                accent: accent,
                                selecting: selection.selecting,
                                selected: selection.picked.contains(ep.id),
                                onPlay: {
                                    if selection.selecting { selection.toggle(ep) }
                                    else { player.playOrToggle(ep, queue: items) }
                                })
                                // 反向撤销只给已播完的行(H192 / D7);正向那颗全 App 只有
                                // 发现页「继续收听」卡还有 —— 见 `EpisodeContextMenu` 注释。
                                .episodeContextMenu(ep, enabled: !selection.selecting,
                                                    onMarkUnplayed: markUnplayedAction(ep))
                                .libraryRow(ep.id)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
                .libraryList(.history(historyRange))
                .id(historyRange)
            }
        }
    }

    // MARK: - 批注

    /// 跨单集的一句话时间线,新写的置顶。
    ///
    /// 行的主行是**用户写的那句话**,集名退到副行 —— 这一段要回看的是"当时想到了什么",
    /// 不是又一集列表(与 Android / 鸿蒙同一取舍)。
    private var notesList: some View {
        Group {
            if env.notes.notes.isEmpty {
                StateView(symbol: "square.and.pencil", text: "还没有写过批注")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        NoteReplayEntry()
                        ForEach(env.notes.notes) { n in
                            HStack(spacing: 12) {
                                EpisodeArtworkLink(episode: n.episode, size: 54, corner: 10)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(n.text)
                                        .font(.headline).fontWeight(.medium)
                                        .lineSpacing(2)
                                        .lineLimit(2)
                                        .foregroundStyle(isNoteCurrent(n) ? accent : .primary)
                                    Text("\(Fmt.clock(n.positionMs))  ·  \(n.episode.title)")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture { playNote(n) }

                                Button { playNote(n) } label: {
                                    // **恒为播放图标。** 画暂停图标会承诺一个这里不存在的能力 ——
                                    // 点它永远是「回到那一秒」而不是暂停(另两端那枚 play/pause
                                    // 蒙层是"这一集正在播"的状态指示,桌面端用图标颜色表达同一件事)。
                                    // 图标与动作不一致这件事在播放模式那颗上真栽过,见 H118。
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 28))
                                        .foregroundStyle(isNoteCurrent(n) ? accent : Color.secondary)
                                        .symbolRenderingMode(.hierarchical)
                                }
                                .buttonStyle(.plain)
                                .help("回到那一秒")

                                Button { pendingNoteDelete = n } label: {
                                    Image(systemName: "trash").foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("删除批注")
                            }
                            .padding(.vertical, 14)
                            .frame(minHeight: 74)
                            .libraryRow(n.id)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
                .libraryList(.section(segment))
            }
        }
    }

    /// 这一条批注的那一集是否正在播(只点亮图标,不承担暂停语义)。
    private func isNoteCurrent(_ n: EpisodeNote) -> Bool { player.current?.id == n.episode.id }

    /// 二次确认正文单独成属性,不是风格问题:`String(format: NSLocalizedString(…))` 直接写在
    /// `body` 的闭包里时,整个 `body` 大到 Swift 类型检查器超时(本机 typecheck 实测报
    /// `the compiler is unable to type-check this expression in reasonable time`)。
    /// 同 H86 里「别在插值里叠 .map(String.init)」那条,是同一个编译器的同一个上限。
    private var noteDeleteMessage: String {
        let text = pendingNoteDelete?.text ?? ""
        return String(format: NSLocalizedString("将删除这条批注，无法恢复。\n\n「%@」",
                                                comment: "批注二次确认:正文带上被删的那句话"), text)
    }

    /// 点一行 = 播那一集并**跳到批注的那一秒**,队列只放被点的这一集。
    ///
    /// 走 `player.playAt` 而不是 `playOrToggle`:后者在同一集正在播时会判成「按暂停」,
    /// 于是"点第二条批注想再看一次那一秒"变成了暂停,而用户没有任何反馈可看。
    /// 起点容差也不同 —— 见 `PlayerController.playAt` 与 H127。
    private func playNote(_ n: EpisodeNote) {
        Log.i("UI", "播放批注 @\(n.positionMs)ms id=\(n.episode.id)")
        player.playAt(n.episode, startMs: n.positionMs)
    }

    // MARK: - 下载

    private var downloadsList: some View {
        Group {
            if downloads.downloads.isEmpty {
                StateView(symbol: "arrow.down.circle", text: "还没有离线下载的单集")
            } else {
                let items = downloads.downloads.map { $0.episode }
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { ep in
                            HStack(spacing: 12) {
                                RoomyEpisodeRow(
                                    episode: ep,
                                    isCurrent: player.current?.id == ep.id,
                                    isPlaying: player.isPlaying,
                                    showPodcast: true,
                                    played: env.history.isPlayed(ep.id),
                                    accent: accent,
                                    selecting: selection.selecting,
                                    selected: selection.picked.contains(ep.id),
                                    onPlay: {
                                        if selection.selecting { selection.toggle(ep) }
                                        else { player.playOrToggle(ep, queue: items, tag: ListTag.dl) }
                                    })
                                    .episodeContextMenu(ep, enabled: !selection.selecting)
                                if !selection.selecting {
                                    Button { pendingDelete = ep } label: {
                                        Image(systemName: "trash").foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help("删除下载")
                                }
                            }
                            .libraryRow(ep.id)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
                .libraryList(.section(segment))
            }
        }
    }
}
