import Foundation
import SwiftUI
import WebKit
import MediaPlayer

struct OnlineSong: Identifiable {
    let id: String
    let title: String
    let artist: String
    let seconds: Int
}

enum OnlineMusic {
    static let accountURL = URL(string: "https://music.163.com/#/discover")!

    static func allowsAccountNavigation(_ target: URL) -> Bool {
        target.scheme == "https" && target.host == "music.163.com" &&
            target.port == nil && target.user == nil && target.password == nil
    }

    struct NetEaseLink: Identifiable {
        let song: Bool
        let number: String
        let title: String?
        var id: String { "https://music.163.com/\(song ? "song" : "playlist")?id=\(number)" }
        var publicURL: URL { URL(string: id)! }
        var playerURL: URL {
            #if os(iOS)
            let path = "/m/outchain/player"
            #else
            let path = "/outchain/player"
            #endif
            return URL(string: "https://music.163.com\(path)?type=\(song ? 2 : 0)&id=\(number)&auto=0&height=\(song ? 66 : 380)")!
        }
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

    static func netEaseURL(_ input: String) -> URL? {
        let links = netEaseLinks(input)
        return links.count == 1 ? links.first?.playerURL : nil
    }

    static func playerURL(_ id: String) -> URL? {
        guard id.wholeMatch(of: #/[a-zA-Z0-9]{1,32}/#) != nil else { return nil }
        return URL(string: "https://api.audius.co/v1/tracks/\(id)/stream")
    }

    static func episode(_ song: OnlineSong) -> Episode? {
        guard let url = playerURL(song.id) else { return nil }
        return Episode(id: "audius-track:" + song.id, title: song.title, description: "",
                       audioUrl: url.absoluteString, artworkUrl: "", podcastTitle: song.artist,
                       durationSec: song.seconds)
    }

    private struct Response: Decodable {
        struct Track: Decodable {
            struct Access: Decodable { let stream: Bool? }
            struct Artist: Decodable { let name: String? }
            let id, title: String?
            let user: Artist?
            let duration: Int?
            let is_available, is_unlisted, is_streamable, is_stream_gated: Bool?
            let access: Access?
            let access_authorities, allowed_api_keys: [String]?
        }
        let data: [Track]
    }

    static func parse(_ data: Data) throws -> [OnlineSong] {
        let rows = try JSONDecoder().decode(Response.self, from: data).data
        var seen = Set<String>()
        return rows.compactMap { row in
            guard row.is_available == true, row.is_unlisted == false, row.is_streamable == true,
                  row.access_authorities?.isEmpty != false, row.allowed_api_keys?.isEmpty != false,
                  row.is_stream_gated == false, row.access?.stream == true,
                  let id = row.id, playerURL(id) != nil,
                  let title = row.title?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !title.isEmpty, seen.insert(id).inserted else { return nil }
            return OnlineSong(id: id, title: title, artist: row.user?.name ?? "", seconds: max(0, row.duration ?? 0))
        }
    }

    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    }

    static func search(_ term: String) async throws -> [OnlineSong] {
        // 长响应中途断开时仅缩小结果集重试一次，取消或服务端限流不重试。
        do { return try await request(term, limit: 20) }
        catch let error as URLError where error.code == .networkConnectionLost {
            try Task.checkCancellation()
            return try await request(term, limit: 8)
        }
    }

    private static func request(_ term: String, limit: Int) async throws -> [OnlineSong] {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "api.audius.co"
        parts.path = "/v1/tracks/search"
        parts.queryItems = [URLQueryItem(name: "query", value: term), URLQueryItem(name: "limit", value: String(limit))]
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
        return try parse(data)
    }
}

/// The page owns playback. Swift only sees a title, transport state and timing.
@MainActor
private final class WebMusicSession: ObservableObject {
    struct Status: Decodable {
        let ready, playing, done, playlist, stalled: Bool
        let duration, position: Double
        let title: String
    }
    @Published var status: Status?
    @Published var showWidget = false
    private weak var web: WKWebView?
    private weak var player: PlayerController?
    private var poll: Task<Void, Never>?
    private var links: [URL] = []
    private var move: ((URL) -> Void)?
    private var pending: URL?
    var previous: Bool { status?.playlist == true || neighbor(-1) != nil }
    var next: Bool { status?.playlist == true || neighbor(1) != nil }

