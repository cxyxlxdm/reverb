import SwiftUI

/// 底部迷你播放条:细进度线 + 封面 + 标题/节目 + 播放暂停 / 下一集。
/// 点信息区打开全屏播放页;直播流不画进度线(线性源没有"进度"这回事)。
struct MiniPlayer: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    var onOpen: () -> Void
    @State private var showQueue = false
    @State private var selectedChannel: Podcast?
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .callout) private var titleWidth: CGFloat = 112

    private var accent: Color { Theme.accent(settings.accentIndex) }
    private var isLive: Bool { player.current?.isLive == true && player.durationMs <= 0 }

    private var progress: Double {
        guard player.durationMs > 0 else { return 0 }
        return min(1, max(0, Double(player.positionMs) / Double(player.durationMs)))
    }

    private var playbackAction: Text {
        if player.playbackError != nil { return Text("重新加载音频") }
        return player.isPlaying ? Text("暂停") : Text("播放")
    }

    var body: some View {
        VStack(spacing: 0) {
            if isLive && player.playbackError == nil {
                HStack(spacing: 4) {
                    Circle().fill(accent).frame(width: 6, height: 6)
                    Text("直播中").font(.caption2).foregroundStyle(accent)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.top, 7)
            } else if !isLive {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color.primary.opacity(0.08))
                        Rectangle().fill(accent)
                            .frame(width: geo.size.width * progress)
                    }
                }
                .frame(height: 2)
            }

            HStack(spacing: 0) {
                if let ep = player.current {
                    HStack(spacing: 0) {
                        Artwork(url: ep.artworkUrl, size: 42, corner: 8)
                            .frame(width: 44, height: 44)
                            .padding(.trailing, 10)
                            .contentShape(Rectangle())
                            .gesture(
                                LongPressGesture(minimumDuration: 0.5)
                                    .exclusively(before: TapGesture())
                                    .onEnded { result in
                                        switch result {
                                        case .first:
                                            if let channel = ep.channelRef { selectedChannel = channel }
                                            else { onOpen() }
                                        case .second: onOpen()
                                        }
                                    }
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("打开播放页"))
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { onOpen() }
                            .accessibilityIdentifier("mini.cover")
                        VStack(alignment: .leading, spacing: 0) {
                            Button(action: onOpen) {
                                Text(ep.title).font(.callout).fontWeight(.medium).lineLimit(1)
                                    .frame(maxWidth: .infinity, minHeight: 25, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(Text("打开播放页"))
                            .accessibilityIdentifier("mini.title")
                            .contextMenu {
                                Button(role: .destructive) { player.closeWithUndo() } label: {
                                    Label("关闭播放器", systemImage: "xmark")
                                }
                            }
                            .accessibilityAction(named: Text("关闭播放器")) { player.closeWithUndo() }
                            if let reason = player.playbackError {
                                Button { player.retry() } label: {
                                    Text(reason).font(.caption).foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(Text("重新加载音频"))
                            } else if let channel = ep.channelRef, !ep.podcastTitle.isEmpty {
                                Button { selectedChannel = channel } label: {
                                    HStack(spacing: 4) {
                                        Text(ep.podcastTitle).lineLimit(1)
                                        Image(systemName: "chevron.right").font(.caption2).accessibilityHidden(true)
                                    }
                                    .font(.caption).foregroundStyle(accent)
                                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(Text("进入频道页"))
                                .accessibilityIdentifier("mini.channel")
                            } else {
                                Text(ep.podcastTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                                    .contentShape(Rectangle()).onTapGesture(perform: onOpen)
                            }
                        }
                    }
                    .navigationDestination(item: $selectedChannel) { PodcastDetailView(podcast: $0) }

                    Button {
                        if player.playbackError != nil { player.retry() } else { player.togglePlayPause() }
                    } label: {
                        Image(systemName: player.playbackError != nil ? "arrow.clockwise" : (player.isPlaying ? "pause.fill" : "play.fill"))
                            .font(.system(size: 20))
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                            .foregroundStyle(player.playbackError != nil ? .orange : .primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(playbackAction)

                    // 左右内边距 28，封面及间距 55，三个按钮各占 44。
                    if player.hasNext && !ep.isLive && width >= titleWidth + 215 {
                        Button { player.next() } label: {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 15))
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("下一集"))
                    }

                    Button { showQueue = true } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 16))
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("待播"))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider() }
        .sheet(isPresented: $showQueue) {
            if player.current?.isMusic == true {
                MusicQueueSheet().environmentObject(player)
            } else {
                QueueView()
                    .environmentObject(player)
                    .environmentObject(settings)
            }
        }
    }
}