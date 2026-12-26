import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum LocalMusic {
    static let folder = AppSupport.dir.appendingPathComponent("PrivateMusic", isDirectory: true)
    static let formats = ["mp3","m4a","aac","flac","wav","aiff","alac"]
    static func file(_ name: String) -> URL? {
        guard !name.hasPrefix("."), !name.contains("/"), !name.contains("\\"),
              formats.contains((name as NSString).pathExtension.lowercased()) || name.hasSuffix(".lrc") else { return nil }
        return folder.appendingPathComponent(name)
    }
    static func episode(_ name: String) -> Episode {
        let parts = (name as NSString).deletingPathExtension.components(separatedBy: " - ")
        let artist = parts.count > 1 ? parts[0] : NSLocalizedString("音乐", comment: "")
        let title = parts.count > 1 ? parts.dropFirst().joined(separator: " - ") : parts[0]
        let id = "local-music:" + name
        return Episode(id: id, title: title, description: "", audioUrl: id, artworkUrl: "", podcastTitle: artist)
    }
    static func scan() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { file($0) != nil && !$0.hasSuffix(".lrc") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    static func copy(_ urls: [URL]) -> Bool {
        let fm = FileManager.default
        do { try fm.createDirectory(at: folder, withIntermediateDirectories: true) } catch { return false }
        AppSupport.excludeFromBackup(folder)
        var ok = true
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let tmp = folder.appendingPathComponent("." + UUID().uuidString)
            defer { try? fm.removeItem(at: tmp) }
            do {
                let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? 0) > 0,
                      let target = file(url.pathExtension.lowercased() == "lrc" ?
                        url.deletingPathExtension().lastPathComponent + ".lrc" : url.lastPathComponent), !fm.fileExists(atPath: target.path),
                      target.pathExtension != "lrc" || (info.fileSize ?? 0) <= 1048576 else { ok = false; continue }
                try fm.copyItem(at: url, to: tmp)
                try fm.moveItem(at: tmp, to: target)
            } catch { ok = false }
        }
        return ok
    }
    static func lyrics(_ text: String) -> [(Int, String)] {
        var lines: [(Int, String)] = []
        for line in text.components(separatedBy: .newlines) {
            let parts = line.components(separatedBy: "]")
            guard parts.count > 1, let words = parts.last else { continue }
            for tag in parts.dropLast() {
                let pair = tag.dropFirst().split(separator: ":")
                guard tag.first == "[", pair.count == 2, let m = Int(pair[0]), (0...999).contains(m),
                      let s = Double(pair[1]), s >= 0, s < 60 else { continue }
                lines.append((m * 60000 + Int((s * 1000).rounded()), words))
            }
        }
        return lines.sorted { $0.0 < $1.0 }
    }
}