    private func neighbor(_ offset: Int) -> URL? {
        guard let url = web?.url, let index = links.firstIndex(of: url),
              links.indices.contains(index + offset) else { return nil }
        return links[index + offset]
    }

    func start(_ view: WKWebView, player: PlayerController, links: [URL], move: @escaping (URL) -> Void) {
        poll?.cancel()
        self.player = player
        self.links = links
        self.move = move
        web = view
        status = nil
        showWidget = false
        let resume = pending == view.url
        pending = nil
        poll = Task { @MainActor [weak self, weak view] in
            var shouldPlay = resume
            while !Task.isCancelled {
                guard let view, self?.web === view else { break }
                let result = try? await view.evaluateJavaScript("JSON.stringify(window.reverbPlayer?.())")
                guard !Task.isCancelled, self?.web === view else { break }
                if let str = result as? String, let value = try? JSONDecoder().decode(Status.self, from: Data(str.utf8)),
                   value.ready, value.position.isFinite, value.duration.isFinite {
                    self?.status = value
                    if shouldPlay {
                        shouldPlay = false
                        self?.send(.play)
                    } else if value.done && !value.playlist && self?.next == true {
                        self?.send(.next)
                        break
                    }
                    self?.updateRemote(value)
                }
                try? await Task.sleep(nanoseconds: 450_000_000)
            }
        }
    }

    func setQueue(_ links: [URL]) { self.links = links }

    func stop() {
        poll?.cancel()
        poll = nil
        pending = nil
        move = nil
        web?.pauseAllMediaPlayback()
        web = nil
        player?.webCommand = nil
        player = nil
        status = nil
    }

    func send(_ action: PlayerController.WebAction) {
        guard let web, let status else { return }
        let code: String
        switch action {
        case .play: code = "'play'"
        case .pause: code = "'pause'"
        case .toggle: code = status.playing ? "'pause'" : "'play'"
        case .next, .previous:
            let forward: Bool
            if case .next = action { forward = true } else { forward = false }
            if !status.playlist {
                guard let url = neighbor(forward ? 1 : -1) else { return }
                pending = url
                poll?.cancel()
                self.status = nil
                move?(url)
                return
            }
            code = forward ? "'next'" : "'prev'"
        case .seek(let seconds):
            guard seconds.isFinite else { return }
            code = "'seek',\(seconds)"
        }
        web.evaluateJavaScript("window.reverbPlayer?.(\(code))", completionHandler: nil)
    }

    private func updateRemote(_ value: Status) {
        guard let player, value.playing || player.webCommand != nil else { return }
        if player.webCommand == nil {
            player.webCommand = { [weak self] action in self?.send(action) }
        }
        let commands = MPRemoteCommandCenter.shared()
        commands.nextTrackCommand.isEnabled = next
        commands.previousTrackCommand.isEnabled = previous
        commands.changePlaybackPositionCommand.isEnabled = value.duration > 0
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = [
            MPMediaItemPropertyTitle: String(value.title.prefix(180)),
            MPMediaItemPropertyArtist: NSLocalizedString("网易云 · 网页", comment: ""),
            MPMediaItemPropertyPlaybackDuration: value.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: value.position,
            MPNowPlayingInfoPropertyPlaybackRate: value.playing ? 1.0 : 0.0
        ]
        #if os(macOS)
        center.playbackState = value.playing ? .playing : .paused
        #endif
    }
}

struct OnlineMusicView: View {
    @StateObject private var webSession = WebMusicSession()
    @State private var dragging: Double?
    private var songURLs: [URL] { shared.filter(\.song).map(\.playerURL) }
    @EnvironmentObject var player: PlayerController
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @State private var netEase = false
    init(initial: String) {
        _query = State(initialValue: initial)
        _pending = State(initialValue: initial)
    }

    @State private var expanded = false
    @State private var query: String
    @State private var link = ""
    @State private var shared: [OnlineMusic.NetEaseLink] = []
    @State private var songs: [OnlineSong] = []
    @State private var active: URL?
    @State private var pending: String?
    @State private var message: LocalizedStringKey?
    @State private var failed = false
    @State private var loading = false
    @FocusState private var editing: Bool

    private func open(_ url: URL) {
        player.avPlayer.pause()
        failed = false
        loading = true
        active = url
    }

