import SwiftUI

/// 待播队列。与 Android / 鸿蒙 / macOS 同一份 `player.userQueue`:它优先于上下文队列。
struct QueueView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

    private var accent: Color { Theme.accent(settings.accentIndex) }

    var body: some View {
        NavigationStack {
            PlaybackQueueList { dismiss() }
            .navigationTitle("待播")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
                if !player.userQueue.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .destructive) { confirmClear = true } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel(Text("清空"))
                    }
                }
                if !player.userQueue.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) { EditButton() }
                }
            }
            .confirmationDialog("清空播放队列?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("清空", role: .destructive) { player.clearQueue() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将清空待播队列中的全部单集，无法恢复。")
            }
        }
        .tint(accent)
    }
}
/// 音阁与弹层共用播放顺序，只有弹层在点播后关闭。
struct PlaybackQueueList: View {
    @EnvironmentObject var player: PlayerController
    var onPlay: () -> Void = {}

    var body: some View {
        List {
            if let episode = player.current {
                Section {
                    Text(episode.title).fontWeight(.medium).lineLimit(2)
                    if player.canPreviewContinuation {
                        Toggle("本集结束后停止播放", isOn: Binding(
                            get: { player.sleepEndOfEpisode },
                            set: { stop in
                                if stop { player.setSleepEndOfEpisode() }
                                else { player.cancelSleep() }
                            }
                        ))
                        .toggleStyle(.switch)
                    }
                } header: { Text("正在播放") }
            }
            Section {
                if player.userQueue.isEmpty {
                    Text("暂无手动待播").foregroundStyle(.secondary)
                }
                ForEach(Array(player.userQueue.enumerated()), id: \.element.id) { idx, ep in
                    Button {
                        player.playFromQueue(id: ep.id)
                        onPlay()
                    } label: {
                        HStack(spacing: 10) {
                            Text("\(idx + 1)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 22)
                            Artwork(url: ep.artworkUrl, size: 38, corner: 7)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ep.title).font(.callout).lineLimit(2)
                                Text(ep.podcastTitle).font(.caption)
                                    .foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            player.removeFromQueue(ep.id)
                        } label: {
                            Label("移除", systemImage: "trash")
                        }
                    }
                }
                .onMove { from, to in
                    guard let f = from.first else { return }
                    player.moveInQueue(from: f, to: to)
                }
            } header: {
                HStack {
                    Text("手动待播")
                    Text(verbatim: "· \(player.userQueue.count)")
                }
            }
            if player.canPreviewContinuation && !player.sleepEndOfEpisode {
                Section {
                    Text(player.continuationLabel).lineLimit(3)
                } header: { Text("后续播放") }
            }
        }
        .listStyle(.plain)
    }
}