struct MusicLibraryView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @State private var names: [String] = []
    @State private var query = ""
    @FocusState private var editing: Bool
    @State private var filter = ""
    @State private var lists = UserDefaults.standard.dictionary(forKey: "music_lists") as? [String: [String]] ?? [:]
    @State private var online = false
    @State private var picking = false
    @State private var busy = false
    @State private var failed = false
    @State private var removing: String?
    @State private var adding: String?
    @State private var draft = ""

    private var visible: [String] {
        names.filter { (filter.isEmpty || lists[filter]?.contains($0) == true) &&
            (query.isEmpty || $0.localizedCaseInsensitiveContains(query)) }
    }
    private func toggle(_ name: String, _ key: String) {
        var members = lists[key] ?? []
        if members.contains(name) { members.removeAll { $0 == name } } else { members.append(name) }
        lists[key] = members.isEmpty ? nil : members
        if lists[filter] == nil { filter = "" }
        UserDefaults.standard.set(lists, forKey: "music_lists")
    }
    private var emptyLibrary: some View {
        GeometryReader { size in
            ScrollView {
                VStack(spacing: 12) {
                    MusicRecord(size: 150).padding(.bottom, 12)
                    Text("还没有本地歌曲").font(.title2.bold())
                    Text("导入音频和同名 LRC 歌词，离线也能听。").font(.callout).foregroundStyle(.secondary)
                    Button { picking = true } label: {
                        Label("导入音乐", systemImage: "plus").padding(.horizontal, 12).padding(.vertical, 6)
                    }.buttonStyle(.borderedProminent).disabled(busy).padding(.top, 12)
                    Text(verbatim: "MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV").font(.caption).foregroundStyle(.secondary)
                }.multilineTextAlignment(.center).padding(.vertical, 16)
                    .frame(maxWidth: .infinity, minHeight: max(0, size.size.height - 60)).padding(.bottom, 60)
            }
        }
    }

    private func remove(_ name: String) {
        guard let url = LocalMusic.file(name) else { return }
        do {
            try FileManager.default.removeItem(at: url)
            player.forgetMusic(name)
            names.removeAll { $0 == name }
            for key in Array(lists.keys) where lists[key]?.contains(name) == true { toggle(name, key) }
            if !names.contains(where: { ($0 as NSString).deletingPathExtension == url.deletingPathExtension().lastPathComponent }) {
                try? FileManager.default.removeItem(at: url.deletingPathExtension().appendingPathExtension("lrc"))
            }
        } catch { failed = true }
    }
    var body: some View {
        VStack(spacing: 12) {
            OnlineMusicView(online: $online)
            if !online {
                if busy { ProgressView() }
                if failed { Text("部分文件重名、不支持或无法读取").foregroundStyle(.secondary) }
                if names.isEmpty { emptyLibrary } else { library }
            }
        }
        .frame(maxWidth: 800, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, Metrics.pagePadding)
        .accentColor(Theme.accent(settings.accentIndex))
        .task { names = LocalMusic.scan() }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio, .data], allowsMultipleSelection: true) { result in
            guard let urls = try? result.get(), !urls.isEmpty else { return }
            busy = true
            Task {
                let ok = await Task.detached(priority: .utility) { LocalMusic.copy(urls) }.value
                names = LocalMusic.scan()
                failed = !ok
                busy = false
            }
        }
        .alert("移除歌曲", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), presenting: removing) { name in
            Button("移除歌曲", role: .destructive) { remove(name) }
            Button("取消", role: .cancel) {}
        } message: { name in
            Text(name + "\n" + NSLocalizedString("移除曲库副本和关联歌词？原文件不受影响。", comment: ""))
        }
        .alert("新建歌单", isPresented: Binding(get: { adding != nil }, set: { if !$0 { adding = nil } }), presenting: adding) { name in
            TextField("歌单", text: $draft)
            Button("完成") {
                let key = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                if !key.isEmpty && key != "*" && lists[key]?.contains(name) != true { toggle(name, key) }
            }
            Button("取消", role: .cancel) {}
        }
    }
    private var library: some View {
        VStack(spacing: 10) {
            MusicSearchField(text: $query, hint: "搜索曲名或歌手", focus: $editing) { editing = false }
            HStack {
                Menu {
                    Picker("歌单", selection: $filter) {
                        Text("全部歌曲").tag("")
                        Text("我喜欢的音乐").tag("*")
                        ForEach(lists.keys.sorted().filter { $0 != "*" }, id: \.self) { key in
                            Text(verbatim: key).tag(key)
                        }
                    }.pickerStyle(.inline)
                } label: {
                    Label(filter == "" ? NSLocalizedString("全部歌曲", comment: "") :
                          filter == "*" ? NSLocalizedString("我喜欢的音乐", comment: "") : filter,
                          systemImage: "music.note.list").lineLimit(1)
                }.menuStyle(.borderlessButton)
                Spacer()
                Button { picking = true } label: {
                    Label("导入音乐", systemImage: "plus")
                }.buttonStyle(.borderless).disabled(busy).fixedSize()
            }.frame(minHeight: 36)
            let items = visible
            if items.isEmpty { Text("没有匹配的歌曲").foregroundStyle(.secondary) }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element) { index, name in
                        song(index, name, items)
                    }
                }.padding(.bottom, 90)
            }
        }
    }

    private func song(_ index: Int, _ name: String, _ items: [String]) -> some View {
        let ep = LocalMusic.episode(name)
        return HStack {
            Button {
                player.playOrToggle(ep, queue: items.map(LocalMusic.episode), tag: "music")
            } label: {
                MusicRow(index: index, ep: ep, showDuration: false)
            }.buttonStyle(.plain)
            Button { toggle(name, "*") } label: {
                Image(systemName: lists["*"]?.contains(name) == true ? "heart.fill" : "heart").frame(width: 40, height: 44)
            }.accessibilityLabel(Text("我喜欢的音乐"))
            Menu {
                Button("新建歌单") { draft = ""; adding = name }
                ForEach(lists.keys.sorted().filter { $0 != "*" }, id: \.self) { key in
                    Button((lists[key]?.contains(name) == true ? "✓ " : "") + key) { toggle(name, key) }
                }
                Button("移除歌曲", role: .destructive) { removing = name }
            } label: { Image(systemName: "ellipsis.circle").frame(width: 36, height: 44) }.fixedSize().accessibilityLabel(Text("歌单"))
        }
    }
}

