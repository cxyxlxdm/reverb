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

#if os(iOS)
private enum ModuleTopKey: EnvironmentKey { static let defaultValue = 0 }
private enum ModuleVisibleKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var moduleTopToken: Int {
        get { self[ModuleTopKey.self] }
        set { self[ModuleTopKey.self] = newValue }
    }
    var modulePageVisible: Bool {
        get { self[ModuleVisibleKey.self] }
        set { self[ModuleVisibleKey.self] = newValue }
    }
}
#endif

/// 回顶只交给当前纵向列表。横向分页器及离屏列表保持原来的阅读位置。
struct ModuleScrollView<Content: View>: View {
    @ViewBuilder let content: () -> Content
    #if os(iOS)
    @Environment(\.moduleTopToken) private var token
    @Environment(\.modulePageVisible) private var active
    #endif

    var body: some View {
        #if os(iOS)
        ScrollViewReader { reader in
            ScrollView {
                Color.clear.frame(height: 0).id("module-top")
                content()
            }
            .onChange(of: token) { _, _ in
                if active { reader.scrollTo("module-top", anchor: .top) }
            }
        }
        #else
        ScrollView { content() }
        #endif
    }
}

struct MusicLibraryView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @State private var tracks: [Episode] = []
    @State private var revision = 0
    #if os(macOS)
    @Environment(\.libraryReading) private var reading
    #endif
    @State private var query = ""
    @FocusState private var editing: Bool
    @State private var picking = false
    @State private var busy = false
    @State private var failed = false
    @State private var removing: String?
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

    private func reload() async {
        revision += 1
        let request = revision
        let result = await Task.detached(priority: .userInitiated) { LocalMusic.scan().map(LocalMusic.episode) }.value
        if !Task.isCancelled, request == revision { tracks = result }
    }

    private func remove(_ name: String) {
        guard let url = LocalMusic.file(name) else { return }
        do {
            try FileManager.default.removeItem(at: url)
            player.forgetMusic(name)
            revision += 1
            tracks.removeAll { $0.id == "local-music:" + name }
            MusicShelf.shared.forget("local-music:" + name)
            if !tracks.contains(where: { (String($0.id.dropFirst("local-music:".count)) as NSString).deletingPathExtension == url.deletingPathExtension().lastPathComponent }) {
                try? FileManager.default.removeItem(at: url.deletingPathExtension().appendingPathExtension("lrc"))
            }
        } catch { failed = true }
    }
    var body: some View {
        MusicPages {
            VStack(spacing: 12) {
                if busy { ProgressView() }
                if failed { Text("部分文件重名、不支持或无法读取").foregroundStyle(.secondary) }
                if tracks.isEmpty { emptyLibrary } else { library }
            }
        } mine: {
            MyMusic(local: tracks)
        }
        .frame(maxWidth: 800, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, Metrics.pagePadding)
        .accentColor(Theme.accent(settings.accentIndex))
        #if os(macOS)
        .onAppear { if let reading { query = reading.localQuery } }
        .onChange(of: query) { value in reading?.localQuery = value }
        #endif
        .task { await reload() }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio, .data], allowsMultipleSelection: true) { result in
            guard let urls = try? result.get(), !urls.isEmpty else { return }
            busy = true
            Task {
                let ok = await Task.detached(priority: .utility) { LocalMusic.copy(urls) }.value
                await reload()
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
    }

    private var library: some View {
        VStack(spacing: 10) {
            HStack {
                MusicSearchField(text: $query, hint: "搜索曲名或歌手", focus: $editing) { editing = false }
                Button { picking = true } label: {
                    Label("导入音乐", systemImage: "plus")
                }.buttonStyle(.borderless).disabled(busy).fixedSize()
            }
            let songs = query.isEmpty ? tracks : tracks.filter { $0.id.dropFirst("local-music:".count).localizedCaseInsensitiveContains(query) }
            if songs.isEmpty { Text("没有匹配的歌曲").foregroundStyle(.secondary) }
            MusicTrackList(items: songs) { removing = String($0.id.dropFirst("local-music:".count)) }
        }
    }
}

struct MusicPlaybackPages<Cover: View>: View {
    let ep: Episode
    let side: CGFloat
    @ViewBuilder let cover: () -> Cover
    @State private var page = 0
    @State private var excerpt: MusicShare?

