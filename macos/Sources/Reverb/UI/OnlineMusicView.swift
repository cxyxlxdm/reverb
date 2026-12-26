import Foundation
import SwiftUI
import WebKit

struct OnlineSong: Identifiable {
    let id: String
    let title: String
    let artist: String
    let seconds: Int
}

enum OnlineMusic {
    // 分享链接只用来提取编号，绝不把用户输入直接交给 WebView。
    static func netEaseURL(_ input: String) -> URL? {
        let link = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let match = link.wholeMatch(of: #/https?://(?:y\.)?music\.163\.com/(?:\#/|m/)?(song|playlist)\?([^\s#]+)/#) else { return nil }
        let ids = match.2.split(separator: "&").filter { $0.hasPrefix("id=") }
        guard ids.count == 1 else { return nil }
        let id = ids[0].dropFirst(3)
        guard id.wholeMatch(of: #/[1-9][0-9]{0,18}/#) != nil else { return nil }
        let song = match.1 == "song"
        // 桌面地址在手机上会重定向到 HTTP，直接使用平台的 HTTPS 移动入口。
        #if os(iOS)
        let path = "/m/outchain/player"
        #else
        let path = "/outchain/player"
        #endif
        return URL(string: "https://music.163.com\(path)?type=\(song ? 2 : 0)&id=\(id)&auto=0&height=\(song ? 66 : 380)")
    }

    static func playerURL(_ id: String) -> URL? {
        guard id.wholeMatch(of: #/[a-zA-Z0-9]{1,32}/#) != nil else { return nil }
        return URL(string: "https://audius.co/embed/track/\(id)?flavor=card")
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
        }
        let data: [Track]
    }

    static func parse(_ data: Data) throws -> [OnlineSong] {
        let rows = try JSONDecoder().decode(Response.self, from: data).data
        var seen = Set<String>()
        return rows.compactMap { row in
            guard row.is_available == true, row.is_unlisted == false, row.is_streamable == true,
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

struct OnlineMusicView: View {
    @EnvironmentObject var player: PlayerController
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @State private var netEase = false
    @State private var query = ""
    @State private var link = ""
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
            if let url = OnlineMusic.netEaseURL(link) { open(url) }
            else { message = "请粘贴 music.163.com 的单曲或歌单完整链接，不支持短链。" }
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

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                if active != nil {
                    Button { active = nil } label: { Label("返回", systemImage: "chevron.left") }
                }
                Spacer()
                Text("在线音乐").font(.headline)
                Spacer()
                Button("完成") { dismiss() }
            }
            if let url = active {
                Text("仅支持平台允许外链播放的内容。部分歌曲可能限地区、只能试听或无法播放。")
                    .font(.callout).foregroundStyle(.secondary)
                if failed {
                    Text("连接失败，请稍后重试")
                    Spacer()
                } else {
                    if loading { ProgressView() }
                    MusicWebPlayer(url: url, loading: $loading, failed: $failed)
                }
            } else {
                Picker("在线音乐", selection: $netEase) {
                    Text(verbatim: "Audius").tag(false)
                    Text("网易云音乐").tag(true)
                }.pickerStyle(.segmented).disabled(pending != nil)
                    .onChange(of: netEase) { _ in message = nil }
                Group {
                    if netEase {
                        Text("仅支持平台允许外链播放的内容。部分歌曲可能限地区、只能试听或无法播放。")
                        TextField("单曲或歌单的完整链接", text: $link)
                    } else {
                        Text("免登录搜索中外独立音乐。点选曲目后，在 Audius 播放器中按播放。")
                        TextField("搜索曲名或歌手", text: $query)
                    }
                }.textFieldStyle(.roundedBorder).focused($editing).onSubmit(submit)
                    .disabled(pending != nil)
                Button(action: submit) {
                    if netEase { Text("打开播放器") } else { Text("搜索音乐") }
                }.buttonStyle(.borderedProminent)
                    .disabled(pending != nil || (netEase ? link : query).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if !netEase && pending == nil && songs.isEmpty && query.isEmpty {
                    HStack(spacing: 12) {
                        ForEach(["华语", "Jazz", "Indie"], id: \.self) { term in
                            Button { query = term; submit() } label: { Text(verbatim: term) }
                        }
                    }.buttonStyle(.bordered)
                }
                if pending != nil { ProgressView() }
                if let message { Text(message).foregroundStyle(.secondary) }
                if !netEase {
                    ScrollView {
                        LazyVStack {
                            ForEach(songs) { song in
                                Button {
                                    if let url = OnlineMusic.playerURL(song.id) { open(url) }
                                } label: {
                                    HStack {
                                        Image(systemName: "play.circle").foregroundStyle(Color.accentColor)
                                        VStack(alignment: .leading) {
                                            Text(song.title).lineLimit(2)
                                            Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer()
                                        Text(String(format: "%d:%02d", song.seconds / 60, song.seconds % 60))
                                            .monospacedDigit().foregroundStyle(.secondary)
                                    }.contentShape(Rectangle()).padding(.vertical, 8)
                                }.buttonStyle(.plain)
                                Divider()
                            }
                        }
                    }
                } else { Spacer() }
            }
        }.padding(20)
        #if os(macOS)
        .frame(width: 520, height: 600)
        #endif
        .onChange(of: player.isPlaying) { if $0 { active = nil } }
        .onChange(of: scenePhase) { if $0 == .background { active = nil } }
        .task(id: pending) {
            guard let term = pending else { return }
            do {
                songs = try await OnlineMusic.search(term)
                if songs.isEmpty { message = "没有匹配的歌曲" }
            } catch {
                if !Task.isCancelled { message = "连接失败，请稍后重试" }
            }
            pending = nil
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

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: MusicWebPlayer
        init(_ parent: MusicWebPlayer) { self.parent = parent }
        func webView(_ web: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let frame = action.targetFrame, let target = action.request.url,
                  target.scheme == "https", !frame.isMainFrame || target == parent.url else {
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
        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) { parent.loading = false }
        func webView(_ web: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { parent.failed = true }
        func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { parent.failed = true }
        func webViewWebContentProcessDidTerminate(_ web: WKWebView) { parent.failed = true }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeWeb(_ context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = .all
        #if os(iOS)
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        if url.host == "music.163.com" {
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
        web.load(URLRequest(url: url, timeoutInterval: 20))
        return web
    }
    static func stop(_ web: WKWebView) {
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.stopLoading()
        web.pauseAllMediaPlayback()
    }
    #if os(iOS)
    func makeUIView(context: Context) -> WKWebView { makeWeb(context) }
    func updateUIView(_ web: WKWebView, context: Context) {}
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) { stop(web) }
    #else
    func makeNSView(context: Context) -> WKWebView { makeWeb(context) }
    func updateNSView(_ web: WKWebView, context: Context) {}
    static func dismantleNSView(_ web: WKWebView, coordinator: Coordinator) { stop(web) }
    #endif
}