    private func submit() {
        editing = false
        guard pending == nil else { return }
        message = nil
        if netEase {
            let links = OnlineMusic.netEaseLinks(link)
            guard !links.isEmpty else {
                message = "请粘贴 music.163.com 的单曲或歌单完整链接，不支持短链。"
                return
            }
            let ids = Set(links.map(\.id))
            shared = links + shared.filter { !ids.contains($0.id) }
            link = ""
            if links.count == 1 { open(links[0].playerURL) }
        } else {
            let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty else { return }
            if term.contains("://") {
                netEase = true
                link = term
                query = ""
                return
            }
            songs = []
            pending = term
        }
    }

    private var searchBar: some View {
        HStack {
            if netEase {
                TextField("粘贴分享文案或多个完整链接", text: $link)
            } else {
                TextField("搜索曲名或歌手", text: $query)
            }
            Button(action: submit) {
                Image(systemName: netEase ? "play.fill" : "magnifyingglass")
                    .frame(width: 26, height: 26)
            }.buttonStyle(.borderedProminent)
        }.focused($editing).onSubmit(submit).disabled(pending != nil)
            .textFieldStyle(.roundedBorder)
    }

    private var categories: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(["华语", "国风", "Jazz", "Indie", "R&B", "Rock", "Piano"], id: \.self) { term in
                    Button { query = term; submit() } label: {
                        Text(verbatim: term).padding(.horizontal, 14).padding(.vertical, 8)
                            .foregroundStyle(query == term ? Color.accentColor : Color.primary)
                            .background((query == term ? Color.accentColor : Color.secondary).opacity(0.12), in: Capsule())
                    }.buttonStyle(.plain).disabled(pending != nil)
                }
            }
        }.fixedSize(horizontal: false, vertical: true)
    }

    private func songRow(_ song: OnlineSong) -> some View {
        let selected = player.current?.id == "audius-track:" + song.id
        return Button {
            active = nil
            netEase = false
            guard let ep = OnlineMusic.episode(song) else { return }
            player.playOrToggle(ep, queue: songs.compactMap(OnlineMusic.episode), tag: "music")
        } label: {
            HStack(spacing: 12) {
                Image(systemName: selected && player.isPlaying ? "waveform" : "play.fill")
                    .foregroundStyle(Color.accentColor).frame(width: 40, height: 40)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text(song.title).lineLimit(1).foregroundStyle(selected ? Color.accentColor : Color.primary)
                    Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Text(String(format: "%d:%02d", song.seconds / 60, song.seconds % 60))
                    .monospacedDigit().foregroundStyle(.secondary)
            }.contentShape(Rectangle()).padding(.vertical, 7)
        }.buttonStyle(.plain)
    }

    private func sharedRow(_ entry: OnlineMusic.NetEaseLink) -> some View {
        HStack(spacing: 16) {
            Button { open(entry.playerURL) } label: {
                HStack {
                    Image(systemName: entry.song ? "music.note" : "music.note.list")
                        .foregroundStyle(active == entry.playerURL ? Color.accentColor : Color.secondary)
                    VStack(alignment: .leading) {
                        if let title = entry.title { Text(verbatim: title).lineLimit(1) }
                        else if entry.song { Text("单曲") }
                        else { Text("歌单") }
                        Text(verbatim: entry.number).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }.contentShape(Rectangle())
            }
            ShareLink(item: entry.publicURL) { Image(systemName: "square.and.arrow.up") }
                .accessibilityLabel(Text("分享"))
            Button {
                if active == entry.playerURL { active = nil }
                shared.removeAll { $0.id == entry.id }
            } label: { Image(systemName: "xmark") }.accessibilityLabel(Text("删除"))
        }.buttonStyle(.plain).padding(.vertical, 10)
    }

    @ViewBuilder private func controls(_ status: WebMusicSession.Status) -> some View {
        HStack {
            Text(verbatim: status.title).lineLimit(1).font(.headline)
            Spacer()
            if !status.playlist {
                Button { webSession.showWidget.toggle() } label: {
                    Image(systemName: webSession.showWidget ? "chevron.up" : "chevron.down")
                }.accessibilityLabel(Text("网易云 · 网页"))
            }
            Button { active = nil } label: { Image(systemName: "xmark") }
                .accessibilityLabel(Text("收起在线播放器"))
        }
        if status.duration > 0 {
            Slider(value: Binding(
                get: { min(status.duration, max(0, dragging ?? status.position)) },
                set: { dragging = $0 }
            ), in: 0...status.duration, onEditingChanged: { editing in
                if !editing, let value = dragging {
                    webSession.send(.seek(value))
                    dragging = nil
                }
            })
        }
        HStack(spacing: 36) {
            Button { webSession.send(.previous) } label: {
                Image(systemName: "backward.end.fill").frame(width: 40, height: 40)
            }.disabled(!webSession.previous)
            Button { webSession.send(.toggle) } label: {
                Image(systemName: status.playing ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 38)).foregroundStyle(Color.accentColor)
            }
            Button { webSession.send(.next) } label: {
                Image(systemName: "forward.end.fill").frame(width: 40, height: 40)
            }.disabled(!webSession.next)
        }.buttonStyle(.plain)
    }

    @ViewBuilder private var browse: some View {
        HStack {
            Text(verbatim: "Audius").font(.headline)
            Spacer()
            Button {
                netEase.toggle()
                active = nil
                message = nil
            } label: {
                Label("网易云 · 网页", systemImage: "link")
                Image(systemName: netEase ? "chevron.up" : "chevron.down")
            }.disabled(pending != nil)
        }
        if netEase {
            Text("网易云网页提供播放，部分曲目仅可试听。关闭在线音乐页将停止播放。")
                .font(.caption).foregroundStyle(.secondary)
        }
        if netEase && active == nil {
            Button("网易云网页扫码登录") {
                editing = false
                open(OnlineMusic.accountURL)
            }
        }
        if let url = active {
            if failed {
                Text("连接失败，请稍后重试")
            } else {
                let single = url.absoluteString.contains("type=2")
                let compact = single && webSession.status != nil && !webSession.showWidget && !loading
                MusicWebPlayer(url: url, loading: $loading, failed: $failed, ready: { view in
                    guard active == view.url else { return }
                    webSession.start(view, player: player, links: songURLs, move: open)
                })
                .frame(height: compact ? 1 : (single ? 96 : 176))
                .clipped()
                .accessibilityHidden(compact)
                .overlay { if loading { ProgressView() } }
            }
            if let status = webSession.status, !failed && !loading {
                if status.stalled { Text("网页未开始播放，请重试或选择其他曲目。").font(.caption).foregroundStyle(.secondary) }
                controls(status)
            } else { Button("收起在线播放器") { active = nil } }
        } else {
            searchBar
        }
        if !netEase { categories }
        if pending != nil { ProgressView() }
        if let message { Text(message).foregroundStyle(.secondary) }
        if active == nil, let ep = player.current, ep.isOnlineMusic {
            HStack {
                Button { expanded = true } label: {
                    Text(ep.title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").frame(width: 36, height: 36)
                }
                Button { player.next() } label: {
                    Image(systemName: "forward.end.fill").frame(width: 36, height: 36)
                }.disabled(!player.hasNext)
            }.buttonStyle(.plain).padding(10)
                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        }
        ScrollView {
            LazyVStack {
                if netEase && !shared.isEmpty {
                    ForEach(shared) { entry in sharedRow(entry) }
                } else {
                    ForEach(songs) { song in songRow(song) }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                if active == OnlineMusic.accountURL {
                    Button { active = nil } label: { Label("返回", systemImage: "chevron.left") }
                } else if expanded {
                    Button { expanded = false } label: { Label("返回", systemImage: "chevron.left") }
                }
                Spacer()
                if active == OnlineMusic.accountURL {
                    Text(verbatim: "music.163.com").font(.headline)
                } else { Text("在线音乐").font(.headline) }
                Spacer()
                Button("完成") { dismiss() }
            }
            if active == OnlineMusic.accountURL {
                if failed {
                    Text("连接失败，请稍后重试")
                } else {
                    MusicWebPlayer(url: OnlineMusic.accountURL, loading: $loading, failed: $failed)
                        .overlay { if loading { ProgressView() } }
                }
            } else if expanded, let ep = player.current, ep.isOnlineMusic {
                MusicNowPlaying(ep: ep)
            } else { browse }
        }.padding(20)
        #if os(macOS)
        .frame(width: 520, height: 600)
        #endif
        .onChange(of: player.isPlaying) { if $0 { active = nil } }
        .onChange(of: scenePhase) { if $0 == .background && active == OnlineMusic.accountURL { active = nil } }
        .onChange(of: active) { target in
            dragging = nil
            if target == nil || target == OnlineMusic.accountURL { webSession.stop() }
        }
        .onChange(of: songURLs) { webSession.setQueue($0) }
        .onChange(of: failed) { if $0 { webSession.stop() } }
        .onDisappear { webSession.stop() }
        .task(id: pending) {
            guard let term = pending else { return }
            do {
                songs = try await OnlineMusic.search(term)
                if songs.isEmpty { message = "没有匹配的歌曲" }
            } catch {
                if !Task.isCancelled { message = "连接失败，请稍后重试" }
            }
            if !Task.isCancelled { pending = nil }
        }
    }
}

#if os(iOS)
private typealias MusicWebRepresentable = UIViewRepresentable
#else
private typealias MusicWebRepresentable = NSViewRepresentable
#endif

private struct MusicWebPlayer: MusicWebRepresentable {
    let url: URL
    @Binding var loading: Bool
    @Binding var failed: Bool
    var ready: ((WKWebView) -> Void)? = nil

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: MusicWebPlayer
        init(_ parent: MusicWebPlayer) { self.parent = parent }
        func webView(_ web: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let frame = action.targetFrame, let target = action.request.url,
                  target.scheme == "https", !frame.isMainFrame || (parent.url == OnlineMusic.accountURL
                    ? OnlineMusic.allowsAccountNavigation(target) : target == parent.url) else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
        func webView(_ web: WKWebView, decidePolicyFor response: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
                parent.failed = true
                decisionHandler(.cancel)
            } else { decisionHandler(.allow) }
        }
        func webView(_ web: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            completionHandler()
            parent.failed = true
        }
        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) {
            guard web.url == parent.url || parent.url == OnlineMusic.accountURL else { return }
            parent.loading = false
            parent.ready?(web)
        }
        func webView(_ web: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { parent.failed = true }
        }
        func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { parent.failed = true }
        }
        func webViewWebContentProcessDidTerminate(_ web: WKWebView) { parent.failed = true }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeWeb(_ context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = url == OnlineMusic.accountURL ? .all : []
        if url != OnlineMusic.accountURL,
           let path = Bundle.main.url(forResource: "reverb-player", withExtension: "js"),
           let script = try? String(contentsOf: path, encoding: .utf8) {
            config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        if url == OnlineMusic.accountURL {
            // 展开官网自己的登录弹层。网页会话只在本次浏览中有效。
            let script = """
            (() => {
                if (location.origin !== 'https://music.163.com' || window.reverbOpenedLogin) return;
                window.reverbOpenedLogin = true;
                const style = document.createElement('style');
                style.textContent = '@media (min-width: 950px) { .m-layer.z-show { transform: scale(1.65); transform-origin: center; } .m-layer canvas { height:auto !important; } }';
                document.head.appendChild(style);
                let attempts = 0;
                const timer = setInterval(() => {
                    const login = Array.from(document.querySelectorAll('#g-topbar .m-tophead a'))
                        .find(a => a.textContent.trim() === '登录' && a.offsetWidth);
                    if (++attempts >= 30 || login) clearInterval(timer);
                    if (login) login.click();
                }, 250);
            })();
            """
            config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        #if os(iOS)
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.preferredContentMode = url == OnlineMusic.accountURL ? .desktop : .mobile
        if url.host == "music.163.com" && url != OnlineMusic.accountURL {
            // 外链页缺少 viewport，窄屏按桌面宽度缩放会导致播放按钮难以点按。
            let script = """
            if (!document.querySelector('meta[name=viewport]')) {
                const meta = document.createElement('meta');
                meta.name = 'viewport';
                meta.content = 'width=device-width, initial-scale=1';
                document.head.appendChild(meta);
            }
            """
            config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        #endif
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        loadPage(web)
        return web
    }

    private func loadPage(_ web: WKWebView) {
        web.load(URLRequest(url: url, timeoutInterval: 20))
    }

    private func updatePage(_ web: WKWebView, _ context: Context) {
        let old = context.coordinator.parent.url
        context.coordinator.parent = self
        if url != old { loadPage(web) }
    }
    static func stop(_ web: WKWebView) {
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.stopLoading()
        web.pauseAllMediaPlayback()
    }
    #if os(iOS)
    func makeUIView(context: Context) -> WKWebView { makeWeb(context) }
    func updateUIView(_ web: WKWebView, context: Context) { updatePage(web, context) }
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) { stop(web) }
    #else
    func makeNSView(context: Context) -> WKWebView { makeWeb(context) }
    func updateNSView(_ web: WKWebView, context: Context) { updatePage(web, context) }
    static func dismantleNSView(_ web: WKWebView, coordinator: Coordinator) { stop(web) }
    #endif
}
