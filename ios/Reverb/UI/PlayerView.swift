import SwiftUI
import UIKit

/// 全屏播放页:封面 + 进度 + 传输控制 + 倍速/收藏/睡眠/印记/批注/逐字稿。
///
/// 与 macOS 版同一套播放语义,布局改成触屏形态:简介与逐字稿各自成 sheet,
/// 不再做桌面那条横滑轮播(手机上横滑与返回手势打架,且一屏放不下三页)。
struct PlayerView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var compactPlayback = false
    @State private var dragging = false
    @State private var dragValue: Double = 0
    @State private var stampTarget: Episode?
    @State private var showFootprint = false
    @State private var stampChange: StampStore.Change?
    /// 按下「写批注」那一下冻结的时间与那一集:弹层开着时播放器还在走、也可能换集,
    /// 用实时值会把批注挂到错误的位置或错误的一集上(与 macOS 同一条门)。
    private struct NoteTarget: Identifiable {
        let id = UUID()
        let episode: Episode
        let positionMs: Int
    }
    @State private var noteTarget: NoteTarget?
    @State private var showTranscript = false
    @State private var transcriptLine: Int?
    @State private var notesParagraph: Int?
    @State private var showQueue = false
    @State private var showNotes = false
    /// 章表弹层。手机上用一个 sheet(与逐字稿/简介同一种容器),不用 popover。
    @AppStorage("chapterArc") private var chapterArc = true
    @State private var showChapters = false
    @State private var channel: Podcast?
    @State private var noteParagraphs: [String] = []
    @State private var noteForEpisode = ""
    /// 剪藏同样要冻结「按下那一刻」的集与位置:渲染封面要等一次网络/磁盘读,
    /// 用实时值会在等待期间换成下一集或往后跑几秒(与批注同一条门)。
    @State private var postcard: SoundMoment?

    @EnvironmentObject private var downloads: DownloadStore
    @EnvironmentObject private var downloadManager: DownloadManager
    @State private var confirmDeleteDownload = false
    /// 确认框开着时播放器可能已自动续播到下一集,删除的必须是按下那一下的那一集。
    @State private var pendingDeleteDownload: String?

    @State private var night = false
    private let sleepMinutes = [15, 30, 45, 60]
    private let seals: [(seal: String, label: String)] = [
        ("喜", "开心"), ("暖", "治愈"), ("燃", "热血"),
        ("惊", "震撼"), ("思", "沉思"), ("悟", "领悟"),
        ("悲", "难过"), ("怒", "愤怒"), ("疲", "疲惫")
    ]

    private var accent: Color { Theme.accent(env.settings.accentIndex) }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let ep = player.current {
                content(ep)
            } else {
                Spacer()
                Text("没有正在播放的内容").foregroundStyle(.secondary)
                Spacer()
            }
        }
        .pageSurface()
        .background(Color(.systemBackground))
        .overlay(alignment: .top) {
            if let change = stampChange, change.saved.episodeId == player.current?.id,
               env.stamps.stamps.contains(change.saved) {
                stampNotice(change).padding(.top, 58)
            } else if let point = player.episodeReturn {
                EpisodeReturnButton(point: point).padding(.top, 58)
            }
        }
        .task(id: player.current?.id) {
            stampTarget = nil
            stampChange = nil
            transcriptLine = nil
            notesParagraph = nil
            // 切集时把章表状态机复位(**不发请求**,见 `ChapterStore.prepare`)
            if let id = player.current?.id { env.chapters.prepare(episodeId: id) }
        }
        #if DEBUG
        // 模拟器没有点击注入工具(没有 WDA):`-open-chapters` 让章表弹层自己弹出来,
        // 用来验收「请求 → 列表 → 当前章高亮」这一屏。只在 Debug 包,TestFlight 里不存在。
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-open-chapters") {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    showChapters = true
                }
            }
        }
        #endif
        .sheet(isPresented: $showFootprint) {
            FootprintView().environmentObject(env).environmentObject(settings)
        }
        .sheet(item: $stampTarget) { stampSheet($0) }
        .sheet(item: $noteTarget) { target in
            noteComposer(target.episode, positionMs: target.positionMs)
        }
        .sheet(isPresented: $showTranscript) {
            if let ep = player.current { transcriptSheet(ep) }
        }
        .sheet(isPresented: $showChapters) {
            if let ep = player.current { chapterSheet(ep) }
        }
        .sheet(isPresented: $showQueue) {
            QueueView()
                .environmentObject(player)
                .environmentObject(env.settings)
        }
        .sheet(isPresented: $showNotes) {
            if let ep = player.current { descriptionSheet(ep) }
        }
        .fullScreenCover(isPresented: $night) { NightPlayer() }
        .sheet(item: $postcard) { SoundPostcard(moment: $0) }
        .sheet(item: $channel) { p in
            NavigationStack {
                PodcastDetailView(podcast: p)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("完成") { channel = nil }
                        }
                    }
            }
            .environmentObject(env)
            .environmentObject(player)
            .environmentObject(env.settings)
        }
        .confirmationDialog("删除此单集的离线文件?", isPresented: $confirmDeleteDownload,
                            titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let id = pendingDeleteDownload { env.downloadManager.delete(id) }
                pendingDeleteDownload = nil
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("关闭"))
            Spacer()
            Text("正在播放").font(.headline)
            Spacer()
            // 设置里关掉投播后入口整条不出现(系统接收端面板本身仍在系统层,这里只管入口)。
            if settings.castEnabled {
                AirPlayRouteButton(tint: UIColor(accent))
                    .frame(width: 44, height: 44)
                    .accessibilityLabel(Text("投放"))
            }
            Menu {
                Button(role: .destructive) {
                    dismiss()
                    player.closeWithUndo()
                } label: {
                    Label("关闭播放器", systemImage: "xmark")
                }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Text("更多"))
        }
        .padding(.horizontal, 4)
    }

    private func content(_ ep: Episode) -> some View {
        GeometryReader { viewport in
            let height = viewport.size.height
            let side = min(260, max(160, height - 414))
            ScrollView {
                VStack(spacing: height < 660 ? 16 : 24) {
                    if ep.isMusic {
                        MusicPlaybackPages(ep: ep, side: side) { artwork(ep, side: side) }
                    } else {
                        VStack(spacing: 12) {
                            artwork(ep, side: side)
                            readingLinks(ep)
                        }
                    }
                    titleBlock(ep)
                    VStack(spacing: 2) {
                        if !ep.isMusic && hasChapters(ep) { chapterEntry(ep) }
                        seekBar(ep)
                    }
                    controls(ep, viewportHeight: height)
                    if ep.isMusic { MusicActions(ep: ep) } else { actionRow(ep) }
                }
                .padding(.horizontal, 24)
                // 为悬浮条留出最后一行的滚动空间。固定留白，避免切换时改变滚动边界。
                .padding(.bottom, 80)
            }
            .coordinateSpace(name: "episodeViewport")
            .overlay(alignment: .bottom) {
                if compactPlayback { compactBar(ep) }
            }
        }
    }

    private func compactBar(_ ep: Episode) -> some View {
        HStack(spacing: 12) {
            Text(ep.title).font(.subheadline.weight(.medium)).lineLimit(1)
            Spacer(minLength: 0)
            if !ep.isLive {
                Text(Fmt.clock(player.positionMs)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityLabel(Text(verbatim: Fmt.spokenClock(player.positionMs)))
            }
            playButton(size: 36)
                .frame(width: 44, height: 44)
                .accessibilityIdentifier("player.compact")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func canReadTranscript(_ ep: Episode) -> Bool {
        !ep.isLive && !BilibiliSource.isPseudo(ep.feedUrl) && !BilibiliSource.isPseudo(ep.audioUrl)
            && (env.settings.transcriptionEnabled || !ep.transcriptUrl.isEmpty)
    }

    private func readingLinks(_ ep: Episode) -> some View {
        HStack(spacing: 0) {
            Button { showNotes = true } label: {
                Label("简介", systemImage: "text.alignleft")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("player.notes")
            if canReadTranscript(ep) {
                PageDivider().frame(height: 18)
                Button { showTranscript = true } label: {
                    Label("逐字稿", systemImage: "text.viewfinder")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("player.transcript")
            }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(accent)
        .buttonStyle(.plain)
        .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - 封面

    private func artwork(_ ep: Episode, side: CGFloat) -> some View {
        ZStack {
            InkWave(color: accent, animating: player.isPlaying)
                .frame(height: side)
            if ep.isMusic && ep.artworkUrl.isEmpty {
                MusicRecord(size: side)
            } else {
                SquareArtwork(url: ep.artworkUrl, corner: 18,
                    channel: CoverArt.channel(for: ep, in: env.subscriptions.subscriptions))
                    .frame(maxWidth: side)
                    .overlay {
                        ChapterArc(ep: ep, store: env.chapters, position: player.positionMs,
                                   duration: player.durationMs, tint: accent)
                    }
                    .shadow(color: .black.opacity(0.22), radius: 16, y: 8)
                    .padding(.horizontal, 20)
            }
        }
        .padding(.top, 8)
    }

    private func titleBlock(_ ep: Episode) -> some View {
        VStack(spacing: 6) {
            Text(ep.title)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .lineLimit(3)
            if ep.isOnlineMusic {
                let source = ep.isNeteaseMusic ? NSLocalizedString("网易云", comment: "") : "Audius"
                Text(verbatim: [ep.podcastTitle, source].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.callout).foregroundStyle(.secondary).lineLimit(1)
            } else if ep.isMusic || ep.feedUrl.isEmpty {
                Text(ep.podcastTitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Button {
                    channel = Podcast(id: ep.feedUrl, title: ep.podcastTitle, author: "",
                                      artworkUrl: ep.artworkUrl, feedUrl: ep.feedUrl)
                } label: {
                    Text(ep.podcastTitle)
                        .font(.callout)
                        .foregroundStyle(accent)
                        .lineLimit(1)
                }
                .accessibilityLabel(Text("查看频道"))
            }
        }
    }

    // MARK: - 进度

    /// 判据同 macOS:`isLive && durationMs <= 0`。有限时长的流报出时长后,
    /// 进度条与快进快退重新有意义,不该再装作直播。
    private func seekBar(_ ep: Episode) -> some View {
        // 冷启动恢复成**暂停**态时 `player.durationMs` 还是 0(AVPlayer 的时长要等
        // item 加载后由 tick 填,暂停不 tick),于是总时长显示 0:00、滑杆按 0...1 判满格。
        // 这里退到条目自带时长;真正报出时长后仍以播放器为准(直播流时长可能变)。
        let totalMs = player.durationMs > 0 ? player.durationMs : max(0, ep.durationSec * 1000)
        return Group {
            if ep.isLive && player.durationMs <= 0 {
                HStack(spacing: 8) {
                    Circle().fill(.red).frame(width: 8, height: 8)
                    Text("直播中").font(.callout).foregroundStyle(.red)
                }
                .frame(height: 34)
            } else {
                VStack(spacing: 2) {
                    let position = dragging ? Int(dragValue) : player.positionMs
                    let sections = env.chapters.episodeId == ep.id ? env.chapters.chapters : []
                    let marks = ep.isMusic ? [] : AudioMark.sorted(episode: ep, duration: totalMs, notes: env.notes.notes, chapters: sections)
                    if !marks.isEmpty && totalMs > 0 {
                        MarkedTrack(marks: marks, duration: totalMs, position: player.positionMs, accent: accent) { ms in
                            if player.current?.id == ep.id { player.seek(toMs: ms) }
                        }
                        .id(ep.id)
                        .zIndex(5)
                    } else {
                        Slider(
                            value: Binding(
                                get: { dragging ? dragValue : Double(player.positionMs) },
                                set: { dragValue = $0 }
                            ),
                            in: 0...Double(max(1, totalMs)),
                            onEditingChanged: { editing in
                                if editing { dragging = true }
                                else { player.seek(toMs: Int(dragValue)); dragging = false }
                            }
                        )
                        .tint(accent)
                        .accessibilityValue(Text(verbatim: Fmt.spokenClock(position)))
                    }
                    HStack {
                        Text(Fmt.clock(position))
                            .accessibilityLabel(Text(verbatim: Fmt.spokenClock(position)))
                            .accessibilityIdentifier("player.elapsed")
                        Spacer()
                        Text(Fmt.clock(totalMs))
                            .accessibilityLabel(Text(verbatim: Fmt.spokenClock(totalMs)))
                            .accessibilityIdentifier("player.total")
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 章节

    /// 只认有章表、且不是"没有时间轴的直播"的集(判据与 `seekBar` 同一把尺)
    private func hasChapters(_ ep: Episode) -> Bool {
        !(ep.isLive && player.durationMs <= 0) && !ep.chaptersUrl.isEmpty
            && !(env.chapters.episodeId == ep.id && env.chapters.state == .empty)
    }

    /// 只在主动打开章表后展示序号。未加载时不为预览发起网络请求。
    private func chapterEntry(_ ep: Episode) -> some View {
        let store = env.chapters
        let index = store.episodeId == ep.id && store.state == .done ? store.index(atMs: player.positionMs) : -1
        let active = store.chapters.indices.contains(index)
        return Button { showChapters = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        if active {
                            Text(String(format: "%02d / %02d", index + 1, store.chapters.count))
                                .monospacedDigit()
                        }
                        Text("章节")
                    }
                    .font(.subheadline.weight(.semibold))
                    if active && !store.chapters[index].title.isEmpty {
                        Text(store.chapters[index].title)
                            .font(.callout)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .foregroundStyle(.primary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.callout.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(accent)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("player.chapters")
    }

    private func chapterSheet(_ ep: Episode) -> some View {
        NavigationStack {
            VStack {
                Toggle("封面章节进度", isOn: $chapterArc).padding(.horizontal, 20)
                chapterBody(ep)
            }
                .pageSurface()
                .navigationTitle("章节")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") { showChapters = false }
                    }
                }
        }
        .tint(accent)
        // 每次打开都走一次 load:命中缓存是同步读几 KB,没缓存才发请求。
        // **入口不自动取** —— 章表只在用户真的要看列表时才有价值。
        .task(id: ep.id) { await env.chapters.load(episode: ep) }
    }

    @ViewBuilder
    private func chapterBody(_ ep: Episode) -> some View {
        let store = env.chapters
        switch store.state {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .empty:
            Text("这一集没有章节")
                .font(.callout).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            // 只有"取不到"才给重试;空表不给按钮,否则用户会一直点一个永远好不了的按钮
            Button {
                Task { await env.chapters.load(episode: ep) }
            } label: {
                Text("章节加载失败，点按重试")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chapters.retry")
        case .done:
            let idx = store.index(atMs: player.positionMs)
            List {
                ForEach(store.chapters.indices, id: \.self) { i in
                    chapterRow(i, active: i == idx)
                }
            }
            .listStyle(.plain)
        }
    }

    private func chapterRow(_ i: Int, active: Bool) -> some View {
        let c = env.chapters.chapters[i]
        return Button {
            player.seek(toMs: c.startMs)
            showChapters = false
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Fmt.clock(c.startMs))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(active ? accent : .secondary)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: 52, alignment: .leading)
                    .accessibilityLabel(Text(verbatim: Fmt.spokenClock(c.startMs)))
                Text(c.title)
                    .font(.callout)
                    .fontWeight(active ? .medium : .regular)
                    .foregroundStyle(active ? accent : .primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(active ? accent.opacity(0.12) : Color.clear)
    }

    // MARK: - 传输控制

    private func controls(_ ep: Episode, viewportHeight: CGFloat) -> some View {
        VStack(spacing: 12) {
            if player.liveReconnecting {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("直播重连中…").font(.callout).foregroundStyle(.secondary)
                }
            }
            if let err = player.playbackError {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(err).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                    Button("重试") { player.retry() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
            transportRow(ep, viewportHeight: viewportHeight)
        }
    }

    private func transportRow(_ ep: Episode, viewportHeight: CGFloat) -> some View {
        HStack(spacing: 0) {
            if !ep.isLive {
                controlButton("backward.fill", size: 18) { ep.isMusic ? player.previous() : player.switchEpisode(forward: false) }
                    .accessibilityLabel(ep.isMusic ? Text("上一首") : Text("上一集"))
                    .disabled(!player.hasPrev)
                Spacer(minLength: 0)
                if !ep.isMusic {
                    skipButton(seconds: settings.skipBackSec, forward: false)
                    Spacer(minLength: 0)
                }
            }
            playButton(size: 66)
                .accessibilityIdentifier("player.transport")
                .opacity(compactPlayback ? 0 : 1)
                .allowsHitTesting(!compactPlayback)
                .accessibilityHidden(compactPlayback)
                .onGeometryChange(for: Bool.self) { proxy in
                    let frame = proxy.frame(in: .named("episodeViewport"))
                    return frame.minY < 0 || frame.maxY > viewportHeight
                } action: { outside in
                    compactPlayback = outside
                }
            if !ep.isLive {
                Spacer(minLength: 0)
                if !ep.isMusic {
                    skipButton(seconds: settings.skipForwardSec, forward: true)
                    Spacer(minLength: 0)
                }
                controlButton("forward.fill", size: 18) { ep.isMusic ? player.next() : player.switchEpisode(forward: true) }
                    .accessibilityLabel(ep.isMusic ? Text("下一首") : player.nextControlLabel)
                    .accessibilityIdentifier("player.next")
                    .disabled(!player.hasNext)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func playButton(size: CGFloat) -> some View {
        Button { player.togglePlayPause() } label: {
            Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: size))
                .foregroundStyle(player.buffering && !player.isPlaying ? Color.secondary : accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(player.isPlaying ? Text("暂停") : Text("播放"))
    }

    private func skipButton(seconds: Int, forward: Bool) -> some View {
        Button {
            if forward { player.skipForward() } else { player.skipBackward() }
        } label: {
            ZStack {
                Image(systemName: forward ? "goforward" : "gobackward").font(.system(size: 29))
                Text(verbatim: String(seconds))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .offset(y: 2)
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(forward ? Text("快进 \(seconds) 秒") : Text("快退 \(seconds) 秒"))
    }

    private func controlButton(_ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 动作行

    private func actionRow(_ ep: Episode) -> some View {
        VStack(spacing: 18) {
            HStack(spacing: 0) {
                // 倍速:直播不给(线性源没有"快进"这回事)。
                if !ep.isLive {
                    Menu {
                        ForEach(player.speedSteps, id: \.self) { s in
                            Button {
                                player.setSpeed(s)
                            } label: {
                                if abs(player.speed - s) < 0.001 { Label(speedText(s), systemImage: "checkmark") }
                                else { Text(speedText(s)) }
                            }
                        }
                    } label: {
                        actionLabel(Text(speedText(player.speed)), symbol: "speedometer",
                                    active: player.speed != 1.0, iconFirst: false)
                    }
                }

                let favorite = env.favorites.isFavorite(ep.id)
                Button { env.favorites.toggle(ep) } label: {
                    actionLabel(Text("收藏"), symbol: favorite ? "heart.fill" : "heart",
                                active: favorite, iconFirst: true)
                }
                .accessibilityLabel(favorite ? Text("取消收藏") : Text("收藏"))
                .accessibilityValue(favorite ? Text("已收藏") : Text(""))
                .accessibilityIdentifier("player.favorite")

                Button {
                    noteTarget = NoteTarget(episode: ep, positionMs: player.positionMs)
                } label: {
                    actionLabel(Text("写批注"), symbol: "square.and.pencil", active: false, iconFirst: true)
                }
                .accessibilityLabel(Text("写批注"))

                Menu {
                    if sleepActive {
                        Button("夜间播放") { night = true }.accessibilityIdentifier("night.open")
                        Divider()
                    }
                    ForEach(sleepMinutes, id: \.self) { m in
                        Button("\(m) 分钟") { player.setSleepTimer(minutes: m) }
                    }
                    if !ep.isLive { Button("本集结束") { player.setSleepEndOfEpisode() } }
                    PageDivider()
                    Button("关闭") { player.cancelSleep() }
                } label: {
                    // 倒计时就显示在本颗的字上(与 Android `SleepChip` / 鸿蒙 `SleepCountdownText`
                    // 同一口径):开着定时却只换图标的话,用户看不出还剩多久。
                    actionLabel(sleepTitle, symbol: sleepActive ? "moon.zzz.fill" : "moon.zzz",
                                active: sleepActive, iconFirst: true)
                }
                .accessibilityLabel(Text("睡眠定时"))

                Button { stampTarget = ep } label: {
                    actionLabel(Text("听觉印记"), symbol: "seal", active: currentSeal != nil, iconFirst: true)
                }
                .accessibilityLabel(currentSeal == nil ? Text("添加听觉印记") : Text("更改听觉印记"))
                .accessibilityValue(sealValue)
                .accessibilityIdentifier("player.stamp")
            }
            .frame(maxWidth: .infinity)

            // 自适应换行而不是一行 HStack:窄屏(SE 320pt 去掉左右 24)那一行放不下
            // 四颗胶囊,末尾的下载按钮会被挤出屏幕 —— 这是排版问题,不该靠截断解决。
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                secondaryButton("简介", symbol: "text.alignleft") { showNotes = true }
                    .accessibilityIdentifier("player.notes.grid")
                if canReadTranscript(ep) {
                    secondaryButton("逐字稿", symbol: "text.viewfinder") { showTranscript = true }
                        .accessibilityIdentifier("player.transcript.grid")
                }
                secondaryButton("待播", symbol: "text.line.first.and.arrowtriangle.forward") { showQueue = true }
                secondaryButton("分享此刻", symbol: "square.and.arrow.up") {
                    postcard = SoundMoment(ep: ep, ms: player.positionMs)
                }.accessibilityIdentifier("player.postcard")
                if !ep.isLive && !BilibiliSource.isPseudo(ep.audioUrl) {
                    // 与其余四颗同为带字胶囊:早先这里是个 36pt 圆钮,夹在胶囊里像个漏排版的小件。
                    downloadPill(ep)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 4)
        .task(id: ep.id) {
            noteParagraphs = Fmt.plainText(ep.description)
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            noteForEpisode = ep.id
        }
    }

    private func actionLabel(_ title: Text, symbol: String, active: Bool, iconFirst: Bool) -> some View {
        VStack(spacing: 5) {
            if iconFirst {
                ZStack {
                    Image(systemName: symbol)
                        .font(.system(size: 20))
                        .foregroundStyle(active ? accent : .primary)
                    if symbol == "seal", let s = currentSeal {
                        Text(s).font(.system(size: 8, weight: .bold)).foregroundStyle(accent)
                    }
                }
                .frame(height: 24)
                // 用 `Color.secondary` 而不是 `.secondary`:按钮标签里的层级样式会按 tint
                // 解析,青瓷这类低饱和配色下小字会读成"禁用"(和下载钮同一类视觉问题)。
                title.font(.caption2).foregroundStyle(Color.secondary)
            } else {
                title
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(active ? accent : .primary)
                    .frame(height: 24)
                Text(" ").font(.caption2)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func secondaryButton(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            pill { Label(title, systemImage: symbol) }
        }
        .buttonStyle(.plain)
    }

    /// 下载的四种状态收进同一颗胶囊。删掉离线文件仍要确认一次(与列表里的下载钮同一口径)。
    @ViewBuilder
    private func downloadPill(_ ep: Episode) -> some View {
        if let file = downloads.downloads.first(where: { $0.id == ep.id }) {
            OfflineFileMenu(file: file, requestRemoval: {
                pendingDeleteDownload = file.id
                confirmDeleteDownload = true
            }) {
                pill {
                    Text("已下载").lineLimit(1).minimumScaleFactor(0.85)
                    Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                }
                .foregroundStyle(accent)
            }
        } else if let transfer = downloadManager.transfers[ep.id] {
            DownloadTaskButton(transfer: transfer)
        } else {
            Button { env.downloadManager.download(ep) } label: {
                pill { Label("下载", systemImage: "arrow.down.circle") }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("download.start")
            .disabled(ep.audioUrl.isEmpty)
        }
    }

    private func pill<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 6) { content() }
            .font(.footnote)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.secondary.opacity(0.10), in: Capsule())
    }

    private var sleepActive: Bool { player.sleepRemainingMs > 0 || player.sleepEndOfEpisode }

    /// 与 Android `SleepChip` 同文案:倒计时优先,「本集结束」其次,否则就是未开。
    private var sleepTitle: Text {
        if player.sleepRemainingMs > 0 {
            return Text(Fmt.clock(player.sleepRemainingMs)).monospacedDigit()
        }
        if player.sleepEndOfEpisode { return Text("本集结束") }
        return Text("睡眠定时")
    }

    private var sealValue: Text {
        guard let seal = currentSeal else { return Text("") }
        guard let item = seals.first(where: { $0.seal == seal }) else { return Text(verbatim: seal) }
        let name = NSLocalizedString(item.label, comment: "听觉印记名称")
        return Text("当前印记，\(seal)，\(name)")
    }

    private var currentSeal: String? {
        guard let ep = player.current else { return nil }
        return env.stamps.sealFor(ep.id)
    }

    // MARK: - 弹层

    private func stampNotice(_ change: StampStore.Change) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("已盖章「\(change.saved.seal)」")
                .font(.subheadline.weight(.semibold))
            Text(change.saved.title)
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            HStack(spacing: 18) {
                Button { showFootprint = true } label: {
                    Text("查看足迹").frame(minHeight: 44)
                }
                .accessibilityIdentifier("stamp.footprint")
                Button {
                    env.stamps.undo(change)
                    stampChange = nil
                } label: {
                    Text("撤销").frame(minHeight: 44)
                }
                .accessibilityIdentifier("stamp.undo")
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(accent)
        }
        .padding(.horizontal, 16).padding(.top, 12)
        .frame(maxWidth: 290, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 16)
        .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
        .task(id: change.saved) {
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled, stampChange == change { stampChange = nil }
        }
    }

    private func stampSheet(_ ep: Episode) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
        return NavigationStack {
            ScrollView {
                Text("整集只留一枚印记").font(.subheadline).foregroundStyle(.secondary)
                if let currentSeal {
                    Text("当前「\(currentSeal)」· 再点一次移除").font(.subheadline).foregroundStyle(accent)
                }
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(seals, id: \.seal) { item in
                        let active = currentSeal == item.seal
                        Button {
                            if active {
                                stampChange = nil
                                env.stamps.remove(ep.id)
                            } else {
                                stampChange = env.stamps.set(episodeId: ep.id, seal: item.seal, title: ep.title,
                                               podcastTitle: ep.podcastTitle, at: Date().timeIntervalSince1970)
                            }
                            stampTarget = nil
                        } label: {
                            VStack(spacing: 6) {
                                Text(item.seal).font(.system(size: 26, weight: .bold))
                                Text(LocalizedStringKey(item.label)).font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 74)
                            .background(active ? accent.opacity(0.2) : Color.secondary.opacity(0.10),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(active ? accent : .primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(active ? .isSelected : [])
                        .accessibilityHint(active ? Text("再次点按移除印记") : Text(""))
                        .accessibilityIdentifier("stamp.\(item.seal)")
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
                .padding(20)
            }
            .pageSurface()
            .navigationTitle("给这一集盖章")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { stampTarget = nil }
                }
            }
        }
        .presentationDetents([.height(405), .large])
        .tint(accent)
    }

    private func noteComposer(_ ep: Episode, positionMs: Int) -> some View {
        NoteEditor(episode: ep, positionMs: positionMs, accent: accent) { text in
            env.notes.add(ep, positionMs: positionMs, text: text,
                          at: Int(Date().timeIntervalSince1970 * 1000)) != nil
        }
        .presentationDetents([.medium, .large])
    }

    private func transcriptSheet(_ ep: Episode) -> some View {
        NavigationStack {
            TranscriptPage(episode: ep, accent: accent, readingLine: $transcriptLine)
                .id(ep.id)
                .pageSurface()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") { showTranscript = false }
                    }
                }
        }
        .tint(accent)
    }

    private func descriptionSheet(_ ep: Episode) -> some View {
        NavigationStack {
            EpisodeNotes(paragraphs: noteForEpisode == ep.id ? noteParagraphs : [], saved: $notesParagraph)
                .id(ep.id)
                .pageSurface()
                .navigationTitle("简介")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") { showNotes = false }
                    }
                }
        }
        .tint(accent)
    }

    /// `%.2g` 会把 1.25 印成 `1.2×`、1.75 印成 `1.8×`(两位有效数字),菜单里选的那档
    /// 与显示的不是同一个数。这端用 `%g` 与设置页同一口径:1 → `1×`、1.25 → `1.25×`。
    private func speedText(_ s: Double) -> String {
        String(format: "%g×", s)
    }
}

/// 水墨波纹:三条正弦色带,仅在播放时流动。与 macOS 版同一算法。
private struct InkWave: View {
    let color: Color
    let animating: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animating)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for r in 0..<3 {
                    var path = Path()
                    let amp = size.height * 0.06 * Double(r + 1)
                    let yBase = size.height * (0.4 + 0.12 * Double(r))
                    let phase = t * (0.6 + 0.25 * Double(r)) + Double(r)
                    let wavelength = size.width / (1.2 + 0.4 * Double(r))
                    path.move(to: CGPoint(x: 0, y: yBase))
                    var x: CGFloat = 0
                    while x <= size.width {
                        let y = yBase + amp * sin(Double(x) / wavelength * 2 * .pi + phase)
                        path.addLine(to: CGPoint(x: x, y: y))
                        x += 6
                    }
                    ctx.stroke(path, with: .color(color.opacity(0.18 - 0.04 * Double(r))),
                               lineWidth: 2.0 + Double(r))
                }
            }
        }
        .allowsHitTesting(false)
        .blur(radius: 6)
    }
}

/// 弹层关闭时只保存段落编号，避免导航栏和弹层退出动画重写阅读位置。
private struct EpisodeNotes: View {
    let paragraphs: [String]
    @Binding var saved: Int?
    @State private var top: Int?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(paragraphs.indices, id: \.self) { i in
                    Text(paragraphs[i])
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .id(i)
                }
                if paragraphs.isEmpty {
                    Text("暂无简介").font(.callout).foregroundStyle(.secondary)
                }
            }
            .scrollTargetLayout()
            .padding(20)
        }
        .scrollPosition(id: $top, anchor: .top)
        .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { ready in
            if ready, top == nil, let saved, paragraphs.indices.contains(saved) { top = saved }
        }
        .onDisappear { if let top { saved = top } }
    }
}
