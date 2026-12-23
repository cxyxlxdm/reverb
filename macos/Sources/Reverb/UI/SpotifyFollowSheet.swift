import SwiftUI
import AuthenticationServices
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// `ASWebAuthenticationSession` 需要一个展示锚点(macOS 是窗口,iOS 是窗口)。
/// 单独一个 ObservableObject 是为了在授权期间被 `@StateObject` 强持有。
final class SpotifyAuthPresenter: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if os(macOS)
        return NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) ?? NSWindow()
        #else
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
            ?? scenes.first?.windows.first
            ?? ASPresentationAnchor()
        #endif
    }
}

/// Spotify 账号关联面板(1.1.9)。macOS 与 iOS 共用这一份。
///
/// 未登录:填 Client ID → 系统 `ASWebAuthenticationSession` 走 OAuth PKCE → 回调换 token。
/// 已登录:最新动态(收藏节目的最新单集)/ 收藏节目 / 搜索,点节目看单集。
/// Spotify Web API 不提供完整音频流,单集点击交给系统在 Spotify 打开。
struct SpotifyFollowSheet: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    /// 内嵌在音阁「Spotify」段时为 true:不显示关闭按钮。
    var embedded: Bool = false

    @StateObject private var authPresenter = SpotifyAuthPresenter()

    @State private var auth: SpotifyAuthStore.Auth?
    @State private var clientId = ""
    @State private var loggingIn = false
    @State private var loginError = false

    @State private var tab = 0
    @State private var feed: [SpotifyEpisode] = []
    @State private var feedLoading = false
    @State private var feedFailed = false

    @State private var saved: [SpotifyShow] = []
    @State private var savedLoading = false
    @State private var savedFailed = false
    @State private var savedHasMore = false
    @State private var savedOffset = 0
    @State private var savedLoadingMore = false
    @State private var savedMoreFailed = false

    @State private var selectedShow: SpotifyShow?
    @State private var showEpisodes: [SpotifyEpisode] = []
    @State private var showLoading = false
    @State private var showFailed = false
    @State private var showHasMore = false
    @State private var showOffset = 0
    @State private var showLoadingMore = false
    @State private var showMoreFailed = false

    @State private var query = ""
    @State private var searchShows: [SpotifyShow] = []
    @State private var searchEpisodes: [SpotifyEpisode] = []
    @State private var searching = false
    @State private var searched = false
    @State private var searchHasMore = false
    @State private var searchOffset = 0

    private var store: SpotifyAuthStore { env.repository.spotifyAuthStore }
    private var source: SpotifySource { env.repository.spotify }

    var body: some View {
        VStack(spacing: 8) {
            header
            if auth == nil {
                loginPane
            } else {
                if let show = selectedShow {
                    showPane(show)
                } else {
                    profileBar
                    tabBar
                    Text(NSLocalizedString("Spotify 不提供应用内完整播放，点击条目会在 Spotify 中打开", comment: "Spotify 提示"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    switch tab {
                    case 0: feedPane
                    case 1: savedPane
                    default: searchPane
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .onAppear {
            auth = store.auth
            clientId = store.currentClientId()
            if auth != nil { Task { await loadAll() } }
        }
        .onReceive(store.$auth) { newValue in
            auth = newValue
            if newValue == nil {
                feed = []
                saved = []
                selectedShow = nil
                showEpisodes = []
                tab = 0
            }
        }
    }

    // MARK: - 顶栏

    private var header: some View {
        HStack(spacing: 8) {
            if selectedShow != nil {
                Button {
                    selectedShow = nil
                } label: {
                    Label(NSLocalizedString("返回", comment: "返回"), systemImage: "chevron.left")
                }
            } else if !embedded {
                Button { dismiss() } label: {
                    Label(NSLocalizedString("返回", comment: "返回"), systemImage: "chevron.left")
                }
            }
            Text(selectedShow?.name ?? NSLocalizedString("Spotify", comment: "Spotify"))
                .font(.headline)
                .lineLimit(1)
            Spacer()
            if auth != nil && selectedShow == nil {
                Button(NSLocalizedString("退出登录", comment: "Spotify 退出登录")) {
                    store.clear()
                }
            }
            if !embedded {
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    private var profileBar: some View {
        HStack {
            if let a = auth {
                Text(a.displayName.isEmpty ? a.userId : a.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var tabBar: some View {
        HStack(spacing: 18) {
            ForEach(Array(tabLabels.enumerated()), id: \.offset) { i, label in
                Button {
                    tab = i
                } label: {
                    Text(label)
                        .font(.system(size: 13, weight: tab == i ? .semibold : .regular))
                        .foregroundStyle(tab == i ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private var tabLabels: [String] {
        [
            NSLocalizedString("最新动态", comment: "Spotify 最新动态"),
            NSLocalizedString("收藏节目", comment: "Spotify 收藏节目"),
            NSLocalizedString("搜索", comment: "Spotify 搜索")
        ]
    }

    // MARK: - 未登录

    private var loginPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(NSLocalizedString(
                    "关联 Spotify 账号后可以查看收藏节目的最新单集、收藏列表与搜索。授权在系统浏览器里完成，登录凭证只保存在本机，不会上传。",
                    comment: "Spotify 登录说明"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(NSLocalizedString("Spotify Client ID", comment: "Spotify Client ID"), text: $clientId)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                Text(NSLocalizedString(
                    "在 Spotify 开发者后台创建应用，把重定向地址设为 reverb-spotify://callback，再把 Client ID 填在上面的输入框里。",
                    comment: "Spotify 重定向地址说明"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    startAuth()
                } label: {
                    HStack(spacing: 6) {
                        if loggingIn { ProgressView().controlSize(.small) }
                        Text(NSLocalizedString(loggingIn ? "正在等待 Spotify 授权…" : "去 Spotify 授权",
                                               comment: "Spotify 授权按钮"))
                    }
                }
                .disabled(loggingIn)
                if loginError {
                    Text(NSLocalizedString("授权失败，请检查 Client ID 与网络后重试", comment: "Spotify 授权失败"))
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func startAuth() {
        store.saveClientId(clientId)
        guard let req = source.beginAuth() else {
            loginError = true
            return
        }
        store.savePending(verifier: req.verifier, state: req.state)
        loggingIn = true
        loginError = false
        let repo = env.repository
        let session = ASWebAuthenticationSession(
            url: req.url,
            callbackURLScheme: "reverb-spotify"
        ) { callbackURL, _ in
            Task { @MainActor in
                guard let cb = callbackURL else {
                    self.loggingIn = false
                    self.loginError = true
                    return
                }
                let p = SpotifySource.parseCallback(cb)
                var ok = false
                if p.error.isEmpty && !p.code.isEmpty && p.state == repo.spotifyAuthStore.pendingState() {
                    ok = await repo.spotify.exchangeCode(code: p.code, verifier: repo.spotifyAuthStore.pendingVerifier())
                }
                repo.spotifyAuthStore.clearPending()
                self.loggingIn = false
                self.loginError = !ok
                if ok {
                    self.auth = repo.spotifyAuthStore.auth
                    self.tab = 0
                    await self.loadAll()
                }
            }
        }
        session.presentationContextProvider = authPresenter
        session.prefersEphemeralWebBrowserSession = false
        if !session.start() {
            loggingIn = false
            loginError = true
        }
    }

    // MARK: - 数据

    private func loadAll() async {
        await loadFeed()
        await loadSaved()
    }

    private func loadFeed() async {
        guard auth != nil else { return }
        feedLoading = true
        feedFailed = false
        let got = await source.fetchLatestFeed()
        if got.isEmpty {
            feedFailed = feed.isEmpty
        } else {
            feed = got
        }
        feedLoading = false
    }

    private func loadSaved() async {
        guard auth != nil else { return }
        savedLoading = true
        savedFailed = false
        savedHasMore = false
        if let page = await source.fetchSavedShows(offset: 0, limit: 50) {
            saved = page.shows
            savedOffset = page.nextOffset
            savedHasMore = page.hasMore && !page.shows.isEmpty
        } else {
            savedFailed = true
        }
        savedLoading = false
    }

    private func loadMoreSaved(force: Bool = false) async {
        if savedLoadingMore || !savedHasMore { return }
        if savedMoreFailed && !force { return }
        savedLoadingMore = true
        if let page = await source.fetchSavedShows(offset: savedOffset, limit: 50) {
            var ids = Set(saved.map(\.id))
            let extra = page.shows.filter { ids.insert($0.id).inserted }
            saved.append(contentsOf: extra)
            savedOffset = page.nextOffset
            savedHasMore = page.hasMore && !page.shows.isEmpty
            savedMoreFailed = false
        } else {
            savedMoreFailed = true
        }
        savedLoadingMore = false
    }

    private func openShow(_ show: SpotifyShow) async {
        selectedShow = show
        showEpisodes = []
        showHasMore = false
        showMoreFailed = false
        showOffset = 0
        showLoading = true
        showFailed = false
        if let page = await source.fetchShowEpisodes(showId: show.id, showName: show.name, offset: 0, limit: 20) {
            showEpisodes = page.episodes
            showOffset = page.nextOffset
            showHasMore = page.hasMore && !page.episodes.isEmpty
        } else {
            showFailed = true
        }
        showLoading = false
    }

    private func loadMoreShow(force: Bool = false) async {
        guard let show = selectedShow else { return }
        if showLoadingMore || !showHasMore { return }
        if showMoreFailed && !force { return }
        showLoadingMore = true
        if let page = await source.fetchShowEpisodes(showId: show.id, showName: show.name, offset: showOffset, limit: 20) {
            var ids = Set(showEpisodes.map(\.id))
            let extra = page.episodes.filter { ids.insert($0.id).inserted }
            showEpisodes.append(contentsOf: extra)
            showOffset = page.nextOffset
            showHasMore = page.hasMore && !page.episodes.isEmpty
            showMoreFailed = false
        } else {
            showMoreFailed = true
        }
        showLoadingMore = false
    }

    private func doSearch(offset: Int) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty || searching { return }
        searching = true
        if let r = await source.search(query: q, offset: offset) {
            if offset == 0 {
                searchShows = r.shows
                searchEpisodes = r.episodes
            } else {
                var sids = Set(searchShows.map(\.id))
                searchShows.append(contentsOf: r.shows.filter { sids.insert($0.id).inserted })
                var eids = Set(searchEpisodes.map(\.id))
                searchEpisodes.append(contentsOf: r.episodes.filter { eids.insert($0.id).inserted })
            }
            searchOffset = r.nextOffset
            searchHasMore = r.hasMore
        }
        searched = true
        searching = false
    }

    // MARK: - 三段

    @ViewBuilder
    private var feedPane: some View {
        if feedLoading && feed.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if feedFailed && feed.isEmpty {
            retryBox { Task { await loadFeed() } }
        } else if feed.isEmpty {
            emptyBox(NSLocalizedString("收藏的节目暂时没有更新", comment: "Spotify 动态空"))
        } else {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(NSLocalizedString("刷新", comment: "Spotify 刷新")) {
                        Task { await loadFeed() }
                    }
                    .disabled(feedLoading)
                }
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(feed) { ep in
                            episodeRow(ep)
                            Divider()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var savedPane: some View {
        if savedLoading && saved.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if savedFailed && saved.isEmpty {
            retryBox { Task { await loadSaved() } }
        } else if saved.isEmpty {
            emptyBox(NSLocalizedString("还没有收藏任何节目", comment: "Spotify 收藏空"))
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(saved) { show in
                        showRow(show)
                        Divider()
                    }
                    if savedHasMore || savedLoadingMore || savedMoreFailed {
                        moreFooter(hasMore: savedHasMore, loading: savedLoadingMore,
                                   failed: savedMoreFailed) {
                            Task { await loadMoreSaved(force: true) }
                        } onLoad: {
                            Task { await loadMoreSaved() }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var searchPane: some View {
        HStack {
            TextField(NSLocalizedString("搜索 Spotify 节目或单集", comment: "Spotify 搜索提示"), text: $query)
                .textFieldStyle(.roundedBorder)
                .onSubmit { Task { await doSearch(offset: 0) } }
            Button(NSLocalizedString("搜索", comment: "Spotify 搜索按钮")) {
                Task { await doSearch(offset: 0) }
            }
            .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || searching)
        }
        if searching && searchShows.isEmpty && searchEpisodes.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if searched && searchShows.isEmpty && searchEpisodes.isEmpty {
            emptyBox(NSLocalizedString("没有找到内容，换个关键词试试", comment: "Spotify 搜索空"))
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    if !searchShows.isEmpty {
                        sectionLabel(NSLocalizedString("收藏节目", comment: "Spotify 节目"))
                        ForEach(searchShows) { show in
                            showRow(show)
                            Divider()
                        }
                    }
                    if !searchEpisodes.isEmpty {
                        sectionLabel(NSLocalizedString("单集", comment: "Spotify 单集"))
                        ForEach(searchEpisodes) { ep in
                            episodeRow(ep)
                            Divider()
                        }
                    }
                    if searchHasMore {
                        Button(NSLocalizedString("加载更多", comment: "加载更多")) {
                            Task { await doSearch(offset: searchOffset) }
                        }
                        .disabled(searching)
                        .padding(8)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func showPane(_ show: SpotifyShow) -> some View {
        if showLoading {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if showFailed {
            retryBox { Task { await openShow(show) } }
        } else if showEpisodes.isEmpty {
            emptyBox(NSLocalizedString("这个节目暂时没有单集", comment: "Spotify 节目无单集"))
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(showEpisodes) { ep in
                        episodeRow(ep)
                        Divider()
                    }
                    if showHasMore || showLoadingMore || showMoreFailed {
                        moreFooter(hasMore: showHasMore, loading: showLoadingMore,
                                   failed: showMoreFailed) {
                            Task { await loadMoreShow(force: true) }
                        } onLoad: {
                            Task { await loadMoreShow() }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 行与零件

    private func episodeRow(_ ep: SpotifyEpisode) -> some View {
        Button {
            if let u = URL(string: ep.externalUrl) { openURL(u) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(ep.title)
                    .font(.system(size: 14))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                HStack(spacing: 8) {
                    if !ep.showName.isEmpty {
                        Text(ep.showName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    if !ep.releaseDate.isEmpty {
                        Text(ep.releaseDate).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func showRow(_ show: SpotifyShow) -> some View {
        Button {
            Task { await openShow(show) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(show.name).font(.system(size: 14)).foregroundStyle(.primary).lineLimit(2)
                if !show.publisher.isEmpty {
                    Text(show.publisher).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
    }

    private func moreFooter(hasMore: Bool, loading: Bool, failed: Bool,
                            onRetry: @escaping () -> Void, onLoad: @escaping () -> Void) -> some View {
        Group {
            if loading {
                ProgressView().padding(10)
            } else if failed {
                Button(NSLocalizedString("重试", comment: "重试"), action: onRetry).padding(10)
            } else if hasMore {
                ProgressView().padding(10).onAppear { onLoad() }
            }
        }
    }

    private func retryBox(_ action: @escaping () -> Void) -> some View {
        VStack {
            Button(NSLocalizedString("重试", comment: "重试"), action: action)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func emptyBox(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
