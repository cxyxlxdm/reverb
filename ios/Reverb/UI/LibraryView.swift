import SwiftUI

/// 音阁入口顺序与 Android、鸿蒙一致。iOS 的电台保留在底部导航。
enum LibrarySection: String, CaseIterable, Identifiable {
    case subscriptions = "订阅"
    case favorites = "收藏"
    case downloads = "下载"
    case queue = "待播"
    case history = "历史"
    case notes = "批注"
    case bilibili = "哔哩哔哩"
    case music = "音乐"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .subscriptions: "square.stack.fill"
        case .favorites: "heart"
        case .downloads: "arrow.down.to.line"
        case .queue: "list.bullet"
        case .history: "clock.arrow.circlepath"
        case .notes: "square.and.pencil"
        case .bilibili: "play.rectangle.fill"
        case .music: "music.note.list"
        }
    }
}

struct LibraryView: View {
    @ObservedObject private var navigation = NavigationStore.shared
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var settings: SettingsStore
    @State private var showListenStats = false
    @State private var queuedCount = 0

    private func count(_ section: LibrarySection) -> Int {
        switch section {
        case .downloads: env.downloads.downloads.count
        case .queue: queuedCount
        case .notes: env.notes.notes.count
        default: 0
        }
    }
    let scrollTopToken: Int

    var body: some View {
        let accent = Theme.accent(settings.accentIndex)
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(LibrarySection.allCases.filter { !navigation.value.disabled.contains(String(describing: $0)) }) { section in
                        if section == .bilibili {
                            Color.clear.frame(height: 16).accessibilityHidden(true)
                        } else if section != .subscriptions {
                            PageDivider()
                                .padding(.horizontal, Metrics.pagePadding)
                                .padding(.leading, 52)
                        }
                        NavigationLink(value: section) {
                            HStack(spacing: 14) {
                                Image(systemName: section.symbol)
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(accent)
                                    .frame(width: 38, height: 38)
                                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                                    .accessibilityHidden(true)
                                Text(LocalizedStringKey(section.rawValue))
                                    .font(.body)
                                let number = count(section)
                                Spacer(minLength: 0)
                                if number > 0 {
                                    Text(verbatim: String(number))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .layoutPriority(1)
                                        .accessibilityHidden(true)
                                }
                                Image(systemName: "chevron.forward")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 13)
                            .padding(.horizontal, Metrics.pagePadding)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(Text(verbatim: count(section) > 0 ? String(count(section)) : ""))
                        .id(section)
                    }
                }
                .frame(maxWidth: Metrics.contentMaxWidth)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: scrollTopToken) { _, _ in
                proxy.scrollTo(LibrarySection.subscriptions, anchor: .top)
            }
        }
        // 只观察手动队列数量，避免播放进度变化刷新音阁菜单。
        .onReceive(env.player.$userQueue.map(\.count).removeDuplicates()) { queuedCount = $0 }
        .pageSurface()
        .navigationTitle("音阁")
        .toolbarTitleDisplayMode(.inlineLarge)
        .sheet(isPresented: $showListenStats) {
            ListenStatsView()
                .environmentObject(env.listenStats)
                .environmentObject(settings)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showListenStats = true } label: {
                    Image(systemName: "chart.bar.xaxis")
                }
                .accessibilityLabel(Text("收听时长"))
            }
        }
    }
}

struct LibrarySectionView: View {
    @ObservedObject private var navigation = NavigationStore.shared
    let section: LibrarySection
    let scrollTopToken: Int
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var downloads: DownloadStore
    @EnvironmentObject var downloadManager: DownloadManager

    private static let topAnchor = "library-top"

    @State private var pendingDelete: Episode?
    @State private var pendingNoteDelete: EpisodeNote?
    @State private var editingNote: EpisodeNote?
    @State private var confirmClearHistory = false
    /// 每次推入子页时独立持有多选状态。
    @StateObject private var selection = EpisodeSelection()

