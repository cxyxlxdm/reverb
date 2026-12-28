import SwiftUI

/// 待播队列。与 Android / 鸿蒙 / macOS 同一份 `player.userQueue`:它优先于上下文队列。
struct QueueView: View {
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    private var accent: Color { Theme.accent(settings.accentIndex) }

    var body: some View {
        NavigationStack {
            PlaybackQueueList { dismiss() }
            .pageSurface()
            .navigationTitle("待播")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .tint(accent)
    }
}
/// 音阁与弹层共用播放顺序，只有弹层在点播后关闭。
struct PlaybackQueueList: View {
    @EnvironmentObject var player: PlayerController
    var onPlay: () -> Void = {}
    @State private var confirmClear = false
    @State private var editMode: EditMode = .inactive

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
                        guard !editMode.isEditing else { return }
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
                    .accessibilityActions {
                        if idx > 0 {
                            Button("上移") { player.moveInQueue(from: idx, to: idx - 1) }
                        }
                        if idx + 1 < player.userQueue.count {
                            Button("下移") { player.moveInQueue(from: idx, to: idx + 2) }
                        }
                    }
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
                    if !player.userQueue.isEmpty {
                        Text(verbatim: "· \(player.userQueue.count)")
                        Spacer()
                        Button("清空", role: .destructive) { confirmClear = true }
                            .buttonStyle(.borderless)
                            .frame(minHeight: 44)
                            .accessibilityLabel(Text("清空待播"))
                            .accessibilityIdentifier("queue.clear")
                            .confirmationDialog("清空手动待播？", isPresented: $confirmClear, titleVisibility: .visible) {
                                Button("清空", role: .destructive) { player.clearQueue() }
                                Button("取消", role: .cancel) {}
                            } message: {
                                Text("仅移除手动添加的单集，当前单集和来源列表不受影响。此操作无法撤销。")
                            }
                    }
                }
            }
            if player.canPreviewContinuation && !player.sleepEndOfEpisode {
                Section {
                    Text(player.continuationLabel).lineLimit(3)
                } header: { Text("后续播放") }
            }
        }
        .listStyle(.plain)
        .environment(\.editMode, $editMode)
        .toolbar {
            if player.userQueue.count > 1 {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    } label: {
                        Image(systemName: editMode.isEditing ? "checkmark" : "arrow.up.arrow.down")
                    }
                    .accessibilityLabel(editMode.isEditing ? Text("结束排序") : Text("调整顺序"))
                    .accessibilityIdentifier("queue.sort")
                }
            }
        }
        .onChange(of: player.userQueue.count) { _, count in
            if count < 2 { editMode = .inactive }
            if count == 0 { confirmClear = false }
        }
    }
}
