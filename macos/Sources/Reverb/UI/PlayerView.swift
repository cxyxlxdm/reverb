import SwiftUI

/// 全屏播放页:水墨波纹背景 + 封面 + 进度 + 控制 + 倍速/收藏/睡眠/印记/批注。
struct PlayerView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    let onClose: () -> Void
    var onOpenChannel: (Podcast) -> Void = { _ in }

    @State private var dragging = false
    @State private var dragValue: Double = 0
    @State private var showStamps = false
    @State private var showNote = false
    @FocusState private var writingNote: Bool
    /// 章表弹层。与「印记」「批注」同一种容器(popover),点空白处关闭。
    @AppStorage("chapterArc") private var chapterArc = true
    @State private var showChapters = false
    /// 按下「写批注」那一下冻结的时间。不能直接显示 `player.positionMs`:它每 0.5s 跟着播放器刷新,
    /// 弹窗挂着不动就会看到时间一路往上涨,而用户要的是"我按下的那一秒"。
    @State private var notePosMs = 0
    /// 按下那一下冻结的**那一集**。`actionRow(_ ep:)` 的参数在弹层开着时会跟着换集重新算进来
    /// (自动续播、手点下一集),保存若用它,批注就挂到了下一集上 —— 而弹层里显示的时间戳
    /// 还是上一集的,这种"时间对、集错"比两处都错更难被发现(见 A2-3#11)。
    @State private var noteEpisode: Episode?
    @State private var noteDraft = ""
    @State private var notebookEpisode: Episode?
    @State private var postcard: SoundMoment?
    @State private var page: Int? = 0   // 轮播当前页(macOS 14+)
    @State private var noteParagraphs: [String] = []   // 简介按段拆分(解析在渲染路径外,懒排版)
    @State private var noteForEpisode: String = ""      // 上述缓存对应的单集 id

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
                if ep.isMusic { playerPage(ep) }
                else if #available(macOS 14, *) {
                    carousel(ep)
                } else {
                    playerPage(ep)   // 老系统:仅播放页,无轮播
                }
            } else {
                Spacer()
                Text("没有正在播放的内容").foregroundStyle(.secondary)
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // 切集时把章表状态机复位(**不发请求**,见 `ChapterStore.prepare`)。挂在根上而不是
        // 播放页里:轮播的另外两页也在同一棵树上,换集时都会重建,不该各挂一份。
        .task(id: player.current?.id) {
            if let id = player.current?.id { env.chapters.prepare(episodeId: id) }
        }
        // 只给标题、不给正文:与设置页那三条失败提示同形,文案对齐 Android / 鸿蒙的 `share_failed`。
        .sheet(item: $notebookEpisode) { ep in
            EpisodeNotebook(episode: ep, store: env.notes) { notebookEpisode = nil }
                .frame(width: 360, height: 510)
        }
        .sheet(isPresented: $night) { NightPlayer() }
        .sheet(item: $postcard) { SoundPostcard(moment: $0) }
    }

    // MARK: - 轮播:播放 / 简介 / 转录

    /// 横滑分页(macOS 14+)。转录页在设置开启时出现;
    /// 但发布方给了逐字稿时即使本机识别关着也要露出 —— 那只是下载一个文件,
    /// 与「要不要在这台机器上跑几分钟的识别」是两件事(对齐 Android `(AsrEngine && enabled) || transcriptUrl`)
    @available(macOS 14, *)
    private func carousel(_ ep: Episode) -> some View {
        // 直播流不给第三页:逐字稿要么下载整段、要么转写整段,而直播没有"整段"这个边界 ——
        // 挂上去就是一个永远转不完、也永远不落盘的任务。
        // B 站视频没有可转写的音轨(播放靠解析出来的视频流),不给第三页:
        // 摆一个永远转不出东西的空页只会让人以为卡住了(与 Android / 鸿蒙同一条)。
        let isBilibili = BilibiliSource.isPseudo(ep.feedUrl) || BilibiliSource.isPseudo(ep.audioUrl)
        let showTranscript = !ep.isLive && !isBilibili
            && (env.settings.transcriptionEnabled || !ep.transcriptUrl.isEmpty)
        let count = showTranscript ? 3 : 2
        return VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    playerPage(ep).pagerFocus(active: (page ?? 0) == 0).containerRelativeFrame(.horizontal).id(0)
                    showNotePage(ep).pagerFocus(active: (page ?? 0) == 1).containerRelativeFrame(.horizontal).id(1)
                    if showTranscript {
                        TranscriptPage(episode: ep, accent: accent, active: (page ?? 0) == 2)
                            .pagerFocus(active: (page ?? 0) == 2).containerRelativeFrame(.horizontal).id(2)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            dots(count: count).padding(.bottom, 10)
        }
    }

    private func playerPage(_ ep: Episode) -> some View {
        GeometryReader { space in
            let compact = space.size.height < 610
            let side: CGFloat = compact ? 208 : 300
            ScrollView {
                VStack(spacing: compact ? 12 : (ep.isMusic ? 16 : 28)) {
                    if ep.isMusic {
                        MusicPlaybackPages(ep: ep, side: side) { artwork(ep, side: side) }
                    } else {
                        artwork(ep, side: side)
                    }
                    titleBlock(ep)
                    VStack(spacing: 8) {
                        if !ep.isMusic && hasChapters(ep) { chapterEntry(ep) }
                        seekBar(ep)
                    }
                    controls(ep)
                    if ep.isMusic { MusicActions(ep: ep) } else { actionRow(ep) }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, compact ? 12 : 32)
            }
        }
    }

    private func showNotePage(_ ep: Episode) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("简介").font(.headline)
                if noteForEpisode == ep.id {
                    if noteParagraphs.isEmpty {
                        Text("暂无简介").font(.callout).foregroundStyle(.secondary)
                    } else {
                        // 按段落进 LazyVStack:只对可见段落做文本布局,长简介也不再一次性排完
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(noteParagraphs.indices, id: \.self) { i in
                                Text(noteParagraphs[i])
                                    .font(.body).foregroundStyle(.secondary).lineSpacing(3)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 24)
        }
        // 解析(正则较重)放到渲染路径外,按集缓存,避免每次横滑重跑
        .task(id: ep.id) {
            noteParagraphs = Fmt.plainText(ep.description)
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            noteForEpisode = ep.id
        }
    }

    private func dots(count: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(i == (page ?? 0) ? accent : Color.secondary.opacity(0.35))
                    .frame(width: 7, height: 7)
                    // 圆点此前是纯装饰:7pt 且没有点击手势,触摸板能滑、鼠标没有任何
                    // 切换入口。包一层命中区并响应点击,点击即翻页(scrollPosition 驱动)。
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard (page ?? 0) != i else { return }
                        withAnimation { page = i }
                    }
            }
        }
    }

    private var header: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "chevron.down").font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(.plain)
            Spacer()
            Text("正在播放").font(.headline)
            Spacer()
            // 设置里关掉投播后入口整条不出现(系统接收端面板本身仍在系统层,这里只管入口)。
            if settings.castEnabled {
                AirPlayRouteButton(player: player.avPlayer)
                    .frame(width: 22, height: 22)
                    .help("投放")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
    }

    // MARK: - 封面 + 水墨波纹

    private func artwork(_ ep: Episode, side: CGFloat) -> some View {
        ZStack {
            // 仅在播放页(第 0 页)可见且播放时才让波纹流动,避免后台/横滑时空跑
            InkWave(color: accent, animating: player.isPlaying && (ep.isMusic || (page ?? 0) == 0))
                .frame(height: side)
            if ep.isMusic && ep.artworkUrl.isEmpty {
                MusicRecord(size: side * 0.8, label: accent.opacity(0.86))
            } else {
                Artwork(url: ep.artworkUrl, size: side * 0.8, corner: 18,
                    channel: CoverArt.channel(for: ep, in: env.subscriptions.subscriptions))
                    .overlay {
                        ChapterArc(ep: ep, store: env.chapters, position: player.positionMs,
                                   duration: player.durationMs, tint: accent)
                    }
                    .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            }
        }
    }

    private func titleBlock(_ ep: Episode) -> some View {
        VStack(spacing: 6) {
            Text(ep.title).font(.title3.bold()).multilineTextAlignment(.center).lineLimit(3)
            // 频道名:有 feedUrl 时可点,跳转频道主页(随机电台尤其有用)
            if ep.isOnlineMusic {
                let source = ep.isNeteaseMusic ? NSLocalizedString("网易云", comment: "") : "Audius"
                Text(verbatim: [ep.podcastTitle, source].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.callout).foregroundStyle(.secondary).lineLimit(1)
            } else if ep.isMusic || ep.feedUrl.isEmpty {
                Text(ep.podcastTitle).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            } else {
                Button {
                    onOpenChannel(Podcast(id: ep.feedUrl, title: ep.podcastTitle, author: "",
                                          artworkUrl: ep.artworkUrl, feedUrl: ep.feedUrl))
                } label: {
                    Text(ep.podcastTitle)
                        .font(.callout)
                        .foregroundStyle(accent)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .help("查看频道")
            }
        }
    }

    // MARK: - 进度

    /// 直播流没有时间轴:进度条与两端时间换成一行 LIVE。
    ///
    /// 判据是 `isLive && durationMs <= 0` 而不是只看 isLive —— 用户粘进来的也可能是一个**有限**的
    /// 音频文件,播放器一旦报出时长,进度条与快进快退就重新有意义,那时不该再装作是直播。
    private func seekBar(_ ep: Episode) -> some View {
        Group {
            if ep.isLive && player.durationMs <= 0 {
                HStack(spacing: 8) {
                    Circle().fill(.red).frame(width: 8, height: 8)
                    Text("直播中").font(.callout).foregroundStyle(.red)
                }
                .frame(height: 40)
            } else {
                VStack(spacing: 4) {
                    let totalMs = player.durationMs > 0 ? player.durationMs : max(0, ep.durationSec * 1000)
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
                            in: 0...Double(max(1, player.durationMs)),
                            onEditingChanged: { editing in
                                if editing { dragging = true }
                                else { player.seek(toMs: Int(dragValue)); dragging = false }
                            }
                        )
                        .pointingHandCursor()
                    }
                    HStack {
                        Text(timeText(dragging ? Int(dragValue) : player.positionMs))
                        Spacer()
                        Text(timeText(player.durationMs))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 章节

    /// 只认有章表、且不是"没有时间轴的直播"的集 —— 直播没有整段边界,章表对它没有意义
    /// (`liveNoTimeline` 的判据与 `seekBar` 同一把尺:有限时长的流报出时长后,
    /// 章表与进度条一样重新有意义)。
    private func hasChapters(_ ep: Episode) -> Bool {
        !(ep.isLive && player.durationMs <= 0) && !ep.chaptersUrl.isEmpty
    }

    /// 章表入口:一行文字(当前章标题,没有时写「章节」)+ 下拉小三角。
    ///
    /// 显示**当前章标题**而不是"章节"两个字:它在播放时本身就是有用的信息,
    /// 也让"点这里能跳章"这件事看得出来(与 Android / 鸿蒙同一条)。
    /// 读 `player.positionMs` 不额外开时钟 —— 本页本来就按 0.5s 跟着进度重渲,
    /// 章表只有几十条,找当前章的 O(n) 扫描比另起一个组件更省。
    private func chapterEntry(_ ep: Episode) -> some View {
        Button { showChapters = true } label: {
            HStack(spacing: 5) {
                Text(currentChapterTitle(ep)).font(.callout).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }
            .foregroundStyle(accent)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("章节")
        .popover(isPresented: $showChapters, arrowEdge: .bottom) {
            chapterPopover(ep).neutralInitialFocus()
        }
    }

    /// 入口那一行显示什么:章表属于当前集且已就绪时给当前章标题,否则退回「章节」。
    /// **列表没加载之前不显示"第 N 章"之类的猜测** —— 冷启动时章表还没取过,
    /// 显示「章节」是诚实的(Android / 鸿蒙同一口径)。
    private func currentChapterTitle(_ ep: Episode) -> String {
        let store = env.chapters
        guard store.episodeId == ep.id, store.state == .done else {
            return String(localized: "章节")
        }
        let idx = store.index(atMs: player.positionMs)
        guard idx >= 0, idx < store.chapters.count else { return String(localized: "章节") }
        let title = store.chapters[idx].title
        return title.isEmpty ? String(localized: "章节") : title
    }

    private func chapterPopover(_ ep: Episode) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("章节").font(.headline)
            Toggle("封面章节进度", isOn: $chapterArc)
            chapterBody(ep)
        }
        .padding(16)
        .frame(width: 320)
        // 每次打开都走一次 load:命中缓存是同步读几 KB,没缓存才发请求。
        // **入口不自动取** —— 章表只在用户真的要看列表时才有价值(与另两端同一条)。
        .task(id: ep.id) { await env.chapters.load(episode: ep) }
    }

    @ViewBuilder
    private func chapterBody(_ ep: Episode) -> some View {
        let store = env.chapters
        switch store.state {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 120)
        case .empty:
            Text("这一集没有章节")
                .font(.callout).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        case .failed:
            // 只有"取不到"才给重试;空表不给按钮,否则用户会一直点一个永远好不了的按钮
            Button {
                Task { await env.chapters.load(episode: ep) }
            } label: {
                Text("章节加载失败，点按重试")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        case .done:
            let idx = store.index(atMs: player.positionMs)
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(store.chapters.indices, id: \.self) { i in
                        chapterRow(i, active: i == idx)
                    }
                }
            }
            .frame(maxHeight: 340)
        }
    }

    private func chapterRow(_ i: Int, active: Bool) -> some View {
        let c = env.chapters.chapters[i]
        return Button {
            player.seek(toMs: c.startMs)
            showChapters = false
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(timeText(c.startMs))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(active ? accent : .secondary)
                    .frame(width: 52, alignment: .leading)
                Text(c.title)
                    .font(.callout)
                    .fontWeight(active ? .medium : .regular)
                    .foregroundStyle(active ? accent : .primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(active ? accent.opacity(0.12) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 传输控制

    private func controls(_ ep: Episode) -> some View {
        VStack(spacing: 14) {
            if player.liveReconnecting {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("直播重连中…").font(.callout).foregroundStyle(.secondary)
                }
            }
            if let err = player.playbackError {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(err).font(.callout).foregroundStyle(.secondary)
                    Button("重试") { player.retry() }.buttonStyle(.bordered).controlSize(.small)
                }
            }
            transportRow(ep)
        }
    }

    /// 直播流只留中间那颗播放键:它没有可跳的时间轴,也没有"下一集"可去
    /// (播完不续播,见 `PlayerController.observeEnd` 的直播分支)。
    private func transportRow(_ ep: Episode) -> some View {
        HStack(spacing: 26) {
            if !ep.isLive && !ep.isMusic {
                controlButton("gobackward.\(min(env.settings.skipBackSec, 30))", size: 22) { player.skipBackward() }
                    .help("快退")
            }
            controlButton("backward.fill", size: 20) { player.previous() }
                .disabled(!player.hasPrev || ep.isLive)
            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 58))
                    .foregroundStyle(accent)
            }
            .buttonStyle(.plain)
            controlButton("forward.fill", size: 20) { player.next() }
                .disabled(!player.hasNext || ep.isLive)
            if !ep.isLive && !ep.isMusic {
                controlButton("goforward.\(min(env.settings.skipForwardSec, 60))", size: 22) { player.skipForward() }
                    .help("快进")
            }
        }
    }

    private func controlButton(_ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 动作行

    private func actionRow(_ ep: Episode) -> some View {
        HStack(spacing: 22) {
            // 倍速。直播不给:线性源没有"快进"这回事,鸿蒙的 AVPlayer 更是直接拒绝
            // (`not support rate`,见 H239)—— 三端一起藏。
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
                    Text(speedText(player.speed)).font(.callout.monospacedDigit())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // 收藏
            Button {
                env.favorites.toggle(ep)
            } label: {
                Image(systemName: env.favorites.isFavorite(ep.id) ? "heart.fill" : "heart")
                    .foregroundStyle(env.favorites.isFavorite(ep.id) ? accent : .primary)
            }
            .buttonStyle(.plain)
            .help("收藏")

            // 睡眠
            Menu {
                if sleepActive {
                    Button("夜间播放") { night = true }.accessibilityIdentifier("night.open")
                    Divider()
                }
                ForEach(sleepMinutes, id: \.self) { m in
                    Button("\(m) 分钟") { player.setSleepTimer(minutes: m) }
                }
                if !ep.isLive { Button("本集结束") { player.setSleepEndOfEpisode() } }
                Divider()
                Button("关闭") { player.cancelSleep() }
            } label: {
                Image(systemName: sleepActive ? "moon.zzz.fill" : "moon.zzz")
                    .foregroundStyle(sleepActive ? accent : .primary)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("睡眠定时")

            // 印记
            Button {
                showStamps = true
            } label: {
                Image(systemName: "seal")
                    .foregroundStyle(currentSeal != nil ? accent : .primary)
                    .overlay {
                        if let s = currentSeal {
                            Text(s).font(.system(size: 9, weight: .bold)).foregroundStyle(accent)
                        }
                    }
            }
            .buttonStyle(.plain)
            .help("听觉印记")
            .popover(isPresented: $showStamps, arrowEdge: .bottom) {
                stampGrid(ep).neutralInitialFocus()
            }

            // 批注:写下这一秒(与剪藏并列的"记下来"动作,不是分享动作)
            Button {
                // 时间在这里取一次:positionMs 每 0.5s 跟着播放器刷,
                // 弹窗里显示的必须是"按下那一下"的那一秒,否则打字期间它会一路往上涨。
                notePosMs = player.positionMs
                noteEpisode = ep
                noteDraft = ""
                showNote = true
            } label: {
                Image(systemName: "square.and.pencil")
            }
            .buttonStyle(.plain)
            .help("写批注")
            .popover(isPresented: $showNote, arrowEdge: .bottom) {
                // 见 `noteEpisode`:弹层只认按下那一刻的集
                if let frozen = noteEpisode {
                    noteComposer(frozen)
                }
            }

            Button { postcard = SoundMoment(ep: ep, ms: player.positionMs) } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            .help("分享此刻")
        }
        .padding(.top, 4)
    }

    private var sleepActive: Bool { player.sleepRemainingMs > 0 || player.sleepEndOfEpisode }

    private var currentSeal: String? {
        guard let ep = player.current else { return nil }
        return env.stamps.sealFor(ep.id)
    }

    private func stampGrid(_ ep: Episode) -> some View {
        let columns = Array(repeating: GridItem(.fixed(64), spacing: 10), count: 3)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(seals, id: \.seal) { item in
                let active = currentSeal == item.seal
                Button {
                    if active {
                        env.stamps.remove(ep.id)
                    } else {
                        env.stamps.set(episodeId: ep.id, seal: item.seal, title: ep.title,
                                       podcastTitle: ep.podcastTitle, at: Date().timeIntervalSince1970)
                    }
                    showStamps = false
                } label: {
                    VStack(spacing: 4) {
                        Text(item.seal).font(.system(size: 22, weight: .bold))
                        Text(LocalizedStringKey(item.label)).font(.caption2)
                    }
                    .frame(width: 60, height: 60)
                    .background(active ? accent.opacity(0.2) : Color.gray.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .foregroundStyle(active ? accent : .primary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
    }

    // MARK: - 工具

    /// 写批注的弹层:标题是**按下那一刻**冻结的时间,正文一句话。
    ///
    /// 空文字**静默丢弃**,不弹「请输入内容」—— 与 Android / 鸿蒙同一口径:
    /// 保存按钮点了没反应就是这个界面唯一的反馈,多弹一层反而是打断。
    private func noteComposer(_ ep: Episode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("记下这一秒").font(.headline)
                Spacer()
                Button("我的笔记") {
                    showNote = false
                    if env.notebook.draft(for: ep) == nil { env.notebook.anchor(ep, at: notePosMs) }
                    notebookEpisode = ep
                }.disabled(!noteDraft.isEmpty)
            }
            Text(Fmt.clock(notePosMs))
                .font(.title3.monospacedDigit())
                .foregroundStyle(accent)
            Text(ep.title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            // 占位文字自己叠:TextEditor 的 `prompt:` 参数是 macOS 14 才有的,
            // 而本包的 minos 是 13 —— 用了它就等于在 13 上要么编译失败要么运行时缺符号。
            // (本机 SDK 13.1 的 typecheck 直接把这条挡下来了:报 `extra argument 'prompt' in call`。)
            ZStack(alignment: .topLeading) {
                TextEditor(text: $noteDraft)
                    .focused($writingNote)
                    .onAppear { writingNote = true }
                    .font(.body)
                    .frame(width: 300, height: 96)
                if noteDraft.isEmpty {
                    Text("此刻想到什么，写下来")
                        .font(.body)
                        .foregroundStyle(.secondary.opacity(0.7))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.35)))
            HStack {
                Spacer()
                Button("取消") { showNote = false }
                    .keyboardShortcut(.cancelAction)
                Button("保存") { saveNote(ep) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
    }

    private func saveNote(_ ep: Episode) {
        env.notes.add(ep, positionMs: notePosMs,
                      text: noteDraft, at: Int(Date().timeIntervalSince1970 * 1000))
        showNote = false
    }

    private func timeText(_ ms: Int) -> String {
        let total = max(0, ms) / 1000
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }

    private func speedText(_ s: Double) -> String {
        String(format: "%.2g×", s)
    }
}

/// 水墨波纹:多条正弦色带,仅在播放时流动。
private struct InkWave: View {
    let color: Color
    let animating: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animating)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let ribbons = 3
                for r in 0..<ribbons {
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
