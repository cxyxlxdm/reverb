import CoreImage
import Foundation
import SwiftUI

struct OnlineSong: Identifiable {
    let id: String
    let title: String
    let artist: String
    let seconds: Int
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

struct OnlineMusicView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @State private var netEase = false
    @State private var expanded = false
    @State private var query: String
    @State private var songs: [OnlineSong] = []
    @State private var netSongs: [NeteaseSong] = []
    @State private var busy = false
    @State private var message: String?
    @State private var task: Task<Void, Never>?
    @State private var login = false
    @FocusState private var editing: Bool

    init(initial: String) { _query = State(initialValue: initial) }

    private func submit() {
        editing = false
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, !busy else { return }
        // 从 Audius 页直接粘贴网易云链接时自动切到网易云，保持上一版入口的路径。
        if !netEase && term.contains("://") { netEase = true }
        message = nil
        busy = true
        task?.cancel()
        task = Task { @MainActor in
            do {
                if netEase {
                    let found: [NeteaseSong]
                    if term.contains("://") {
                        let links = OnlineMusic.netEaseLinks(term)
                        guard !links.isEmpty else {
                            message = NSLocalizedString("请粘贴 music.163.com 的单曲或歌单完整链接，不支持短链。", comment: "")
                            busy = false
                            return
                        }
                        var all: [NeteaseSong] = []
                        for link in links {
                            if link.song {
                                if let song = try await env.netease.song(link.number) { all.append(song) }
                            } else { all += try await env.netease.playlist(link.number) }
                        }
                        found = all
                    } else { found = try await env.netease.search(term) }
                    if !Task.isCancelled { netSongs = found; query = term.contains("://") ? "" : query }
                    if found.isEmpty, message == nil { message = NSLocalizedString("没有匹配的歌曲", comment: "") }
                } else {
                    let found = try await OnlineMusic.search(term)
                    if !Task.isCancelled { songs = found }
                    if found.isEmpty, message == nil { message = NSLocalizedString("没有匹配的歌曲", comment: "") }
                }
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled { message = NSLocalizedString("连接失败，请稍后重试", comment: "") }
            }
            if !Task.isCancelled { busy = false }
        }
    }

    private func switchSource() {
        guard !busy else { return }
        netEase.toggle()
        message = nil
        songs = []
        netSongs = []
        // 切回 Audius 时不要把网易云链接再自动切回来；让用户自己改搜索词。
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !term.isEmpty, netEase || !term.contains("://") { submit() }
    }

    private func songRow(_ song: OnlineSong) -> some View {
        let selected = player.current?.id == "audius-track:" + song.id
        return Button {
            guard let ep = OnlineMusic.episode(song) else { return }
            player.playOrToggle(ep, queue: songs.compactMap(OnlineMusic.episode), tag: "music")
        } label: {
            row(icon: "play.fill", title: song.title, artist: song.artist,
                seconds: song.seconds, selected: selected)
        }.buttonStyle(.plain)
    }

    private func neteaseRow(_ song: NeteaseSong) -> some View {
        let selected = player.current?.id == "netease-track:" + song.id
        return Button {
            player.playOrToggle(env.netease.episode(song),
                                queue: netSongs.map(env.netease.episode), tag: "music")
        } label: {
            row(icon: "play.fill", title: song.title, artist: song.artist,
                seconds: song.seconds, selected: selected)
        }.buttonStyle(.plain)
    }

    private func row(icon: String, title: String, artist: String, seconds: Int, selected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: selected && player.isPlaying ? "waveform" : icon)
                .foregroundStyle(Color.accentColor).frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).lineLimit(1).foregroundStyle(selected ? Color.accentColor : Color.primary)
                Text(artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .monospacedDigit().foregroundStyle(.secondary)
        }.contentShape(Rectangle()).padding(.vertical, 7)
    }

    private var searchBar: some View {
        HStack {
            TextField(netEase
                      ? NSLocalizedString("搜索歌曲，或粘贴网易云单曲 / 歌单链接", comment: "")
                      : NSLocalizedString("搜索曲名或歌手", comment: ""), text: $query)
            Button(action: submit) { Image(systemName: "magnifyingglass").frame(width: 26, height: 26) }
                .buttonStyle(.borderedProminent).disabled(busy || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }.focused($editing).onSubmit(submit).disabled(busy)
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
                    }.buttonStyle(.plain).disabled(busy)
                }
            }
        }.fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var browse: some View {
        HStack {
            Text(verbatim: netEase ? NSLocalizedString("网易云", comment: "") : "Audius").font(.headline)
            Spacer()
            Button(action: switchSource) {
                Label(netEase ? "Audius" : NSLocalizedString("网易云", comment: ""),
                      systemImage: "arrow.left.arrow.right")
            }.disabled(busy)
        }
        if netEase {
            Text(NSLocalizedString("登录后可播放账号已有权益的歌曲，未登录只播放免费整曲。会员、购买与地区限制仍由网易云决定。", comment: ""))
                .font(.caption).foregroundStyle(.secondary)
            if let account = env.neteaseAuth.auth {
                HStack {
                    Text(account.nickname.isEmpty ? NSLocalizedString("网易云", comment: "") : account.nickname).font(.caption)
                    Spacer()
                    Button(NSLocalizedString("退出网易云", comment: "")) { env.neteaseAuth.clear() }
                        .buttonStyle(.borderless)
                }
            } else {
                Button(NSLocalizedString("扫码登录网易云", comment: "")) {
                    editing = false
                    login = true
                }
            }
        }
        searchBar
        if !netEase { categories }
        if busy { ProgressView() }
        if let message { Text(message).foregroundStyle(.secondary) }
        if let ep = player.current, ep.isOnlineMusic {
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
                if netEase {
                    ForEach(netSongs) { song in neteaseRow(song) }
                } else {
                    ForEach(songs) { song in songRow(song) }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                if expanded {
                    Button { expanded = false } label: { Label("返回", systemImage: "chevron.left") }
                }
                Spacer()
                Text(verbatim: expanded ? "" : NSLocalizedString("在线音乐", comment: "")).font(.headline)
                Spacer()
                Button(NSLocalizedString("完成", comment: "")) { dismiss() }
            }
            if expanded, let ep = player.current, ep.isOnlineMusic {
                MusicNowPlaying(ep: ep)
            } else { browse }
        }.padding(20)
        #if os(macOS)
        .frame(width: 520, height: 600)
        #endif
        .sheet(isPresented: $login) {
            NeteaseLoginView().environmentObject(env)
        }
        .onDisappear {
            task?.cancel()
        }
    }
}

/// 网易云扫码登录。二维码内容只有官方登录链接和一次性的 key，不打开网页、不读取 Cookie 页面。
/// 登录成功后再由 `NeteaseAuthStore` 保存服务端下发的 Cookie，取流时才带会员态。
private struct NeteaseLoginView: View {
    @EnvironmentObject var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var key: String?
    @State private var status = 0
    @State private var failed = false
    @State private var nonce = 0

    var body: some View {
        VStack(spacing: 16) {
            Text(NSLocalizedString("扫码登录网易云", comment: "")).font(.headline)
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
            Button(NSLocalizedString("取消", comment: "")) { dismiss() }
        }.padding(24)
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
        #if os(macOS)
        .frame(width: 360)
        #endif
    }

    private var statusText: String {
        switch status {
        case 800: return NSLocalizedString("二维码已过期，请刷新", comment: "")
        case 802: return NSLocalizedString("已扫码，请在手机上确认", comment: "")
        default: return NSLocalizedString("登录只用于获取账号已有权益的曲目；余音不保存密码。", comment: "")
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
