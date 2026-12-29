import Combine
import CoreImage
import Foundation
import SwiftUI

struct OnlineSong: Identifiable {
    let id: String
    let title: String
    let artist: String
    let seconds: Int
    var artistId: String?
}

enum OnlineMusic {
    struct NetEaseLink: Identifiable {
        let song: Bool
        let number: String
        let title: String?
        var id: String { "https://music.163.com/\(song ? "song" : "playlist")?id=\(number)" }
        var publicURL: URL { URL(string: id)! }
    }

    static func netEaseLinks(_ input: String) -> [NetEaseLink] {
        guard input.utf16.count <= 8192 else { return [] }
        var start = input.startIndex
        var seen = Set<String>()
        var links: [NetEaseLink] = []
        for token in input.matches(of: #/(?:^|[\s：])(https?://[^\s]+)/#) {
            let prefix = input[start..<token.range.lowerBound]
            start = token.range.upperBound
            guard let match = token.1.wholeMatch(of: #/https?://(?:y\.)?music\.163\.com/(?:\#/|m/)?(song|playlist)\?([^\s#]+)/#) else { continue }
            let ids = match.2.split(separator: "&").filter { $0.hasPrefix("id=") }
            guard ids.count == 1, let number = ids.first?.dropFirst(3),
                  number.wholeMatch(of: #/[1-9][0-9]{0,18}/#) != nil else { continue }
            let title = prefix.matches(of: #/《([^《》\r\n]{1,96})》/#).last.map { String($0.1) }
            let link = NetEaseLink(song: match.1 == "song", number: String(number), title: title)
            if seen.insert(link.id).inserted { links.append(link) }
        }
        return links
    }

    static func playerURL(_ id: String) -> URL? {
        guard id.wholeMatch(of: #/[a-zA-Z0-9]{1,32}/#) != nil else { return nil }
        return URL(string: "https://api.audius.co/v1/tracks/\(id)/stream")
    }

    static func episode(_ song: OnlineSong) -> Episode? {
        guard let url = playerURL(song.id) else { return nil }
        return Episode(id: "audius-track:" + song.id, title: song.title, description: "",
                       audioUrl: url.absoluteString, artworkUrl: "", podcastTitle: song.artist,
                       durationSec: song.seconds, artists: [MusicArtist(provider: "audius", number: song.artistId ?? "", name: song.artist)].compactMap { $0 })
    }

    private struct Response: Decodable {
        struct Track: Decodable {
            struct Access: Decodable { let stream: Bool? }
            struct Artist: Decodable { let id, name: String? }
            let id, title, genre: String?
            let user: Artist?
            let duration: Int?
            let is_available, is_unlisted, is_streamable, is_stream_gated: Bool?
            let access: Access?
            let access_authorities, allowed_api_keys: [String]?
        }
        let data: [Track]
    }

    static let genres = ["Electronic", "Hip-Hop/Rap", "Jazz", "Pop", "R&B/Soul", "Rock", "Classical", "Lo-Fi", "Ambient", "Folk", "Reggae", "Alternative", "Latin", "Blues", "World", "Country", "Metal", "Punk", "Soundtrack", "House", "Techno", "Deep House", "Trap", "Dubstep"]

    static func parse(_ data: Data, genre: String? = nil) throws -> [OnlineSong] {
        let rows = try JSONDecoder().decode(Response.self, from: data).data
        var seen = Set<String>()
        return rows.compactMap { row in
            guard genre == nil || row.genre == genre, row.is_available == true, row.is_unlisted == false, row.is_streamable == true,
                  row.access_authorities?.isEmpty != false, row.allowed_api_keys?.isEmpty != false,
                  row.is_stream_gated == false, row.access?.stream == true,
                  let id = row.id, playerURL(id) != nil,
                  let title = row.title?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !title.isEmpty, seen.insert(id).inserted else { return nil }
            return OnlineSong(id: id, title: title, artist: row.user?.name ?? "", seconds: max(0, row.duration ?? 0), artistId: row.user?.id)
        }
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    }

    static func search(_ term: String) async throws -> [OnlineSong] {
        try await fetch(term, genre: nil)
    }

    static func trending(_ genre: String?) async throws -> [OnlineSong] {
        if let genre, !genres.contains(genre) { throw URLError(.badURL) }
        return try await fetch(nil, genre: genre)
    }

    private static func fetch(_ term: String?, genre: String?) async throws -> [OnlineSong] {
        // 长响应中途断开时仅缩小结果集重试一次，取消或服务端限流不重试。
        do { return try await request(term, genre: genre, limit: 20) }
        catch let error as URLError where error.code == .networkConnectionLost {
            try Task.checkCancellation()
            return try await request(term, genre: genre, limit: 8)
        }
    }

    private static func request(_ term: String?, genre: String?, limit: Int) async throws -> [OnlineSong] {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "api.audius.co"
        parts.path = term == nil ? "/v1/tracks/trending" : "/v1/tracks/search"
        parts.queryItems = [URLQueryItem(name: term == nil ? "time" : "query", value: term ?? "week"),
                            URLQueryItem(name: "limit", value: String(limit))]
        if let genre { parts.queryItems?.append(URLQueryItem(name: "genre", value: genre)) }
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = parts.url else { throw URLError(.badURL) }
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: URLRequest(url: url, timeoutInterval: 15), delegate: NoRedirect())
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 4 * 1024 * 1024 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        try Task.checkCancellation()
        return try parse(data, genre: genre)
    }
}

private struct MusicSearchState {
    var query = ""
    var artist: MusicArtist?

    var items: [Episode] = []
    var anchor: String?
    var busy = false
    var message: String?
    var task: Task<Void, Never>?

    mutating func edit(_ text: String) {
        task?.cancel()
        self = MusicSearchState(query: text)
    }
}

private struct GenreCover: View {
    let index: Int
    let title: String
    let symbol: String
    private static let palette: [(Int, Int)] = [
        (0x983551, 0xD36951),
        (0x125E54, 0x469267),
        (0x314484, 0x527CB6),
        (0x67417B, 0xB36992),
        (0x663367, 0x9160AE),
        (0x973927, 0xCD7130),
        (0x235366, 0x438D99),
        (0x98386D, 0xE0738A)
    ]

    private func color(_ rgb: Int) -> Color {
        Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    var body: some View {
        let (start, end) = Self.palette[index % Self.palette.count]
        HStack(spacing: 4) {
            Text(verbatim: title).font(.headline).lineLimit(2).minimumScaleFactor(0.78).padding(.leading, 14)
            Spacer(minLength: 0)
            Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .frame(width: 36, height: 36)
                .background(.white.opacity(0.16), in: Circle())
                .background {
                    ZStack {
                        ForEach(0..<7) { i in
                            let diameter = CGFloat(40 + 12 * i)
                            Circle().stroke(.white.opacity(0.13)).frame(width: diameter, height: diameter)
                        }
                    }
                }.padding(.trailing, 10).accessibilityHidden(true)
        }
        .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 80)
        .background(LinearGradient(colors: [color(start), color(end)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
    }
}

private struct MusicTabBounds: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}

// 只有下划线订阅逐帧位移，歌曲列表不随手势重建。
private final class MusicScroll: ObservableObject {
    @Published var page: CGFloat = 0
}

private struct MusicUnderline: View {
    @ObservedObject var scroll: MusicScroll
    let bounds: [Int: Anchor<CGRect>]
    var body: some View {
        GeometryReader { proxy in
            let page = min(2, max(0, scroll.page))
            let index = min(1, Int(page))
            if let left = bounds[index], let right = bounds[index + 1] {
                let a = proxy[left].midX
                let b = proxy[right].midX
                Capsule().fill(Color.accentColor).frame(width: 28, height: 3)
                    .position(x: a + (b - a) * (page - CGFloat(index)), y: proxy.size.height - 2)
            }
        }.allowsHitTesting(false)
    }
}

struct MusicPages<Local: View, Mine: View>: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @ViewBuilder let local: () -> Local
    @ViewBuilder let mine: () -> Mine
    #if os(macOS)
    @Environment(\.libraryReading) private var reading
    #endif
    @State private var selected = NavigationStore.shared.musicPage()
    @State private var activeScene = NavigationStore.shared.value.activeScene
    @ObservedObject private var navStore = NavigationStore.shared
    @StateObject private var scroll = MusicScroll()
    @GestureState private var translation: CGFloat = 0
    @State private var netEase = true
    @State private var audius = MusicSearchState()
    @State private var cloud = MusicSearchState()
    @State private var login = false
    @FocusState private var editing: Bool

    private var page: Binding<MusicSearchState> { netEase ? $cloud : $audius }
    private var source: String { netEase ? NSLocalizedString("网易云", comment: "") : "Audius" }

    private func submit(_ input: String, artist: MusicArtist? = nil) {
        let term = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        editing = false
        let link = artist == nil && term.contains("://")
        if link && !netEase {
            audius.edit("")
            netEase = true
        }
        // 绑定提交时的来源。切换菜单后，旧请求只能写回原来的列表。
        let target = page
        let useCloud = netEase
        target.wrappedValue.edit(term)
        target.wrappedValue.artist = artist
        let links = link ? OnlineMusic.netEaseLinks(term) : []
        if link && links.isEmpty {
            target.wrappedValue.message = NSLocalizedString("请粘贴 music.163.com 的单曲或歌单完整链接，不支持短链。", comment: "")
            return
        }
        target.wrappedValue.busy = true
        target.wrappedValue.task = Task { @MainActor in
            defer { if !Task.isCancelled { target.wrappedValue.busy = false } }
            do {
                let found: [Episode]
                if useCloud {
                    var songs: [NeteaseSong] = []
                    if link {
                        for item in links {
                            try Task.checkCancellation()
                            if item.song {
                                if let song = try await env.netease.song(item.number) { songs.append(song) }
                            } else { songs += try await env.netease.playlist(item.number) }
                        }
                    } else { songs = try await env.netease.search(term) }
                    var seen = Set<String>()
                    found = songs.filter { seen.insert($0.id).inserted }.map(env.netease.episode)
                } else {
                    found = try await OnlineMusic.search(term).compactMap(OnlineMusic.episode)
                }
                guard !Task.isCancelled else { return }
                let tracks = artist.map { credit in found.filter { song in song.artists.contains { $0.id == credit.id } } } ?? found
                target.wrappedValue.items = tracks
                if tracks.isEmpty { target.wrappedValue.message = NSLocalizedString("没有匹配的歌曲", comment: "") }
            } catch {
                if !Task.isCancelled { target.wrappedValue.message = NSLocalizedString("连接失败，请稍后重试", comment: "") }
            }
        }
    }

    private func tab(_ title: LocalizedStringKey, _ value: Int) -> some View {
        Button {
            editing = false
            withAnimation(abs(selected - value) == 1 ? .easeOut(duration: 0.16) : nil) { selected = value }
        } label: {
            Text(title).font(.headline).foregroundStyle(selected == value ? Color.accentColor : Color.secondary)
                .frame(minHeight: 44)
                .anchorPreference(key: MusicTabBounds.self, value: .bounds) { [value: $0] }
        }.buttonStyle(.plain).accessibilityAddTraits(selected == value ? .isSelected : [])
    }

    private var tabs: some View {
        HStack(spacing: 12) {
            tab("在线", 0)
            tab("本地", 1)
            tab("我的音乐", 2)
            Spacer(minLength: 0)
            if selected == 0 {
                Menu {
                    Picker("音乐来源", selection: $netEase) {
                        Text("网易云").tag(true)
                        Text(verbatim: "Audius").tag(false)
                    }.pickerStyle(.inline)
                } label: {
                    HStack(spacing: 4) {
                        Text(verbatim: source)
                        Image(systemName: "chevron.down").font(.caption)
                    }.frame(minHeight: 44)
                }.menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize()
                    .accessibilityLabel(Text("音乐来源")).accessibilityValue(Text(verbatim: source))
            }
        }.lineLimit(1).minimumScaleFactor(0.75)
            .overlayPreferenceValue(MusicTabBounds.self) { MusicUnderline(scroll: scroll, bounds: $0) }
    }

    private var explore: some View {
        MusicHome(auth: env.neteaseAuth, netEase: netEase, active: selected == 0,
                  selectArtist: { submit($0.name, artist: $0) }, open: { editing = false })
            .id(netEase)
    }

    private func results(_ state: MusicSearchState) -> some View {
        VStack(spacing: 8) {
            Group {
                if state.query.contains("://") {
                    Text("链接解析结果")
                } else {
                    Text("“\(state.query)”的搜索结果")
                }
            }
            .font(.subheadline.weight(.semibold))
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("music.results.title")
            if state.busy { ProgressView() }
            if let message = state.message {
                Text(message).foregroundStyle(.secondary)
                if message == NSLocalizedString("连接失败，请稍后重试", comment: "") {
                    Button("重试") { submit(state.query, artist: state.artist) }
                }
            }
            let rows = LazyVStack(spacing: 0) {
                ForEach(Array(state.items.enumerated()), id: \.element.id) { index, _ in
                    MusicTrackRow(index: index, items: state.items)
                }
            }
            if #available(macOS 14, iOS 17, *) {
                ScrollView { rows.scrollTargetLayout().padding(.bottom, 90) }
                    .scrollPosition(id: page.anchor, anchor: .top)
            } else {
                ScrollView { rows.padding(.bottom, 90) }
            }
        }
    }

    private var onlinePage: some View {
        VStack(spacing: 12) {
            let target = page
            let state = target.wrappedValue
            HStack(spacing: 10) {
                MusicSearchField(text: Binding(get: { target.wrappedValue.query }, set: { text in
                    // 收起键盘时 TextField 会回写相同内容，不能把刚提交的请求当成旧结果取消。
                    guard text != target.wrappedValue.query else { return }
                    if !editing && text.trimmingCharacters(in: .whitespacesAndNewlines) == target.wrappedValue.query {
                        return
                    }
                    target.wrappedValue.edit(text)
                }), hint: netEase ? "搜索曲名、歌手或粘贴链接" : "搜索曲名或歌手", focus: $editing) {
                    submit(target.wrappedValue.query)
                }
                if netEase { MusicAccount(auth: env.neteaseAuth, login: $login) }
            }
            if state.items.isEmpty && !state.busy && state.message == nil {
                explore
            } else {
                results(state).id(netEase)
            }
        }
    }

    @ViewBuilder
    private func musicPageContent<Content: View>(_ index: Int, _ content: Content) -> some View {
        #if os(macOS)
        content.pagerFocus(active: selected == index)
        #else
        content
        #endif
    }

    @ViewBuilder
    private var pages: some View {
        if #available(macOS 14, iOS 17, *) {
            let pager = ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    musicPageContent(0, onlinePage).containerRelativeFrame(.horizontal).id(0)
                    musicPageContent(1, local()).containerRelativeFrame(.horizontal).id(1)
                    musicPageContent(2, mine()).containerRelativeFrame(.horizontal).id(2)
                }.scrollTargetLayout()
                    .onGeometryChange(for: CGFloat.self) { geo in
                        -geo.frame(in: .named("musicPages")).minX * 3 / max(1, geo.size.width)
                    } action: { scroll.page = $0 }
            }.coordinateSpace(name: "musicPages")
                #if os(macOS)
                // 鼠标模式下 .hidden 仍可能常驻横向滚动条，分页以标题下划线指示位置。
                .scrollIndicators(.never, axes: .horizontal)
                #else
                .scrollIndicators(.hidden)
                #endif
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: Binding<Int?>(get: { selected }, set: { if let id = $0 { selected = id } }))
            #if os(macOS)
            // 某些鼠标/触控板横滚没有惯性结束事件，.paging 会停在半页。
            // 等实际位移停止再校正，点击或系统已对齐时不再触发第二次动画。
            ScrollViewReader { reader in
                pager.task {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    reader.scrollTo(selected, anchor: .center)
                }.onReceive(scroll.$page.debounce(for: .milliseconds(160), scheduler: RunLoop.main)) { page in
                    let target = min(2, max(0, page.rounded()))
                    // AppKit 偶尔仍把前一页报给 scrollPosition，标题和来源菜单都要以实际落点为准。
                    guard abs(page - target) > 0.001 || selected != Int(target) else { return }
                    withAnimation(.easeOut(duration: 0.16)) {
                        selected = Int(target)
                        reader.scrollTo(Int(target), anchor: .center)
                    }
                }
            }
            #else
            ScrollViewReader { reader in
                // 首次布局时 scrollPosition 可能已有目标值但没有产生位移。
                pager.task {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    reader.scrollTo(selected, anchor: .center)
                }
            }
            #endif
        } else {
            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let page = min(2, max(0, CGFloat(selected) - translation / width))
                HStack(spacing: 0) {
                    musicPageContent(0, onlinePage).frame(width: width)
                    musicPageContent(1, local()).frame(width: width)
                    musicPageContent(2, mine()).frame(width: width)
                }.offset(x: -width * page)
                    .frame(width: width, alignment: .leading).clipped().contentShape(Rectangle())
                    .onAppear { scroll.page = page }
                    .onChange(of: page) { scroll.page = $0 }
                    .simultaneousGesture(DragGesture(minimumDistance: 18)
                        .updating($translation) { gesture, delta, _ in
                            let t = gesture.translation
                            if abs(t.width) > abs(t.height) { delta = t.width }
                        }.onEnded { gesture in
                            let t = gesture.predictedEndTranslation
                            if abs(t.width) > max(width * 0.2, abs(t.height)) {
                                selected = max(0, min(2, selected + (t.width < 0 ? 1 : -1)))
                            }
                        })
            }
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            tabs
            pages
        }
        #if os(macOS)
        .onAppear {
            guard let reading else { return }
            if let previous = reading.musicPage { selected = previous }
            netEase = reading.netEase
        }
        .onChange(of: selected) { reading?.musicPage = $0 }
        .onChange(of: netEase) { reading?.netEase = $0 }
        #endif
        .onAppear { navStore.remember(selected, scene: activeScene) }
        .onChange(of: selected) { navStore.remember($0, scene: activeScene) }
        .onChange(of: navStore.value.activeScene) { scene in
            activeScene = scene
            selected = navStore.musicPage()
        }
        .task(id: selected) { editing = false }
        .sheet(isPresented: $login) { NeteaseLoginView().environmentObject(env) }
        .onDisappear {
            audius.task?.cancel()
            cloud.task?.cancel()
        }
    }
}