    var body: some View {
        VStack(spacing: 10) {
            #if os(iOS)
            TabView(selection: $page) {
                cover().tag(0)
                MusicLyrics(ep: ep, active: page == 1) { excerpt = $0 }.id(ep.id).tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: side + 10)
            #else
            ZStack {
                if page == 0 { cover() }
                MusicLyrics(ep: ep, active: page == 1) { excerpt = $0 }
                    .id(ep.id).opacity(page == 1 ? 1 : 0)
                    .allowsHitTesting(page == 1).accessibilityHidden(page != 1)
            }.frame(height: side)
            #endif
            Picker("音乐", selection: $page) {
                Text("封面").tag(0)
                Text("歌词").tag(1)
            }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 200)
        }
        .sheet(item: $excerpt) { MusicSharePreview(song: $0) }
    }
}

private struct MusicLyrics: View {
    @EnvironmentObject var player: PlayerController
    let ep: Episode
    let active: Bool
    let onShare: (MusicShare) -> Void
    @State private var selecting = false
    @State private var selected = Set<Int>()
    @State private var limit = false
    @State private var lines: [(Int, String)] = []
    @EnvironmentObject private var env: AppEnvironment
    @State private var loading = true
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if failed {
                Button("重试") { failed = false; attempt += 1 }
            } else if loading {
                ProgressView()
            } else if lines.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.quote").font(.title)
                    Text("暂无歌词")
                    if !ep.isOnlineMusic {
                        Text("导入与音频同名的 LRC 文件，即可查看同步歌词。").font(.caption)
                    }
                }.foregroundStyle(.secondary).multilineTextAlignment(.center)
            } else {
                VStack(spacing: 0) {
                    selectionBar
                    if limit {
                        Text("最多选 6 句，共 180 字").font(.caption).foregroundStyle(.secondary)
                    }
                    lyricList
                }
            }
        }
        .onChange(of: active) { visible in
            if !visible { cancel() }
        }
        .task(id: active ? attempt : -1) {
            guard active, loading else { return }
            do {
                var remote = ""
                if ep.isNeteaseMusic && env.settings.privacyAccepted {
                    remote = try await env.netease.lyrics(for: ep)
                }
                let text = remote
                let result = await Task.detached {
                    var source = text
                    if !ep.isOnlineMusic, ep.audioUrl == ep.id,
                       let url = LocalMusic.file(String(ep.id.dropFirst("local-music:".count))) {
                        let file = url.deletingPathExtension().appendingPathExtension("lrc")
                        source = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
                    }
                    return LocalMusic.lyrics(source).filter { !$0.1.trimmingCharacters(in: .whitespaces).isEmpty }
                }.value
                try Task.checkCancellation()
                lines = result
                loading = false
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private func cancel() {
        selecting = false
        selected = []
        limit = false
    }

    private func toggle(_ index: Int) {
        selecting = true
        var next = selected
        if !next.insert(index).inserted { next.remove(index) }
        limit = next.count > 6 || next.reduce(0) { $0 + lines[$1].1.count } > 180
        if !limit { selected = next }
    }

    private func tap(_ index: Int) {
        if selecting { toggle(index) }
        else if player.current?.id == ep.id { player.seek(toMs: lines[index].0) }
    }

    private var selectionBar: some View {
        HStack {
            if selecting {
                Button("取消", action: cancel)
                Spacer()
                Text(verbatim: "\(selected.count)/6").monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                Button("分享歌词") {
                    onShare(MusicShare(ep, excerpt: selected.sorted().map { lines[$0].1 }))
                }.disabled(selected.isEmpty).accessibilityIdentifier("lyrics.share")
            } else {
                Spacer()
                Button { selecting = true } label: {
                    Label("摘词", systemImage: "quote.opening")
                }.accessibilityIdentifier("lyrics.select")
            }
        }.buttonStyle(.borderless).font(.callout).frame(minHeight: 40)
    }

    private func row(_ index: Int, current: Int?) -> some View {
        let picked = selected.contains(index)
        let highlighted = selecting ? picked : index == current
        return HStack {
            if selecting {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(picked ? Color.accentColor : Color.secondary)
            }
            Text(verbatim: lines[index].1)
                .font(highlighted ? .headline : .body)
                .foregroundStyle(highlighted ? Color.accentColor : Color.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(.horizontal, 8)
        .background(Color.accentColor.opacity(picked ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 12))
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .gesture(LongPressGesture().exclusively(before: TapGesture()).onEnded { value in
            switch value {
            case .first: toggle(index)
            case .second: tap(index)
            }
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: lines[index].1))
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { tap(index) }
        .accessibilityAction(named: Text("摘词")) { toggle(index) }
    }

    private var lyricList: some View {
        let current = active && !selecting ? lines.lastIndex { $0.0 <= player.positionMs } : nil
        return GeometryReader { proxy in
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(lines.indices, id: \.self) { index in
                            row(index, current: current).id(index)
                        }
                    }.padding(.vertical, max(0, (proxy.size.height - 44) / 2))
                }
                .task(id: current) {
                    guard active, !selecting else { return }
                    await Task.yield()
                    if !Task.isCancelled {
                        withAnimation { scroll.scrollTo(current ?? 0, anchor: .center) }
                    }
                }
            }
        }
    }
}

