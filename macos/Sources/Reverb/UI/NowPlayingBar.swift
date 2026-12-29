import SwiftUI

/// 快捷键只在应用实际绑定后再标注。随机播放和随心听都不预告未确定的标题。
struct PlaybackBarHints {
    let music: Bool
    let playing: Bool
    let failed: Bool
    let count: Int

    init(music: Bool, playing: Bool, failed: Bool, manualCount: Int, musicCount: Int) {
        self.music = music
        self.playing = playing
        self.failed = failed
        count = music ? musicCount : manualCount
    }

    var action: String {
        if failed { return NSLocalizedString("重试播放", comment: "") }
        return playing ? NSLocalizedString("暂停", comment: "") : NSLocalizedString("播放", comment: "")
    }

    var previous: String {
        music ? NSLocalizedString("上一首", comment: "") : NSLocalizedString("上一集", comment: "")
    }

    var next: String {
        music ? NSLocalizedString("下一首", comment: "") : NSLocalizedString("下一集", comment: "")
    }

    var queue: String {
        let format = music ? NSLocalizedString("播放列表 · %lld 首", comment: "")
                           : NSLocalizedString("手动待播 · %lld 集", comment: "")
        return String(format: format, Int64(count))
    }
}

private extension View {
    func playbackHint(_ label: String) -> some View {
        help(Text(verbatim: label)).accessibilityLabel(Text(verbatim: label))
    }
}

/// 底部常驻播放条:细进度线 + 封面 + 标题/节目 + 上一集/播放暂停/下一集;
/// 点击信息区打开全屏播放页。纤细、优雅。
struct NowPlayingBar: View {
    @Environment(\.desktopLayout) private var layout
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    var onOpenChannel: (Podcast) -> Void = { _ in }
    /// 粒子消散期间条子隐身(占位保留),由根视图在散尽后 close()。
    var ghost: Bool = false
    /// 点 X:把条子的窗口矩形交回根视图去放粒子。真正 close 延迟 430ms,不在本组件做。
    var onDissolve: (CGRect) -> Void = { _ in }
    @State private var showPlayer = false
    @State private var showQueue = false
    /// 本条在窗口坐标系(.global)里的矩形,布局变化即上报 —— 放粒子要用最后已知位置。
    @State private var frameInWindow = CGRect.zero

    private var accent: Color { Theme.accent(settings.accentIndex) }

    var body: some View {
        VStack(spacing: 0) {
            if let episode = player.current, !episode.isLive, player.durationMs > 0 {
                let sections = env.chapters.episodeId == episode.id ? env.chapters.chapters : []
                let marks = AudioMark.sorted(episode: episode, duration: player.durationMs, notes: env.notes.notes, chapters: sections)
                if !marks.isEmpty {
                    MarkedTrack(marks: marks, duration: player.durationMs, position: player.positionMs, accent: accent, compact: true) { ms in
                        if player.current?.id == episode.id { player.seek(toMs: ms) }
                    }
                    .id(episode.id)
                    .zIndex(1)
                } else {
                    DesktopTimeline(episode: episode, duration: player.durationMs, position: player.positionMs,
                                    accent: accent, chapters: env.chapters) { ms in
                        if player.current?.id == episode.id { player.seek(toMs: ms) }
                    }
                    .id(episode.id)
                    .zIndex(1)
                }
            } else {
                Color.clear.frame(height: 14).allowsHitTesting(false)
            }

            HStack(spacing: 12) {
                if let ep = player.current {
                    // 封面独立成一颗按钮:直达这一集所属的频道页(与 Android 迷你条同一条门,
                    // 见 M4)。播放条在 `NavigationStack` 之外,所以走 `onOpenChannel` 回调,
                    // 由根视图把频道压进导航栈 —— 这里不能用 `NavigationLink(value:)`。
                    if let channel = ep.channelRef {
                        Button { onOpenChannel(channel) } label: {
                            Artwork(url: ep.artworkUrl, size: layout.artSize, corner: 8)
                        }
                        .buttonStyle(.plain)
                        .help("进入频道页")
                        .accessibilityLabel(Text("进入频道页"))
                        .pointingHandCursor()
                    } else {
                        Artwork(url: ep.artworkUrl, size: layout.artSize, corner: 8)
                    }
                    Button { showPlayer = true } label: {
                        HStack(spacing: 0) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ep.title).font(.callout).fontWeight(.medium).lineLimit(1)
                                Text(ep.podcastTitle).font(.caption)
                                    .foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("打开播放页")

                    let hints = PlaybackBarHints(music: ep.isMusic, playing: player.isPlaying,
                                                 failed: player.playbackError != nil,
                                                 manualCount: player.userQueue.count, musicCount: player.musicQueue.count)
                    HStack(spacing: 18) {
                        Button { player.previous() } label: {
                            Image(systemName: "backward.fill").font(.system(size: 15))
                        }
                        .buttonStyle(.plain)
                        .playbackHint(hints.previous)
                        .disabled(!player.hasPrev)

                        Button { if player.playbackError != nil { player.retry() } else { player.togglePlayPause() } } label: {
                            Image(systemName: player.playbackError != nil ? "arrow.clockwise" : (player.isPlaying ? "pause.fill" : "play.fill"))
                                .font(.system(size: 20))
                                .frame(width: 30, height: 30)
                                .foregroundStyle(player.playbackError != nil ? .orange : .primary)
                        }
                        .buttonStyle(.plain)
                        .playbackHint(hints.action)

                        Button { player.next() } label: {
                            Image(systemName: "forward.fill").font(.system(size: 15))
                        }
                        .buttonStyle(.plain)
                        .playbackHint(hints.next)
                        .disabled(!player.hasNext)

                        Button { showQueue = true } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "list.bullet").font(.system(size: 15))
                                Text(verbatim: String(hints.count))
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    .foregroundStyle(hints.count == 0 ? Color.secondary : accent)
                            }
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                        .playbackHint(hints.queue)

                        // 关闭(参考视频的位次:X 在播放条最右端,待播入口之外再一枚)。
                        // 色阶 secondary:次要动作,不与播放键争权重(与另两端同判)。
                        // 动作交给根视图(粒子 + 延迟 close),本组件不再直接 close ——
                        // 直接关会让布局收拢与粒子飞散同时发生,读起来是"边散边塌"。
                        Button { onDissolve(frameInWindow) } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("关闭播放条")
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, layout.barPadding)
        }
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
        .background(
            GeometryReader { g in
                Color.clear
                    .onAppear { frameInWindow = g.frame(in: .global) }
                    .onChange(of: g.frame(in: .global)) { frameInWindow = $0 }
            }
        )
        .sheet(isPresented: $showPlayer) {
            PlayerView(onOpenChannel: { pod in showPlayer = false; onOpenChannel(pod) })
                .environmentObject(env)
                .environmentObject(player)
                .environmentObject(settings)
                .environmentObject(env.transcripts)
                .environmentObject(env.translator)
                .themedSheet(settings)
                .neutralInitialFocus()
        }
        .sheet(isPresented: $showQueue) {
            if player.current?.isMusic == true {
                MusicQueueSheet().environmentObject(player)
            } else {
                QueueView(onOpenChannel: { pod in
                    // 先收 sheet 再压栈:根视图的 path 在 sheet 后面改了,用户会「关掉之后
                    // 才看见目的地」—— 中间那一帧看起来像点空了。
                    showQueue = false
                    onOpenChannel(pod)
                })
                    .environmentObject(env)
                    .environmentObject(player)
                    .environmentObject(settings)
                    .themedSheet(settings)
                    .neutralInitialFocus()
            }
        }
    }
}