private struct MusicHome: View {
    @EnvironmentObject private var env: AppEnvironment
    @ObservedObject private var shelf = MusicShelf.shared
    @ObservedObject var auth: NeteaseAuthStore
    let netEase: Bool
    let active: Bool
    let selectArtist: (MusicArtist) -> Void
    let open: () -> Void
    @State private var destination: MusicDestination?
    @State private var categories: [NeteaseSource.Category]?
    @State private var group: String?
    @State private var failedTags = false
    @State private var retryTags = 0

    private var visible: Bool {
        #if os(macOS)
        return active && columnActive
        #else
        return active
        #endif
    }
    @State private var preview: [Episode]?
    @State private var previewSession: Date?
    @State private var failedSession: Date?
    @State private var expanded: Bool?
    #if os(macOS)
    @Environment(\.columnActive) private var columnActive
    #endif

    private var session: Date? {
        #if os(macOS)
        guard columnActive else { return nil }
        #endif
        return active && netEase ? auth.auth?.savedAt : nil
    }

    @ViewBuilder private func section(_ title: LocalizedStringKey, _ songs: [Episode]) -> some View {
        if !songs.isEmpty {
            Text(title).font(.headline)
            VStack(spacing: 0) {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, _ in
                    MusicTrackRow(index: index, items: songs)
                }
            }
        }
    }

    var body: some View {
        let cloud = auth.auth?.savedAt == previewSession && netEase ? preview ?? [] : []
        let (recent, likes) = shelf.data.home(netEase: netEase, preview: cloud)
        let followed = (shelf.data.artists ?? []).contains { $0.id.hasPrefix(netEase ? "netease:" : "audius:") }
        let personal = !recent.isEmpty || !likes.isEmpty || followed
        let waiting = session != nil && previewSession != session && failedSession != session && !personal
        let show = expanded ?? (!personal && !waiting)
        Group {
            if let destination {
                MusicDiscovery(root: destination, active: visible) { self.destination = nil }
                    .id(auth.auth?.savedAt)
            } else {
                homeSections(recent, likes, show, waiting)
            }
        }
        .onChange(of: auth.auth?.savedAt) { _ in expanded = nil; destination = nil }
        .task(id: session) { await loadPreview() }
    }

    private func choose(_ next: MusicDestination) {
        open()
        destination = next
    }

    private func homeSections(_ recent: [Episode], _ likes: [Episode], _ show: Bool, _ waiting: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if netEase {
                        card(.daily, 0, "calendar")
                        card(.lists, 1, "music.note.list")
                    } else { card(.week(nil), 2, "chart.bar.fill") }
                }
                if waiting { ProgressView().controlSize(.small).frame(maxWidth: .infinity) }
                section("最近听过", recent)
                section("收藏精选", likes)
                FollowedArtists(netEase: netEase, select: selectArtist)
                Button { expanded = !show } label: {
                    HStack {
                        Text(netEase ? LocalizedStringKey("歌单分类") : LocalizedStringKey("按风格探索")).font(.headline)
                        Spacer()
                        Image(systemName: show ? "chevron.up" : "chevron.down").foregroundStyle(.secondary)
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if show && netEase {
                    categoryPicker.task(id: visible ? retryTags : nil) {
                        guard visible, categories == nil else { return }
                        failedTags = false
                        do {
                            let items = try await env.netease.categories()
                            try Task.checkCancellation()
                            categories = items
                        } catch { if !Task.isCancelled { failedTags = true } }
                    }
                } else if show {
                    MusicGenreGrid(tags: OnlineMusic.genres) { choose(.week($0)) }
                }
                if netEase && auth.auth == nil {
                    Text("登录后可查看收藏和歌单，播放范围由网易云决定。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.top, 8).padding(.bottom, 90)
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let categories, !categories.isEmpty {
                let current = categories.first { $0.id == (group ?? "风格") } ?? categories.first
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(categories) { item in
                            Button { group = item.id } label: {
                                Text(verbatim: item.id).padding(.horizontal, 14).padding(.vertical, 9)
                                    .foregroundStyle(current?.id == item.id ? Color.accentColor : Color.primary)
                                    .background((current?.id == item.id ? Color.accentColor : Color.secondary).opacity(0.12), in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }.fixedSize(horizontal: false, vertical: true)
                MusicGenreGrid(tags: current?.tags ?? []) { choose(.category($0)) }
            } else if failedTags {
                Text("连接失败，请稍后重试").foregroundStyle(.secondary)
                Button("重试") { retryTags += 1 }
            } else if categories != nil { Text("暂时没有可显示的内容") }
            else { ProgressView().frame(maxWidth: .infinity) }
        }
    }

    private func card(_ destination: MusicDestination, _ index: Int, _ symbol: String) -> some View {
        Button { choose(destination) } label: {
            GenreCover(index: index, title: destination.title, symbol: symbol)
        }.buttonStyle(.plain)
    }

    private func loadPreview() async {
        if auth.auth?.savedAt != previewSession { preview = nil; previewSession = nil }
        guard let session, preview == nil else { return }
        do {
            let lists = try await env.netease.collections(preview: true)
            try Task.checkCancellation()
            let tracks: [NeteaseSong]
            if let liked = lists.first(where: \.liked) {
                tracks = try await env.netease.playlist(liked.id, limit: 6)
            } else {
                tracks = []
            }
            try Task.checkCancellation()
            guard session == auth.auth?.savedAt else { return }
            preview = tracks.map(env.netease.episode)
            previewSession = session
        } catch {
            if !Task.isCancelled { failedSession = session }
        }
    }
}

private enum MusicDestination: Equatable {
    case daily, lists, category(String), week(String?)

    var title: String {
        switch self {
        case .daily: return NSLocalizedString("每日推荐", comment: "")
        case .lists: return NSLocalizedString("推荐歌单", comment: "")
        case .category(let tag): return tag
        case .week(let genre): return genre ?? NSLocalizedString("本周热门", comment: "")
        }
    }
}

private struct MusicGenreGrid: View {
    let tags: [String]
    let select: (String) -> Void
    private let icons = ["mic.fill", "leaf.fill", "waveform", "headphones",
                         "chart.bar.fill", "bolt.fill", "pianokeys", "music.note"]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 12)], spacing: 12) {
            ForEach(tags.indices, id: \.self) { index in
                Button { select(tags[index]) } label: {
                    GenreCover(index: index, title: tags[index], symbol: icons[index % icons.count])
                }.buttonStyle(.plain)
            }
        }
    }
}