struct MusicActions: View {
    @EnvironmentObject var player: PlayerController
    let ep: Episode
    @State private var showQueue = false
    @State private var sharedSong: MusicShare?

    var body: some View {
        HStack(spacing: 12) {
            MusicHeart(ep: ep)
            Button { player.cyclePlayMode("music") } label: {
                Group {
                    switch player.mode(for: "music") {
                    case .sequential: Text("顺序播放")
                    case .repeatOne: Text("单曲循环")
                    case .shuffle: Text("随机播放")
                    }
                }.font(.callout).frame(minHeight: 44)
            }
            Button { sharedSong = MusicShare(ep) } label: {
                Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel(Text("分享歌曲")).help("分享歌曲")
            Button { showQueue = true } label: {
                Image(systemName: "music.note.list").frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel(Text("播放列表")).help("播放列表")
        }.buttonStyle(.plain).font(.title3)
        .sheet(isPresented: $showQueue) { MusicQueueSheet() }
        .sheet(item: $sharedSong) { song in MusicSharePreview(song: song) }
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
            Group {
                #if os(iOS)
                TextField(hint, text: $text, prompt: Text(hint).foregroundColor(.primary.opacity(0.66)))
                #else
                TextField(hint, text: $text)
                #endif
            }
                .textFieldStyle(.plain).focused(focus)
                .submitLabel(.search)
                .onSubmit(of: [.text, .search], submit)
                .submitScope()
                .foregroundStyle(.primary)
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
    let showSource: Bool

    private var subtitle: String {
        guard showSource else { return ep.podcastTitle }
        let source = ep.isNeteaseMusic ? NSLocalizedString("网易云", comment: "") :
            ep.isOnlineMusic ? "Audius" : NSLocalizedString("本地", comment: "")
        return ep.podcastTitle.isEmpty ? source : source + " · " + ep.podcastTitle
    }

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
                Text(subtitle).font(.caption).lineLimit(1).foregroundStyle(.secondary)
            }
            Spacer()
            if ep.durationSec > 0 {
                Text(Fmt.clock(ep.durationSec * 1000)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
        }.padding(.vertical, 10).contentShape(Rectangle())
    }
}

struct MusicRecord: View {
    let size: CGFloat
    var label: Color = .accentColor
    var body: some View {
        let dark = Color(white: 0.09)
        let sheen = Color(white: 0.27)
        ZStack {
            Circle().fill(label.opacity(0.08))
            Circle().fill(AngularGradient(colors: [dark, sheen, dark, dark, sheen, dark, dark], center: .center))
                .padding(size * 0.065)
            ForEach(4...9, id: \.self) { i in
                Circle().stroke(Color.white.opacity(0.12)).padding(size * (0.44 - 0.0375 * CGFloat(i)))
            }
            Circle().fill(label).padding(size * 0.325)
            Circle().fill(dark).padding(size * 0.4625)
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// 持久化只保存曲目编号与显示信息。音频地址由已有来源按编号重新构造。
struct MusicCollection: Codable {
    struct Track: Codable {
        let title: String
        let artist: String
        let seconds: Int
        var artists: [MusicArtist]?
    }
    var lists: [String: [String]] = [:]
    private(set) var listIDs: [String: String]?
    var artists: [MusicArtist]?

    mutating func toggleArtist(_ artist: MusicArtist) {
        var next = artists ?? []
        if next.contains(where: { $0.id == artist.id }) { next.removeAll { $0.id == artist.id } }
        else { next.insert(artist, at: 0) }
        artists = next
    }

    mutating func reconcileIDs() {
        var ids: [String: String] = [:]
        for name in lists.keys where name != "*" {
            if let value = listIDs?[name], let uuid = UUID(uuidString: value), !ids.values.contains(uuid.uuidString) {
                ids[name] = uuid.uuidString
            } else { ids[name] = UUID().uuidString }
        }
        listIDs = ids
    }
    mutating func rename(_ from: String, to name: String) -> Bool {
        guard from != "*", let songs = lists[from],
              PlaylistName(name, existing: Array(lists.keys)).canCreate else { return false }
        reconcileIDs()
        let id = listIDs?[from]
        lists[from] = nil
        lists[name] = songs
        listIDs?[from] = nil
        listIDs?[name] = id
        return true
    }
    func name(for route: NavRoute) -> String? {
        listIDs?.first { "playlist:" + $0.value == route.id }?.key
    }
    // 重试时只接受磁盘中原有的标识，不能用同名新歌单接管旧入口。
    mutating func recover(_ route: NavRoute, from saved: MusicCollection?) -> Bool {
        guard var saved, name(for: route) == nil else { return false }
        saved.reconcileIDs()
        guard saved.name(for: route) != nil else { return false }
        self = saved
        return true
    }
    var recent: [String] = []
    var online: [String: Track] = [:]

    init(legacy: [String: [String]] = [:]) {
        lists = legacy.mapValues { $0.map { "local-music:" + $0 } }
    }

    func recentOnline(netEase: Bool) -> [Episode] {
        let history = recent.lazy.compactMap(episode).filter { $0.isNeteaseMusic == netEase }
        return Array(history.prefix(3))
    }

    func episode(_ id: String) -> Episode? {
        guard let track = online[id] else { return nil }
        if id.hasPrefix("audius-track:") {
            return OnlineMusic.episode(OnlineSong(id: String(id.dropFirst("audius-track:".count)),
                title: track.title, artist: track.artist, seconds: track.seconds,
                artistId: track.artists?.first?.id.split(separator: ":").last.map(String.init)))
        }
        guard id.hasPrefix("netease-track:") else { return nil }
        let url = "netease://track/" + id.dropFirst("netease-track:".count)
        guard NeteaseSource.trackId(url) != nil else { return nil }
        return Episode(id: id, title: track.title, description: "", audioUrl: url, artworkUrl: "",
                       podcastTitle: track.artist, durationSec: track.seconds, artists: track.artists ?? [])
    }

    mutating func toggle(_ ep: Episode, _ name: String) {
        var members = lists[name] ?? []
        if members.contains(ep.id) { members.removeAll { $0 == ep.id } } else { members.append(ep.id) }
        lists[name] = members.isEmpty ? nil : members
        prune(ep)
    }

    mutating func assign(_ ep: Episode, to selected: Set<String>) {
        for name in Set(lists.keys).union(selected) where name != "*" && !name.isEmpty {
            var ids = lists[name] ?? []
            guard ids.contains(ep.id) != selected.contains(name) else { continue }
            if selected.contains(name) { ids.append(ep.id) } else { ids.removeAll { $0 == ep.id } }
            lists[name] = ids.isEmpty ? nil : ids
        }
        prune(ep)
    }

    mutating func record(_ ep: Episode) {
        guard ep.isMusic, recent.first != ep.id else { return }
        recent.removeAll { $0 == ep.id }
        recent.insert(ep.id, at: 0)
        recent = Array(recent.prefix(200))
        prune(ep)
    }

    mutating func forget(_ id: String) {
        recent.removeAll { $0 == id }
        lists = lists.mapValues { $0.filter { $0 != id } }.filter { !$0.value.isEmpty }
        online[id] = nil
    }

    mutating func clearHistory() {
        recent.removeAll()
        prune(nil)
    }

    private mutating func prune(_ ep: Episode?) {
        if let ep, ep.isOnlineMusic {
            online[ep.id] = Track(title: ep.title, artist: ep.podcastTitle, seconds: ep.durationSec, artists: ep.artists)
        }
        let keep = Set(recent + lists.values.flatMap { $0 })
        online = online.filter { keep.contains($0.key) }
    }
}

@MainActor
final class MusicShelf: ObservableObject {
    static let shared = MusicShelf()
    private static let file = "music_shelf_v1.json"
    @Published private(set) var data: MusicCollection
    @Published var failed = false
    private var readable = true
    private func update(_ edit: (inout MusicCollection) -> Void) {
        guard readable else { failed = true; return }
        var next = data
        edit(&next)
        if next.lists.keys != data.lists.keys {
            next.reconcileIDs()
            do { try AppSupport.persistShelf(Self.file, next) } catch { failed = true; return }
            let removed = Set((data.listIDs ?? [:]).values).subtracting((next.listIDs ?? [:]).values)
            NavigationStore.shared.removed(Set(removed.map { NavRoute("playlist:" + $0) }))
            NavigationStore.shared.objectWillChange.send()
        } else { AppSupport.save(Self.file, next, excludeFromBackup: true) }
        data = next
    }
    func retry(_ route: NavRoute) {
        guard !readable || (data.lists.isEmpty && data.recent.isEmpty && data.online.isEmpty) else { return }
        var recovered = data
        guard recovered.recover(route, from: AppSupport.load(Self.file, as: MusicCollection.self)) else { return }
        readable = true
        data = recovered
        NavigationStore.shared.objectWillChange.send()
    }
    func persistIDs() throws {
        guard readable else { throw NavigationStore.Problem.write }
        try AppSupport.persistShelf(Self.file, data)
    }
    func rename(_ old: String, to name: String) {
        update { if !$0.rename(old, to: name) { failed = true } }
    }
    private init() {
        let legacy = UserDefaults.standard.dictionary(forKey: "music_lists") as? [String: [String]] ?? [:]
        let saved = AppSupport.load(Self.file, as: MusicCollection.self)
        readable = saved != nil || !FileManager.default.fileExists(atPath: AppSupport.dir.appendingPathComponent(Self.file).path)
        var initial = saved ?? MusicCollection(legacy: readable ? legacy : [:])
        initial.reconcileIDs()
        data = initial
    }
    func toggle(_ ep: Episode, _ list: String = "*") { update { $0.toggle(ep, list) } }
    func follow(_ artist: MusicArtist) { update { $0.toggleArtist(artist) } }
    func assign(_ ep: Episode, to selected: Set<String>) { update { $0.assign(ep, to: selected) } }
    func record(_ ep: Episode) {
        if ep.isMusic && data.recent.first != ep.id { update { $0.record(ep) } }
    }
    func forget(_ id: String) { update { $0.forget(id) } }
    func clearHistory() { update { $0.clearHistory() } }
}

struct MusicHeart: View {
    @ObservedObject private var shelf = MusicShelf.shared
    let ep: Episode
    var body: some View {
        let liked = shelf.data.lists["*"]?.contains(ep.id) == true
        Button { shelf.toggle(ep) } label: {
            Image(systemName: liked ? "heart.fill" : "heart")
                .foregroundStyle(liked ? Color.accentColor : Color.secondary)
                .frame(width: 38, height: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(liked ? Text("取消收藏歌曲") : Text("收藏"))
    }
}

/// 按扩展字素簇计数，保留原输入，只有保存的名称去掉首尾空白。
struct PlaylistName {
    static let limit = 80
    let name: String
    let count: Int
    let duplicate: Bool
    var remaining: Int { Self.limit - count }
    var canCreate: Bool { remaining >= 0 && !name.isEmpty && name != "*" && !duplicate }

    init(_ draft: String, existing: [String]) {
        name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        count = draft.count
        duplicate = count <= Self.limit && existing.contains(name)
    }
}

private struct PlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var shelf = MusicShelf.shared
    let ep: Episode
    let remove: (() -> Void)?
    private let names: [String]
    private let original: Set<String>
    @State private var chosen: Set<String>
    @State private var creating: Bool
    @State private var draft = ""
    @FocusState private var focused: Bool

    init(ep: Episode, remove: (() -> Void)?) {
        self.ep = ep
        self.remove = remove
        let lists = MusicShelf.shared.data.lists
        let keys = lists.keys.filter { $0 != "*" }.sorted()
        names = keys
        let selected = Set(keys.filter { lists[$0]?.contains(ep.id) == true })
        original = selected
        _chosen = State(initialValue: selected)
        _creating = State(initialValue: keys.isEmpty && ep.artists.isEmpty)
    }

    private var input: PlaylistName { PlaylistName(draft, existing: names) }
    private var name: String { input.name }

    @ViewBuilder
    private var nameFeedback: some View {
        let value = input
        if value.remaining <= 10 {
            HStack {
                if value.remaining < 0 {
                    Text("请再减少 \(0 - value.remaining) 个字符").foregroundStyle(.red)
                }
                Spacer()
                Text(verbatim: "\(value.count) / \(PlaylistName.limit)")
                    .monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityIdentifier("playlist.count")
            }.font(.footnote)
        }
        if value.remaining >= 0 {
            if value.name.isEmpty {
                Text("请输入歌单名").font(.footnote).foregroundStyle(.secondary)
            } else if value.name == "*" {
                Text("请换一个歌单名").font(.footnote).foregroundStyle(.red)
            } else if value.duplicate {
                Button {
                    chosen.insert(value.name)
                    draft = ""
                    creating = false
                } label: {
                    Label("歌单已存在，选用此歌单", systemImage: "checkmark.circle")
                        .font(.subheadline).frame(minHeight: 44)
                }.buttonStyle(.borderless)
            }
        }
    }

    #if os(iOS)
    private var primaryLabel: LocalizedStringKey { creating ? "创建并添加" : "完成" }
    private var canSave: Bool {
        creating ? input.canCreate : !ep.artists.isEmpty || original != chosen
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("歌单名").font(.subheadline.weight(.medium))
            HStack(spacing: 4) {
                TextField("例如，清晨散步", text: $draft)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 46)
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(focused ? Color.accentColor : Color.secondary, lineWidth: focused ? 2 : 1))
                    .accessibilityLabel(Text("歌单名"))
                    .accessibilityIdentifier("playlist.name")
                    .task { focused = true }
                if !names.isEmpty || !ep.artists.isEmpty {
                    Button { draft = ""; creating = false } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(Text("取消新建"))
                }
            }
            nameFeedback
        }
    }
    #else
    private var primaryLabel: LocalizedStringKey { "完成" }
    private var canSave: Bool { input.canCreate || (name.isEmpty && input.remaining >= 0 && (original != chosen || !ep.artists.isEmpty && !creating)) }
    #endif

    private var newPlaylist: some View {
        VStack(alignment: .leading, spacing: 6) {
            if creating {
                #if os(iOS)
                nameField
                #else
                HStack {
                    TextField("新建歌单", text: $draft).focused($focused)
                        .textFieldStyle(.roundedBorder)
                    if !names.isEmpty || !ep.artists.isEmpty {
                        Button { draft = ""; creating = false } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }.buttonStyle(.plain).accessibilityLabel(Text("取消"))
                    }
                }.frame(minHeight: 44)
                nameFeedback
                #endif
            } else {
                Button { creating = true; focused = true } label: {
                    Label("新建歌单", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(Color.accentColor)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(LocalizedStringKey(ep.artists.isEmpty ? "添加到歌单" : "歌手与歌单")).font(.title2.bold())
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary)
                }.buttonStyle(.plain).accessibilityLabel(Text("取消")).keyboardShortcut(.cancelAction)
            }
            Text(verbatim: ep.title).lineLimit(1).foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if !ep.artists.isEmpty { ArtistActions(artists: ep.artists) }
                    newPlaylist
                    ForEach(names, id: \.self) { key in
                        Button {
                            if !chosen.insert(key).inserted { chosen.remove(key) }
                            if input.duplicate && name == key { draft = ""; creating = false }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "music.note.list").foregroundStyle(.secondary)
                                Text(verbatim: key).lineLimit(2).multilineTextAlignment(.leading)
                                Spacer()
                                Text(verbatim: String(shelf.data.lists[key]?.count ?? 0)).foregroundStyle(.secondary)
                                Image(systemName: chosen.contains(key) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3).foregroundStyle(chosen.contains(key) ? Color.accentColor : Color.secondary)
                            }.frame(minHeight: 50).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(chosen.contains(key) ? .isSelected : [])
                    }
                    if let remove {
                        Button("移除歌曲", role: .destructive) { dismiss(); remove() }
                            .buttonStyle(.borderless).padding(.vertical, 12)
                    }
                }
            }
            Button {
                guard canSave else { return }
                if !name.isEmpty || chosen != original {
                    shelf.assign(ep, to: name.isEmpty ? chosen : chosen.union([name]))
                }
                dismiss()
            } label: {
                Text(primaryLabel).frame(maxWidth: .infinity, minHeight: 30)
            }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                .disabled(!canSave)
                .accessibilityIdentifier("playlist.save")
        }.padding(20)
        #if os(macOS)
        .frame(width: 410, height: 420)
        .neutralInitialFocus()
        #else
        .presentationDetents(creating ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        #endif
    }
}

