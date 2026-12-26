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
    @State private var names: [String] = []
    @State private var query = ""
    @State private var filter = ""
    @State private var lists = UserDefaults.standard.dictionary(forKey: "music_lists") as? [String: [String]] ?? [:]
    @State private var online = false
    @State private var genre = "华语"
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
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button { picking = true } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "music.note.list").font(.largeTitle).foregroundStyle(Color.accentColor)
                        Text("导入音乐").font(.title2.bold())
                        Text("选择本地音频，可同时导入同名 LRC 歌词。支持「歌手 - 曲名」文件名。")
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: "MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV").font(.caption)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
                        .background(Color.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 20))
                }.buttonStyle(.plain).disabled(busy)
                Button { online = true } label: {
                    Label("在线音乐", systemImage: "globe").font(.title2.bold())
                }.buttonStyle(.plain)
                Text("在余音里直接听 Audius 与网易云的免费曲目；登录后可播放账号已有权益的歌曲。支持后台播放和锁屏控制。")
                    .font(.callout).foregroundStyle(.secondary)
                let symbols = ["mic.fill", "leaf.fill", "pianokeys", "headphones", "waveform", "music.note"]
                let genres = ["华语", "国风", "Jazz", "Indie", "R&B", "Rock"]
                let colors: [Color] = [.teal, .orange, .purple]
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 12)], spacing: 12) {
                    ForEach(genres.indices, id: \.self) { i in
                        Button {
                            genre = genres[i]
                            online = true
                        } label: {
                            HStack {
                                Image(systemName: symbols[i]).foregroundStyle(colors[i % 3])
                                Text(verbatim: genres[i]).font(.headline)
                                Spacer()
                            }.padding(16).background(colors[i % 3].opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(.bottom, 90)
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
            HStack {
                Menu {
                    Button("全部歌曲") { filter = "" }
                    Button("我喜欢的音乐") { filter = "*" }
                    ForEach(lists.keys.sorted().filter { $0 != "*" }, id: \.self) { key in
                        Button(key) { filter = key }
                    }
                } label: {
                    Label(filter == "" ? NSLocalizedString("全部歌曲", comment: "") :
                          filter == "*" ? NSLocalizedString("我喜欢的音乐", comment: "") : filter,
                          systemImage: "music.note.list").lineLimit(1)
                }
                Spacer()
                if busy { ProgressView() }
                Button("导入音乐") { picking = true }.disabled(busy).buttonStyle(.borderedProminent)
            }
            if !names.isEmpty {
                Button { online = true } label: {
                Label("在线音乐", systemImage: "globe").frame(maxWidth: .infinity)
            }.buttonStyle(.bordered)
                TextField("搜索曲名或歌手", text: $query).textFieldStyle(.roundedBorder)
            }
            if failed { Text("部分文件重名、不支持或无法读取").foregroundStyle(.secondary) }
            let items = visible
            if names.isEmpty {
                emptyLibrary
            } else if items.isEmpty {
                Spacer()
                Image(systemName: "music.note.list").font(.largeTitle).foregroundStyle(.secondary)
                Text("没有匹配的歌曲")

                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items, id: \.self) { name in
                            song(name, items)
                            Divider()
                        }
                    }.padding(.bottom, 90)
                }
            }
        }
        .padding(.horizontal).padding(.top, 8)
        .task { names = LocalMusic.scan() }
        .sheet(isPresented: $online) { OnlineMusicView(initial: genre).environmentObject(player) }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio, .data], allowsMultipleSelection: true) { result in
            guard let urls = try? result.get() else { failed = true; return }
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
    private func song(_ name: String, _ items: [String]) -> some View {
        let ep = LocalMusic.episode(name)
        return HStack {
            Button {
                player.playOrToggle(ep, queue: items.map(LocalMusic.episode), tag: "music")
            } label: {
                HStack {
                    Image(systemName: player.current?.id == ep.id && player.isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(Color.accentColor).frame(width: 32)
                    VStack(alignment: .leading) {
                        Text(ep.title).lineLimit(1)
                        Text(ep.podcastTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button { toggle(name, "*") } label: {
                Image(systemName: lists["*"]?.contains(name) == true ? "heart.fill" : "heart")
            }.accessibilityLabel(Text("我喜欢的音乐"))
            Menu {
                Button("新建歌单") { draft = ""; adding = name }
                ForEach(lists.keys.sorted().filter { $0 != "*" }, id: \.self) { key in
                    Button((lists[key]?.contains(name) == true ? "✓ " : "") + key) { toggle(name, key) }
                }
                Button("移除歌曲", role: .destructive) { removing = name }
            } label: { Image(systemName: "ellipsis.circle") }.fixedSize()
        }.padding(.vertical, 10)
    }
}

struct MusicNowPlaying: View {
    @EnvironmentObject var player: PlayerController
    let ep: Episode
    @State private var lines: [(Int, String)] = []
    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "music.note").font(.system(size: 68)).foregroundStyle(Color.accentColor)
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
            Text(lines.last(where: { $0.0 <= player.positionMs })?.1 ?? "")
                .multilineTextAlignment(.center).frame(minHeight: 60)
            Slider(value: Binding(get: { Double(player.positionMs) }, set: { player.seek(toMs: Int($0)) }),
                   in: 0...Double(max(1,player.durationMs)))
            HStack(spacing: 36) {
                Button { player.previous() } label: { Image(systemName: "backward.end.fill") }.disabled(!player.hasPrev)
                Button { player.togglePlayPause() } label: { Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.largeTitle) }
                Button { player.next() } label: { Image(systemName: "forward.end.fill") }.disabled(!player.hasNext)
            }.font(.title2).buttonStyle(.plain)
            Button { player.cyclePlayMode("music") } label: {
                switch player.mode(for: "music") {
                case .sequential: Text("顺序播放")
                case .repeatOne: Text("单曲循环")
                case .shuffle: Text("随机播放")
                }
            }
            Spacer()
        }.padding(24)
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