/// 推荐与搜索互不写入。返回时复用已读的目录和歌单，离开当前来源即释放。
private struct MusicDiscovery: View {
    @EnvironmentObject private var env: AppEnvironment
    let root: MusicDestination
    let active: Bool
    let close: () -> Void
    @State private var lists: [NeteaseSource.Selection] = []
    @State private var selected: NeteaseSource.Selection?
    @State private var songs: [Episode] = []
    @State private var loading = true
    @State private var failed = false
    @State private var generation = 0

    private func refresh() {
        loading = true
        failed = false
        songs = []
        generation += 1
    }

    private func back() {
        if selected != nil { selected = nil }
        else { close(); return }
        refresh()
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: back) { Image(systemName: "chevron.left").frame(width: 40, height: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel(Text("返回"))
                Text(verbatim: selected?.title ?? root.title).font(.headline).lineLimit(1)
                Spacer()
            }
            if loading { ProgressView().frame(maxHeight: .infinity) }
            else if failed {
                Text("连接失败，请稍后重试").foregroundStyle(.secondary)
                Button("重试", action: refresh)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if selected == nil && !lists.isEmpty {
                            ForEach(lists) { list in playlistRow(list) }
                        } else if !songs.isEmpty {
                            if selected != nil && songs.count == 500 { Text("仅显示前 500 首").font(.caption) }
                            ForEach(songs.indices, id: \.self) { index in
                                MusicTrackRow(index: index, items: songs)
                            }
                        } else { Text("暂时没有可显示的内容").foregroundStyle(.secondary) }
                    }.padding(.bottom, 90)
                }
            }
            Spacer(minLength: 0)
        }
        .task(id: active ? generation : nil) {
            if active && loading { await load(generation) }
        }
    }

    private func playlistRow(_ list: NeteaseSource.Selection) -> some View {
        Button { selected = list; refresh() } label: {
            HStack(spacing: 12) {
                Artwork(url: list.cover, size: 60, corner: 10)
                Text(verbatim: list.title).lineLimit(2).multilineTextAlignment(.leading)
                Spacer()
                if list.count > 0 { Text(verbatim: String(list.count)).font(.caption).foregroundStyle(.secondary) }
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.padding(.vertical, 8).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    @MainActor private func load(_ request: Int) async {
        do {
            var tracks: [Episode] = []
            var choices = lists
            if let selected {
                tracks = try await env.netease.playlist(selected.id).map(env.netease.episode)
            } else {
                switch root {
                case .daily:
                    tracks = try await env.netease.daily().map(env.netease.episode)
                case .week(let genre):
                    tracks = try await OnlineMusic.trending(genre).compactMap(OnlineMusic.episode)
                case .category(let tag):
                    if choices.isEmpty { choices = try await env.netease.selections(tag) }
                case .lists:
                    if choices.isEmpty { choices = try await env.netease.selections(nil) }
                }
            }
            guard !Task.isCancelled, generation == request else { return }
            songs = tracks
            lists = choices
        } catch {
            guard !Task.isCancelled, generation == request else { return }
            failed = true
        }
        loading = false
    }
}

private struct MusicAccount: View {
    @ObservedObject var auth: NeteaseAuthStore
    @Binding var login: Bool

    var body: some View {
        if let account = auth.auth {
            Menu {
                if !account.nickname.isEmpty { Text(account.nickname) }
                Button("退出网易云", role: .destructive) { auth.clear() }
            } label: {
                Image(systemName: "person.crop.circle.fill").font(.title2).frame(width: 44, height: 44)
            }.menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize().accessibilityLabel(Text("网易云"))
        } else {
            Button { login = true } label: {
                Label("扫码登录", systemImage: "qrcode").font(.callout)
            }.buttonStyle(.plain).foregroundStyle(Color.accentColor).fixedSize()
        }
    }
}

private struct NeteaseLoginView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("扫码登录网易云").font(.headline)
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            #if os(macOS)
            QRLogin()
            #else
            ScrollView { QRLogin() }
            #endif
        }
        .padding(20)
        #if os(macOS)
        .frame(width: 360).neutralInitialFocus()
        #endif
    }
}