struct MusicTrackRow: View {
    @EnvironmentObject var player: PlayerController
    let index: Int
    let items: [Episode]
    var showSource = false
    var remove: (() -> Void)?
    @State private var adding = false
    @State private var pendingRemoval = false

    var body: some View {
        let ep = items[index]
        HStack(spacing: 0) {
            Button { player.playOrToggle(ep, queue: items, tag: "music") } label: {
                MusicRow(index: index, ep: ep, showSource: showSource)
            }.buttonStyle(.plain)
            MusicHeart(ep: ep)
            Button { adding = true } label: {
                Image(systemName: "ellipsis").rotationEffect(.degrees(90)).frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(Text(LocalizedStringKey(ep.artists.isEmpty ? "添加到歌单" : "歌手与歌单")))
        }
        .sheet(isPresented: $adding, onDismiss: {
            if pendingRemoval { pendingRemoval = false; remove?() }
        }) {
            PlaylistSheet(ep: ep, remove: remove == nil ? nil : { pendingRemoval = true })
        }
    }
}

struct MusicTrackList: View {
    let items: [Episode]
    var remove: ((Episode) -> Void)?
    var body: some View {
        ModuleScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, ep in
                    MusicTrackRow(index: index, items: items, showSource: remove == nil, remove: remove.map { action in { action(ep) } })
                        #if os(macOS)
                        .libraryRow(ep.id)
                        #endif
                }
            }.padding(.bottom, 90)
        }
        #if os(macOS)
        .libraryList(remove == nil ? .myMusic : .localMusic)
        #endif
    }
}