struct MusicNowPlaying: View {
    @EnvironmentObject var player: PlayerController
    let ep: Episode
    @State private var lines: [(Int, String)] = []
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    let size = min(212, max(112, proxy.size.height * 0.31))
                    if ep.artworkUrl.isEmpty { MusicRecord(size: size) }
                    else { Artwork(url: ep.artworkUrl, size: size, corner: 20) }
                    Text(ep.title).font(.title2.bold()).lineLimit(2)
                    Text(ep.podcastTitle).foregroundStyle(.secondary)
                    if ep.isOnlineMusic {
                        if let error = player.playbackError {
                            Button(error) { player.retry() }
                        } else {
                            Text(verbatim: ep.isNeteaseMusic ? NSLocalizedString("网易云", comment: "") : "Audius")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    if !lines.isEmpty {
                        Text(lines.last(where: { $0.0 <= player.positionMs })?.1 ?? "")
                            .foregroundStyle(Color.accentColor).lineLimit(3).frame(minHeight: 54)
                    }
                    Slider(value: Binding(get: { Double(player.positionMs) }, set: { player.seek(toMs: Int($0)) }),
                           in: 0...Double(max(1,player.durationMs)))
                    HStack {
                        Text(Fmt.clock(player.positionMs))
                        Spacer()
                        Text(Fmt.clock(player.durationMs))
                    }.monospacedDigit().font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 36) {
                        Button { player.previous() } label: { Image(systemName: "backward.end.fill") }.disabled(!player.hasPrev)
                        Button { player.togglePlayPause() } label: { Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 58)).foregroundStyle(Color.accentColor) }
                        Button { player.next() } label: { Image(systemName: "forward.end.fill") }.disabled(!player.hasNext)
                    }.font(.title2).buttonStyle(.plain)
                    Button { player.cyclePlayMode("music") } label: {
                        switch player.mode(for: "music") {
                        case .sequential: Text("顺序播放")
                        case .repeatOne: Text("单曲循环")
                        case .shuffle: Text("随机播放")
                        }
                    }
                }.multilineTextAlignment(.center).padding(24).frame(maxWidth: 520, minHeight: proxy.size.height)
            }.frame(maxWidth: .infinity)
        }
        .task(id: ep.id) {
            lines = []
            guard !ep.isOnlineMusic, let url = LocalMusic.file(String(ep.id.dropFirst(12))) else { return }
            let result = await Task.detached {
                LocalMusic.lyrics((try? String(contentsOf: url.deletingPathExtension().appendingPathExtension("lrc"), encoding: .utf8)) ?? "")
            }.value
            if !Task.isCancelled { lines = result }
        }
    }
}

struct MusicSearchField: View {
    @Binding var text: String
    let hint: LocalizedStringKey
    let focus: FocusState<Bool>.Binding
    let submit: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: submit) {
                Image(systemName: "magnifyingglass").frame(width: 44, height: 44)
            }.accessibilityLabel(Text("搜索音乐")).disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            TextField(hint, text: $text).textFieldStyle(.plain).focused(focus)
                .submitLabel(.search).onSubmit(submit).foregroundStyle(.primary)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                }.accessibilityLabel(Text("清除"))
            }
        }.buttonStyle(.plain).foregroundStyle(.secondary)
            .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct MusicRow: View {
    @EnvironmentObject var player: PlayerController
    let index: Int
    let ep: Episode
    let showDuration: Bool

    var body: some View {
        let selected = player.current?.id == ep.id
        HStack(spacing: 10) {
            Group {
                if selected {
                    Image(systemName: player.isPlaying ? "waveform" : "pause.fill").foregroundStyle(Color.accentColor)
                } else { Text(String(format: "%02d", index + 1)).monospacedDigit().font(.caption).foregroundStyle(.secondary) }
            }.frame(width: 28, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(ep.title).lineLimit(1).foregroundStyle(selected ? Color.accentColor : Color.primary)
                Text(ep.podcastTitle).font(.caption).lineLimit(1).foregroundStyle(.secondary)
            }
            Spacer()
            if showDuration && ep.durationSec > 0 {
                Text(Fmt.clock(ep.durationSec * 1000)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
        }.padding(.vertical, 10).contentShape(Rectangle())
    }
}

private struct MusicRecord: View {
    let size: CGFloat
    var body: some View {
        let dark = Color(white: 0.09)
        let sheen = Color(white: 0.27)
        ZStack {
            Circle().fill(Color.accentColor.opacity(0.08))
            Circle().fill(AngularGradient(colors: [dark, sheen, dark, dark, sheen, dark, dark], center: .center))
                .padding(size * 0.065)
            ForEach(4...9, id: \.self) { i in
                Circle().stroke(Color.white.opacity(0.12)).padding(size * (0.44 - 0.0375 * CGFloat(i)))
            }
            Circle().fill(Color.accentColor).padding(size * 0.325)
            Circle().fill(dark).padding(size * 0.4625)
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}