private struct QRLogin: View {
    @EnvironmentObject var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var key: String?
    @State private var status = 0
    @State private var failed = false
    @State private var nonce = 0

    var body: some View {
        VStack(spacing: 16) {
            if failed {
                Text(NSLocalizedString("连接失败，请稍后重试", comment: ""))
            } else if let key, let image = Self.qrImage("https://music.163.com/login?codekey=\(key)") {
                image.interpolation(.none).resizable().frame(width: 240, height: 240)
            } else {
                ProgressView()
            }
            Text(NSLocalizedString("用网易云音乐 App 扫码", comment: ""))
            Text(statusText).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if status == 800 || failed {
                Button(NSLocalizedString("刷新二维码", comment: "")) { nonce += 1 }
            }
        }.padding(.vertical, 12)
        .task(id: nonce) {
            failed = false
            status = 0
            key = nil
            guard let newKey = await env.netease.qrKey() else { failed = true; return }
            key = newKey
            while !Task.isCancelled {
                guard let state = await env.netease.qrCheck(newKey) else { failed = true; break }
                status = state.code
                if state.code == 800 { break }
                if state.code == 803 { dismiss(); break }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
            }
        }
    }

    private var statusText: String {
        switch status {
        case 800: return NSLocalizedString("二维码已过期，请刷新", comment: "")
        case 802: return NSLocalizedString("已扫码，请在手机上确认", comment: "")
        default: return NSLocalizedString("登录后可查看收藏和歌单，播放范围由网易云决定。", comment: "")
        }
    }