private struct QueueCurrentFrame: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() { value = next }
    }
}

struct MusicQueueSheet: View {
    @EnvironmentObject var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @State private var located = false
    @State private var visible = false

    var body: some View {
        let items = player.musicQueue
        let current = items.firstIndex { $0.id == player.current?.id }
        ScrollViewReader { proxy in
            VStack {
                HStack {
                    Text("播放列表").font(.headline)
                    Spacer()
                    if let current, !visible {
                        Button {
                            withAnimation { proxy.scrollTo(current, anchor: .center) }
                        } label: {
                            Label("正在播放", systemImage: "scope")
                        }
                    }
                    Button("完成") { dismiss() }
                }.padding(.vertical, 10)
                GeometryReader { viewport in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(items.indices, id: \.self) { index in
                                MusicTrackRow(index: index, items: items, showSource: true)
                                    .background {
                                        if index == current {
                                            GeometryReader { row in
                                                Color.clear.preference(key: QueueCurrentFrame.self,
                                                    value: row.frame(in: .named("queue-viewport")))
                                            }
                                        }
                                    }
                            }
                        }
                    }
                    .coordinateSpace(name: "queue-viewport")
                    .onPreferenceChange(QueueCurrentFrame.self) { frame in
                        visible = frame.map { $0.maxY > 0 && $0.minY < viewport.size.height } ?? false
                    }
                    .onAppear {
                        // 只在打开时定位。切歌、浏览队列或从歌单编辑返回都不抢滚动位置。
                        guard !located else { return }
                        located = true
                        if let current { proxy.scrollTo(current, anchor: .center) }
                    }
                }
            }
        }.padding()
        #if os(macOS)
        .frame(width: 480, height: 540)
        .neutralInitialFocus()
        #endif
    }
}