    private var accent: Color { Theme.accent(settings.accentIndex) }
    /// 订阅网格列宽:adaptive 只给 minimum、**不给 maximum**。
    /// 给了 maximum 后 SwiftUI 会按卡片内容的 intrinsic size 在 [min, max] 区间里挑列宽,
    /// 首行那张 16:9 封面就把自己那一列顶宽约 36%,后面各行才等宽(见 H307)。
    /// 去掉 maximum 后,列数由可用宽度与 minimum 决定,可用宽度再等分给各列:
    /// 屏幕/窗口宽度变化时列数可增减,但同一行的列宽始终相等,也不依赖封面像素尺寸。
    private let columns = [GridItem(.adaptive(minimum: Metrics.cardMin),
                                    spacing: Metrics.gridSpacing)]

    /// 当前子页可多选的那些集(全选与入队都以它为准 —— 被 Lazy 容器回收的行不参与)。
    private var selectableItems: [Episode] {
        switch section {
        case .favorites: return env.favorites.favorites
        case .downloads: return downloads.downloads.map(\.episode)
        case .history: return env.history.history.map(\.episode)
        default: return []
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            page
                .environment(\.moduleTopToken, scrollTopToken)
                .onChange(of: scrollTopToken) { _, _ in
                    if section != .music && section != .bilibili { scrollToTop(proxy) }
                }
        }
    }

    /// 回顶。待播页是 SwiftUI `List`,零高锚点插进去会变成一行空行,
    /// 所以它直接定位到队列第一条;其余五个播客子页都是 `ScrollView` + 共同锚点。
    private func scrollToTop(_ proxy: ScrollViewProxy) {
        if section == .queue {
            if let first = player.userQueue.first { proxy.scrollTo(first.id, anchor: .top) }
        } else {
            proxy.scrollTo(Self.topAnchor, anchor: .top)
        }
    }