    private static func qrImage(_ text: String) -> Image? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("L", forKey: "inputCorrectionLevel")
        guard let out = filter.outputImage,
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        #if os(macOS)
        return Image(nsImage: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)))
        #else
        return Image(uiImage: UIImage(cgImage: cg))
        #endif
    }
}

struct CloudLibraryLink: View {
    @ObservedObject var auth: NeteaseAuthStore
    @State private var showing = false

    var body: some View {
        if let session = auth.auth {
            Button { showing = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "music.note.list").foregroundStyle(Color.accentColor)
                    Text("网易云 · 收藏与歌单")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal, 14).frame(minHeight: 52)
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .sheet(isPresented: $showing) { CloudLibrary().id(session.savedAt) }
        }
    }
}

private struct CloudLibrary: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var playlists: [NeteaseSource.Collection]?
    @State private var selection: NeteaseSource.Collection?
    @State private var songs: [Episode]?
    @State private var failed = false
    @State private var retry = 0

    private func name(_ item: NeteaseSource.Collection) -> String {
        item.liked ? NSLocalizedString("我喜欢的音乐", comment: "") : item.name
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                if selection != nil {
                    Button { selection = nil; songs = nil; failed = false } label: {
                        Image(systemName: "chevron.left").frame(width: 36, height: 44)
                    }.accessibilityLabel(Text("返回"))
                }
                Text(verbatim: selection.map(name) ?? NSLocalizedString("收藏与歌单", comment: ""))
                    .font(.headline).lineLimit(1)
                Spacer()
                Button("完成") { dismiss() }.frame(minHeight: 44).keyboardShortcut(.cancelAction)
            }.buttonStyle(.plain)
            if failed {
                Text("暂时无法读取歌单，请重试或重新登录网易云。").foregroundStyle(.secondary)
                Button("重试") { retry += 1 }
            } else if let songs {
                if songs.isEmpty { Text("没有匹配的歌曲").foregroundStyle(.secondary) }
                if songs.count == 500 { Text("仅显示前 500 首").font(.caption).foregroundStyle(.secondary) }
                MusicTrackList(items: songs)
            } else if let playlists, selection == nil {
                if playlists.isEmpty { Text("还没有歌单").foregroundStyle(.secondary) }
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(playlists) { item in
                            Button { selection = item } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: item.liked ? "heart.fill" : "music.note.list")
                                        .frame(width: 30).foregroundStyle(Color.accentColor)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(verbatim: name(item)).lineLimit(2)
                                        Text(LocalizedStringKey(item.subscribed ? "收藏的歌单" : "自建歌单")).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }.frame(minHeight: 60).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            } else { ProgressView() }
            Spacer(minLength: 0)
        }
        .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        #if os(macOS)
        .frame(width: 500, height: 570).neutralInitialFocus()
        #endif
        .task(id: (selection?.id ?? "lists") + "-\(retry)") {
            failed = false
            do {
                if let selection {
                    let tracks = try await env.netease.playlist(selection.id)
                    try Task.checkCancellation()
                    songs = tracks.map(env.netease.episode)
                } else if playlists == nil {
                    let items = try await env.netease.collections()
                    try Task.checkCancellation()
                    playlists = items
                }
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}