private struct MyMusic: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @ObservedObject private var shelf = MusicShelf.shared
    let local: [Episode]
    #if os(macOS)
    @Environment(\.libraryReading) private var reading
    #endif
    @State private var renaming = false
    @State private var newName = ""
    @State private var filter = "*"
    @State private var clear = false

    private var options: [String] { ["*", "queue", "history"] + shelf.data.lists.keys.sorted().filter { $0 != "*" }.map { "list/" + $0 } }
    private var selected: String { options.contains(filter) ? filter : "*" }

    private var songs: [Episode] {
        if selected == "queue" { return player.musicQueue }
        let ids = selected == "history" ? shelf.data.recent :
            shelf.data.lists[selected == "*" ? "*" : String(selected.dropFirst(5))] ?? []
        let files = Dictionary(uniqueKeysWithValues: local.map { ($0.id, $0) })
        return ids.compactMap { files[$0] ?? shelf.data.episode($0) }
    }

    @ViewBuilder private func label(_ key: String) -> some View {
        switch key {
        case "*": Text("收藏")
        case "queue": Text("播放列表")
        case "history": Text("播放历史")
        default: Text(verbatim: String(key.dropFirst(5))).lineLimit(1).frame(maxWidth: 180)
        }
    }

    var body: some View {
        let items = songs
        VStack(spacing: 12) {
            CloudLibraryLink(auth: env.neteaseAuth)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(options, id: \.self) { key in
                        Button { filter = key } label: {
                            label(key).padding(.horizontal, 14).padding(.vertical, 8)
                                .foregroundStyle(key == selected ? Color.accentColor : Color.primary)
                                .background((key == selected ? Color.accentColor : Color.secondary).opacity(0.12), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }
            }.fixedSize(horizontal: false, vertical: true)
            if selected.hasPrefix("list/"), let id = shelf.data.listIDs?[String(selected.dropFirst(5))] {
                HStack {
                    Text(verbatim: String(selected.dropFirst(5))).lineLimit(1)
                    Spacer()
                    NavigationPin(route: NavRoute("playlist:" + id)) {
                        newName = String(selected.dropFirst(5))
                        renaming = true
                    }
                }
                .alert("重命名", isPresented: $renaming) {
                    TextField("歌单", text: $newName)
                    let value = PlaylistName(newName, existing: Array(shelf.data.lists.keys))
                    Button("重命名") {
                        shelf.rename(String(selected.dropFirst(5)), to: value.name)
                        if !shelf.failed { filter = "list/" + value.name }
                    }.disabled(!value.canCreate)
                    Button("取消", role: .cancel) {}
                }
                .alert("布局未保存", isPresented: $shelf.failed) { Button("取消", role: .cancel) {} }
            }
            if selected == "history" && !items.isEmpty {
                Button("清空播放历史") { clear = true }.frame(maxWidth: .infinity, alignment: .trailing)
            }
            if items.isEmpty {
                Group {
                    switch selected {
                    case "*": Text("点歌曲旁的爱心，在这里收藏歌曲。")
                    case "queue": Text("播放歌曲后，这里会显示当前列表。")
                    case "history": Text("还没有播放记录")
                    default: Text("没有匹配的歌曲")
                    }
                }.foregroundStyle(.secondary).padding(.top, 24)
                Spacer()
            } else { MusicTrackList(items: items).id(selected) }
        }
        #if os(macOS)
        .onAppear { if let reading { filter = reading.musicFilter } }
        .onChange(of: filter) { value in reading?.musicFilter = value }
        #endif
        .alert("清空音乐播放历史？", isPresented: $clear) {
            Button("清空播放历史", role: .destructive) { shelf.clearHistory() }
            Button("取消", role: .cancel) {}
        }
    }
}