    private var page: some View {
        Group {
            if navigation.value.disabled.contains(String(describing: section)) {
                Text("暂时无法打开此入口")
            } else {
            switch section {
            case .subscriptions: subscriptionsGrid
            case .favorites: favoritesList
            case .downloads: downloadsList
            case .queue: PlaybackQueueList()
            case .history: historyList
            case .notes: notesList
            case .music: MusicLibraryView()
            case .bilibili: BilibiliFollowSheet(embedded: true)
            }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.selecting {
                let shown = selectableItems
                EpisodeSelectionBar(
                    count: selection.picked.count,
                    allSelected: selection.picked.count >= shown.count,
                    onAll: { selection.picked = Set(shown.map(\.id)) },
                    onEnqueue: {
                        selection.enqueue(from: shown, using: player,
                                          log: "列=\(section.rawValue)")
                    },
                    onExit: { selection.reset() },
                    accent: accent)
            }
        }
        .selectionToast(selection)
        .pageSurface()
        .navigationTitle(Text(LocalizedStringKey(section.rawValue)))
        .navigationBarTitleDisplayMode(.inline)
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
        .sheet(item: $editingNote) { note in
            NoteEditor(note: note, accent: accent) { text in
                env.notes.edit(note.noteId, text: text)
            }
        }
        .sheet(isPresented: $confirmClearHistory) {
            ManageHistorySheet(store: env.history)
        }
        .toolbar {
            if section == .subscriptions {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        settings.subsGrid.toggle()
                    } label: {
                        // 图标画的是「切换后的目标布局」(与 Android `LibraryScreen` 同一条)。
                        Image(systemName: settings.subsGrid ? "list.bullet" : "square.grid.2x2")
                    }
                    .accessibilityLabel(Text("切换订阅排列"))
                }
            }
            if section == .favorites || section == .downloads {
                ToolbarItem(placement: .topBarTrailing) {
                    PlayModeButton(tag: section == .favorites ? ListTag.fav : ListTag.dl)
                }
            }
            if section == .history && (!env.history.history.isEmpty || !env.history.resumePoints.isEmpty) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { confirmClearHistory = true } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel(Text("管理播放历史"))
                }
            }
        }
    }

    // MARK: - 订阅

    private var subscriptionsGrid: some View {
        Group {
            if env.subscriptions.subscriptions.isEmpty {
                StateView(symbol: "books.vertical", text: "还没有订阅任何节目")
            } else if settings.subsGrid {
                ScrollView {
                    Color.clear.frame(height: 0).id(Self.topAnchor)
                    LazyVGrid(columns: columns, spacing: Metrics.gridSpacing) {
                        ForEach(env.subscriptions.subscriptions) { p in
                            NavigationLink(value: p) { PodcastCard(podcast: p) }
                                .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.bottom, Metrics.sectionSpacing)
                }
            } else {
                // 默认是列表:与 Android `SubscriptionsSection(gridLayout=false)` 同一条,
                // 宫格是用户显式打开的那一档。
                ScrollView {
                    Color.clear.frame(height: 0).id(Self.topAnchor)
                    LazyVStack(spacing: 0) {
                        ForEach(env.subscriptions.subscriptions) { p in
                            NavigationLink(value: p) {
                                PodcastListRow(podcast: p)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: Metrics.contentMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 4)
                }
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
                    Color.clear.frame(height: 0).id(Self.topAnchor)
                    LazyVStack(spacing: 0) {
                        ForEach(items) { ep in
                            HStack(spacing: 10) {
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
                                    },
                                    onEnterSelection: { selection.enter(ep.id) })
                                if !selection.selecting {
                                    Button { env.favorites.toggle(ep) } label: {
                                        Image(systemName: "heart.fill")
                                            .foregroundStyle(accent)
                                            .frame(width: 32, height: 32)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("取消收藏"))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: - 下载

    private var downloadsList: some View {
        let tasks = downloadManager.transfers.values.sorted { $0.id < $1.id }
        return Group {
            if downloads.downloads.isEmpty && tasks.isEmpty {
                StateView(symbol: "arrow.down.circle", text: "还没有离线下载的单集")
            } else {
                let items = downloads.downloads.map { $0.episode }
                ScrollView {
                    Color.clear.frame(height: 0).id(Self.topAnchor)
                    LazyVStack(spacing: 0) {
                        ForEach(tasks) { task in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(task.episode.title).lineLimit(2)
                                    Text(task.episode.podcastTitle).font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                DownloadTaskButton(transfer: task)
                                if task.failed {
                                    Button { downloadManager.cancel(task.id) } label: {
                                        Image(systemName: "xmark").frame(width: 44, height: 44)
                                    }.accessibilityLabel(Text("移除失败任务"))
                                }
                            }.padding(.vertical, 8)
                            Divider()
                        }
                        ForEach(items) { ep in
                            HStack(spacing: 10) {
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
                                    },
                                    onEnterSelection: { selection.enter(ep.id) })
                                if !selection.selecting {
                                    Button { pendingDelete = ep } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.secondary)
                                            .frame(width: 32, height: 32)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("删除下载"))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: - 历史

    private var historyList: some View {
        Group {
            if env.history.history.isEmpty {
                StateView(symbol: "clock.arrow.circlepath", text: "暂无播放历史")
            } else {
                let items = env.history.history.map { $0.episode }
                ScrollView {
                    Color.clear.frame(height: 0).id(Self.topAnchor)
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
                                },
                                onEnterSelection: { selection.enter(ep.id) })
                            // 这里**不能**再挂一层 `.contextMenu`:外层会整份顶掉行内那颗
                            // `EpisodeActionMenu`(收藏/待播/下一集/下载与「标记为未播完」全都消失)。
                            // 反向撤销已经由 `EpisodeActionMenu` 自己给(isPlayed 时出现)。
                        }
                    }
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    // MARK: - 批注

    private var notesList: some View {
        Group {
            if env.notes.notes.isEmpty {
                StateView(symbol: "square.and.pencil", text: "还没有写过批注")
            } else {
                ScrollView {
                    Color.clear.frame(height: 0).id(Self.topAnchor)
                    LazyVStack(spacing: 0) {
                        NoteReplayEntry()
                        ForEach(env.notes.notes) { n in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 12) {
                                    Button { playNote(n) } label: {
                                        Label(Fmt.clock(n.positionMs), systemImage: "play.fill")
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .padding(.horizontal, 12).padding(.vertical, 6)
                                            .background(accent.opacity(0.12), in: Capsule())
                                            .frame(minHeight: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(accent)
                                    .accessibilityLabel(Text("回到那一秒"))
                                    .accessibilityValue(Text(verbatim: Fmt.spokenClock(n.positionMs)))
                                    .accessibilityIdentifier("note.play")
                                    Spacer(minLength: 0)
                                    Button { pendingNoteDelete = n } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.secondary)
                                            .frame(width: 44, height: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("删除批注"))
                                    .accessibilityIdentifier("note.delete")
                                }

                                Button { editingNote = n } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                                        Text(n.text)
                                            .font(.headline.weight(.medium))
                                            .lineSpacing(2)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                            .foregroundStyle(isNoteCurrent(n) ? accent : .primary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        Image(systemName: "pencil")
                                            .foregroundStyle(.secondary)
                                            .frame(width: 44)
                                            .accessibilityHidden(true)
                                    }
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("编辑批注"))
                                .accessibilityValue(Text(n.text))
                                .accessibilityIdentifier("note.edit")

                                HStack(spacing: 10) {
                                    EpisodeArtworkLink(episode: n.episode, size: 44, corner: 8)
                                    Text([n.episode.podcastTitle, n.episode.title]
                                        .filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            .padding(.vertical, 10)
                            PageDivider()
                        }
                    }
                    .padding(.horizontal, Metrics.pagePadding)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private func isNoteCurrent(_ n: EpisodeNote) -> Bool { player.current?.id == n.episode.id }

    private var noteDeleteMessage: String {
        let text = pendingNoteDelete?.text ?? ""
        return String(format: NSLocalizedString("将删除这条批注，无法恢复。\n\n「%@」",
                                                comment: "批注二次确认:正文带上被删的那句话"), text)
    }

    private func playNote(_ n: EpisodeNote) {
        Log.i("UI", "播放批注 @\(n.positionMs)ms id=\(n.episode.id)")
        player.playAt(n.episode, startMs: n.positionMs)
    }
}

/// 订阅列表形态的一行(宫格之外的另一档)。与 Android `PodcastListItem` 同信息量:
/// 封面 + 频道名 + 作者 + 右箭头。
private struct PodcastListRow: View {
    let podcast: Podcast

    var body: some View {
        HStack(spacing: 12) {
            Artwork(url: podcast.artworkUrl, size: 54, corner: 10)
            VStack(alignment: .leading, spacing: 4) {
                Text(podcast.title)
                    .font(.headline).fontWeight(.medium)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !podcast.author.isEmpty {
                    Text(podcast.author)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

private struct ManageHistorySheet: View {
    @ObservedObject var store: HistoryStore
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @State private var onlyPlayed = false
    @State private var keepPositions = true

    private var count: Int { onlyPlayed ? store.history.filter(\.played).count : store.history.count }
    private var canClear: Bool { count > 0 || (!onlyPlayed && !keepPositions && store.unfinishedCount > 0) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("清理范围", selection: $onlyPlayed) {
                        Text("仅清已听完").tag(true)
                        Text("清全部历史").tag(false)
                    }
                    .pickerStyle(.inline)
                } footer: {
                    Text(String(format: NSLocalizedString("将清理 %d 条播放历史。", comment: ""), count))
                }
                if !onlyPlayed && store.unfinishedCount > 0 {
                    Section {
                        Toggle("保留未听完的播放进度", isOn: $keepPositions)
                    } footer: {
                        let format = keepPositions
                            ? NSLocalizedString("保留 %d 集的进度。再次播放时可从原处继续。", comment: "")
                            : NSLocalizedString("将同时删除 %d 集的续播位置，无法恢复。", comment: "")
                        Text(String(format: format, store.unfinishedCount))
                            .foregroundStyle(keepPositions ? Color.secondary : .red)
                    }
                }
                Button("确认清理", role: .destructive) {
                    player.saveProgress()
                    store.clear(onlyPlayed: onlyPlayed, keepPositions: keepPositions)
                    dismiss()
                }
                .disabled(!canClear)
            }
            .pageSurface()
            .navigationTitle("管理播放历史")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
