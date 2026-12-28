import SwiftUI
import AVFoundation

enum ReplayPlan {
    static func window(_ ms: Int, seconds: Int) -> Range<Int>? {
        let end = seconds > 0 ? min(seconds, Int.max / 1000) * 1000 : Int.max
        guard ms >= 0, ms <= end, ms <= Int.max - 20000 else { return nil }
        return max(0, ms - 10000)..<min(end, ms + 20000)
    }

    static func ordered(_ ids: [String], notes: [EpisodeNote]) -> [EpisodeNote] {
        let lookup = Dictionary(notes.map { ($0.noteId, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { lookup[$0] }
    }
}

struct NoteReplayEntry: View {
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            Label("批注回听", systemImage: "play.square.stack")
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .buttonStyle(.plain).foregroundStyle(Color.accentColor)
        .accessibilityIdentifier("replay.open")
        .sheet(isPresented: $open) { NoteReplaySheet() }
    }
}

// A private transport never changes the primary player's item, progress ledger or queue.
@MainActor
private final class ReplayTransport: ObservableObject {
    @Published var list: [EpisodeNote] = []
    @Published var index = 0
    @Published var whole = false
    @Published var paused = false
    @Published var failed = false
    @Published var position = 0
    private let audio = AVPlayer()
    private var task: Task<Void, Never>?
    private var original: String?
    private var resume = false
    private var ready = false

    var current: EpisodeNote? { list.indices.contains(index) ? list[index] : nil }

    func begin(_ notes: [EpisodeNote], main: PlayerController) {
        guard !notes.isEmpty else { return }
        original = main.current?.id
        resume = main.isPlaying
        if resume { main.togglePlayPause() }
        list = notes
    }

    func stop(_ main: PlayerController, restore: Bool) {
        task?.cancel()
        task = nil
        audio.pause()
        audio.replaceCurrentItem(with: nil)
        if restore, resume, original == main.current?.id, !main.isPlaying { main.togglePlayPause() }
        resume = false
    }

    func toggle() {
        paused.toggle()
        if paused { audio.pause() } else if ready { audio.play() }
    }

    func extend() {
        whole = true
        audio.currentItem?.forwardPlaybackEndTime = .invalid
    }

    func advance(_ env: AppEnvironment, local: Bool, skip: Bool = false) {
        task?.cancel()
        audio.pause()
        audio.replaceCurrentItem(with: nil)
        if skip { index += 1 }
        whole = false
        ready = false
        paused = false
        while let note = current {
            if let url = Self.source(note, env, local: local),
               let range = ReplayPlan.window(note.positionMs, seconds: note.episode.durationSec) {
                let headers = url.isFileURL ? nil : env.repository.authHeader(for: url.absoluteString)
                let item = headers.map {
                    AVPlayerItem(asset: AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": ["Authorization": $0]]))
                } ?? AVPlayerItem(url: url)
                position = range.lowerBound
                audio.replaceCurrentItem(with: item)
                item.forwardPlaybackEndTime = CMTime(value: Int64(range.upperBound), timescale: 1000)
                task = Task { [weak self] in
                    guard let self else { return }
                    await self.run(item, range: range)
                    guard !Task.isCancelled else { return }
                    self.advance(env, local: local, skip: true)
                }
                return
            }
            failed = true
            index += 1
        }
    }

    private func run(_ item: AVPlayerItem, range: Range<Int>) async {
        for _ in 0..<200 {
            if Task.isCancelled { return }
            if item.status != .unknown { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        guard !Task.isCancelled else { return }
        let start = CMTime(value: Int64(range.lowerBound), timescale: 1000)
        guard item.status == .readyToPlay, await item.seek(to: start, toleranceBefore: .zero, toleranceAfter: .zero) else {
            if !Task.isCancelled { failed = true }
            return
        }
        guard !Task.isCancelled else { return }
        ready = true
        if !paused { audio.play() }
        var stalled = 0
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 80_000_000)
            if Task.isCancelled { return }
            let now = item.currentTime().seconds
            if item.status == .failed || stalled > 250 { failed = true; return }
            guard now.isFinite, now >= 0 else { stalled += 1; continue }
            let ms = Int(now * 1000)
            stalled = !paused && ms == position ? stalled + 1 : 0
            position = ms
            let duration = item.duration.seconds
            if (!whole && ms + 40 >= range.upperBound) || (duration.isFinite && now + 0.04 >= duration) { return }
        }
    }

    static func source(_ n: EpisodeNote, _ env: AppEnvironment, local: Bool) -> URL? {
        let ep = n.episode
        guard !ep.isLive, !ep.isMusic, ReplayPlan.window(n.positionMs, seconds: ep.durationSec) != nil else { return nil }
        let url = URL(string: ep.audioUrl)
        for case let candidate? in [env.downloads.localURL(ep.id), env.audioCache.localURL(ep.id), url] {
            if candidate.isFileURL, let size = try? candidate.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 {
                return candidate
            }
        }
        guard !local, let url, ["https","http"].contains(url.scheme), url.host != nil else { return nil }
        #if os(iOS)
        if CellularGate.blocked() { return nil }
        #endif
        return url
    }
}

private struct NoteReplaySheet: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var main: PlayerController
    @Environment(\.dismiss) private var dismiss
    @StateObject private var replay = ReplayTransport()
    @State private var ids: [String] = []
    @State private var local = true

    private var selected: [EpisodeNote] { ReplayPlan.ordered(ids, notes: env.notes.notes) }
    private func canPlay(_ note: EpisodeNote) -> Bool { ReplayTransport.source(note, env, local: local) != nil }
    private var active: Bool { !replay.list.isEmpty }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("批注回听").font(.headline)
                Spacer()
                Button("关闭") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if active {
                ScrollView {
                    VStack(spacing: 16) {
                        if let note = replay.current {
                            Text("\(replay.index + 1) / \(replay.list.count) · \(Fmt.clock(replay.position))")
                                .monospacedDigit().foregroundStyle(.secondary)
                            Text(note.episode.title).font(.title2.bold())
                            Text(note.text).font(.body)
                            HStack {
                                Button { replay.toggle() } label: {
                                    if replay.paused { Text("继续播放") } else { Text("暂停") }
                                }
                                Button("跳过这条") { replay.advance(env, local: local, skip: true) }
                            }.buttonStyle(.bordered)
                            if !replay.whole { Button("切到整集") { replay.extend() } }
                        } else { Text("回听结束").font(.title2) }
                        if replay.failed { Text("部分批注无法播放，已跳过").font(.caption) }
                        Text("已保留原播放位置和队列").foregroundStyle(.secondary)
                        if let title = main.current?.title { Text(title).lineLimit(2) }
                    }
                    .frame(maxWidth: .infinity)
                }
                Button {
                    replay.stop(main, restore: true)
                    dismiss()
                } label: {
                    if main.current != nil { Text("恢复原播放") } else { Text("结束回听") }
                }.buttonStyle(.borderedProminent)
            } else {
                Text("按选择顺序播放每条批注前 10 秒和后 20 秒。").foregroundStyle(.secondary).font(.callout)
                Toggle("仅回听本地音频", isOn: $local)
                ScrollView {
                    LazyVStack(alignment: .leading) {
                        ForEach(env.notes.notes) { note in
                            Button {
                                if let i = ids.firstIndex(of: note.noteId) { ids.remove(at: i) }
                                else { ids.append(note.noteId) }
                            } label: {
                                HStack {
                                    if let i = ids.firstIndex(of: note.noteId) {
                                        Text(String(i + 1)).bold().foregroundStyle(Color.accentColor).frame(minWidth: 26)
                                    } else { Image(systemName: "circle").foregroundStyle(.secondary).frame(width: 26) }
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(note.text).lineLimit(2)
                                        Text("\(Fmt.clock(note.positionMs)) · \(note.episode.title)").lineLimit(1).font(.caption)
                                        if !canPlay(note) { Text("不可用，将跳过").font(.caption).foregroundStyle(.secondary) }
                                        else if !local && ReplayTransport.source(note, env, local: true) == nil {
                                            Text("未下载，需联网").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                }.padding(.vertical, 6).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("replay."+note.noteId)
                            Divider()
                        }
                    }
                }
                Button("开始回听") {
                    let ordered = selected
                    let notes = ordered.filter(canPlay)
                    guard !notes.isEmpty else { return }
                    replay.failed = notes.count != ordered.count
                    replay.begin(notes, main: main)
                    replay.advance(env, local: local)
                }.buttonStyle(.borderedProminent).disabled(!selected.contains(where: canPlay) || main.buffering)
            }
        }
        .padding(20)
        #if os(macOS)
        .frame(width: 460, height: 500)
        .neutralInitialFocus()
        #endif
        .onChange(of: main.isPlaying) { playing in if active && playing { dismiss() } }
        .onChange(of: main.current?.id) { _ in if active { dismiss() } }
        .onDisappear { replay.stop(main, restore: false) }
    }
}