private struct ArtistActions: View {
    let artists: [MusicArtist]
    @ObservedObject private var shelf = MusicShelf.shared

    var body: some View {
        ForEach(artists) { artist in
            let following = shelf.data.artists?.contains { $0.id == artist.id } == true
            Button { shelf.follow(artist) } label: {
                HStack {
                    Text(verbatim: artist.name).lineLimit(2)
                    Spacer()
                    Label(LocalizedStringKey(following ? "取消关注" : "关注歌手"),
                          systemImage: following ? "checkmark" : "plus").foregroundStyle(Color.accentColor)
                }.frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        Text("仅在本机关注，不影响平台账号。").font(.caption).foregroundStyle(.secondary)
        Divider().padding(.vertical, 12)
    }
}

struct FollowedArtists: View {
    let netEase: Bool
    let select: (MusicArtist) -> Void
    @ObservedObject private var shelf = MusicShelf.shared

    var body: some View {
        let artists = (shelf.data.artists ?? []).filter { $0.id.hasPrefix(netEase ? "netease:" : "audius:") }
        if !artists.isEmpty {
            Text("关注的歌手").font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(artists) { artist in
                        HStack(spacing: 0) {
                            Button { select(artist) } label: {
                                Text(verbatim: artist.name).lineLimit(1).padding(.leading, 16).frame(minHeight: 44)
                            }
                            Menu {
                                Button("取消关注", role: .destructive) { shelf.follow(artist) }
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 44, height: 44)
                            }.menuIndicator(.hidden).fixedSize().accessibilityLabel(Text("取消关注"))
                        }.buttonStyle(.plain).background(Color.accentColor.opacity(0.10), in: Capsule())
                    }
                }
            }
        }
    }
}
