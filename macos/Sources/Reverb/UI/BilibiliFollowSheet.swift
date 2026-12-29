import SwiftUI
import CoreImage
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// 1.1.4「关联 B 站账号」面板。macOS 与 iOS 共用这一份 —— 两端都是 SwiftUI,
/// 且数据层(`BilibiliSource` / `BilibiliAuthStore`)本来就是同一批源码。
///
/// 为什么二维码走 CoreImage:两端都有系统 `CIQRCodeGenerator`,而项目约束是不接三方 SDK。
/// Android / 鸿蒙没有系统生成 API,才各自手写了 QR 编码器。
///
/// 三种形态:未登录(扫码)→ 最新动态 / 我的关注 → 某位 UP 的投稿页。
/// 视频当一集播:点行直接交给播放器,伪地址 `bilibili://video/<bvid>` 由播放层解析。
struct BilibiliFollowSheet: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var player: PlayerController
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    /// 内嵌在音阁「哔哩哔哩」段时为 true:不显示关闭按钮、不限死 sheet 尺寸。
    var embedded: Bool = false
    var profile: BiliUser?

    @State private var auth: BilibiliAuthStore.Auth?
    @State private var qr: QrLogin?
    @State private var qrMessage = ""
    @State private var qrRefresh = 0
    @State private var qrLoading = false
    @State private var feed: [Episode] = []
    @State private var following = BiliFollowingList()
    @State private var followQuery = ""
    @State private var selectedUp: BiliUser?
    @State private var upVideos: [Episode] = []
    #if os(macOS)
    @Environment(\.libraryReading) private var reading
    @Environment(\.columnActive) private var columnActive
    #endif
    @State private var tab = 0
    @State private var busy = false
    // 1.1.9:动态流与关注列表按页续拉,直到接口说没有更多(或关注列表拉满 total)。
    @State private var feedOffset = ""
    @State private var feedHasMore = false
    @State private var feedLoadingMore = false
    @State private var feedMoreFailed = false
    @State private var followingLoadingMore = false
    @State private var followingMoreFailed = false
    @State private var upPage = 1
    @State private var upHasMore = false
    @State private var upLoadingMore = false
    @State private var upLoadFailed = false
    @State private var upMoreFailed = false
    /// 未关联账号也能看:匿名公开热门 + 站内搜索,不需要 Cookie。
    @State private var hot: [Episode] = []
    @State private var query = ""
    @State private var results: [Episode] = []
    @State private var searched = false
    @State private var page = 1
    /// 1.1.5:登录方式切换 —— 扫码(桌面)或短信(手机)。macOS 默认扫码,iOS 默认短信。
    @State private var loginMode: LoginMode = {
        #if os(macOS)
        return .qr
        #else
        return .sms
        #endif
    }()
    /// 1.1.6:登录从分段里搬出来,由右上角入口弹窗承载。
    @State private var showLoginDialog = false

    private enum LoginMode { case qr, sms }

    private var source: BilibiliSource { env.repository.bilibili }

    private func signOut() {
        env.repository.biliAuthStore.clear()
        feed = []
        feedOffset = ""
        feedHasMore = false
        selectedUp = nil
        qr = nil
    }

    @ViewBuilder private var accountButton: some View {
        #if os(iOS)
        Button("管理账号") { showLoginDialog = true }
            .accessibilityIdentifier("bilibili.manage")
        #else
        if auth == nil && selectedUp == nil {
            Button(NSLocalizedString("关联 B 站账号", comment: "")) { showLoginDialog = true }
        }
        if auth != nil && selectedUp == nil {
            Button(NSLocalizedString("退出登录", comment: "")) { signOut() }
        }
        #endif
    }

    private var header: some View {
        HStack {
            // 1.1.7:UP 主页只保留一条标题栏 —— 返回键和 UP 名同一行,高度与「哔哩哔哩」
            // 那一条一致;不再先画一条返回栏、下面再写一遍 UP 名。
            if let up = selectedUp {
                Button { selectedUp = nil } label: {
                    Label(NSLocalizedString("返回", comment: "返回关注列表"),
                          systemImage: "chevron.left")
                }
                Text(up.uname)
                    .font(.headline)
                    .lineLimit(1)
            } else {
                Text(NSLocalizedString("哔哩哔哩", comment: "B 站子页标题"))
                    .font(.headline)
            }
            Spacer()
            accountButton
            if !embedded {
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel(Text("关闭"))
            }
        }
    }

    var body: some View {
        if let profile {
            VStack { upPage(profile) }
                .padding(16)
                .task(id: profile.mid) { await openUp(profile) }
        } else {
            accountOrFeed
        }
    }

    @ViewBuilder private var accountOrFeed: some View {
        #if os(iOS)
        if embedded {
            content
        } else {
            accountPanel
                .onReceive(env.repository.biliAuthStore.$auth) { auth = $0 }
        }
        #else
        content
        #endif
    }

    private var content: some View {
        VStack(spacing: 12) {
            #if os(macOS)
            if !embedded { header }
            #endif

            if let auth {
                if let up = selectedUp {
                    upPage(up)
                } else {
                    Picker("", selection: $tab) {
                        Text(NSLocalizedString("最新动态", comment: "")).tag(0)
                        Text(NSLocalizedString("我的关注", comment: "")).tag(1)
                        Text(NSLocalizedString("搜索节目", comment: "")).tag(2)
                    }
                    .pickerStyle(.segmented)
                    if tab == 0 {
                        episodeList(feed, empty: NSLocalizedString("没有动态", comment: ""),
                                    hasMore: feedHasMore, loadingMore: feedLoadingMore,
                                    moreFailed: feedMoreFailed,
                                    onMore: { Task { await loadMoreFeed(force: true) } })
                    }
                    else if tab == 1 { followingList }
                    else { searchPane }
                }
                BiliAccountIdentity(nickname: auth.uname, number: auth.mid)
                    .id(auth.mid)
            } else {
                // 登录不再占一格:右上角「关联 B 站账号」弹窗。
                Picker("", selection: $tab) {
                    Text(NSLocalizedString("公开热门", comment: "")).tag(0)
                    Text(NSLocalizedString("搜索节目", comment: "")).tag(1)
                }
                .pickerStyle(.segmented)
                if tab == 0 {
                    episodeList(hot, empty: NSLocalizedString("暂时拿不到热门榜，稍后再试", comment: ""))
                } else {
                    searchPane
                }
            }
        }
        .padding(16)
        // sheet 形态给一个舒适的最小尺寸;内嵌在音阁段里则铺满父容器。
        .frame(minWidth: embedded ? nil : 380, idealWidth: embedded ? nil : 440,
               minHeight: embedded ? nil : 360, idealHeight: embedded ? nil : 520,
               maxHeight: embedded ? .infinity : nil)
        // sheet 不继承窗口的主题(见 `themedSheet` 注释);内嵌时已在窗口主题里,不重复指定。
        .preferredColorScheme(embedded ? nil : Theme.colorScheme(settings.themeMode))
        .onReceive(env.repository.biliAuthStore.$auth) { account in
            if auth != account {
                // 只有账号变化才重置分段。从 UP 主页返回时保留「我的关注」和搜索词。
                #if os(iOS)
                tab = 0
                #endif
                following = BiliFollowingList()
                followQuery = ""
                followingLoadingMore = false
                followingMoreFailed = false
                selectedUp = nil
            }
            auth = account
            if account != nil { showLoginDialog = false }
        }
        #if os(macOS)
        .onChange(of: tab) { value in
            if reading?.videoAccount == auth?.mid { reading?.videoTab = value }
        }
        #endif
        .task(id: auth?.mid) {
            #if os(macOS)
            tab = reading?.videoSection(account: env.repository.biliAuthStore.auth?.mid) ?? 0
            #endif
            if auth == nil {
                if hot.isEmpty { await loadHot() }
            } else if tab == 0 || feed.isEmpty {
                await reload()
            }
        }
        #if os(iOS)
        .toolbar {
            if embedded && selectedUp == nil {
                ToolbarItem(placement: .topBarTrailing) { accountButton }
            }
        }
        .sheet(isPresented: $showLoginDialog) { accountPanel }
        #else
        .toolbar {
            if embedded && columnActive {
                ToolbarItem(placement: .primaryAction) {
                    if let auth {
                        Menu {
                            Text(verbatim: auth.uname)
                            Button("退出登录", role: .destructive) { signOut() }
                        } label: {
                            Label(auth.uname, systemImage: "person.crop.circle.fill")
                        }
                        .help(Text(verbatim: auth.uname))
                    } else {
                        Button { showLoginDialog = true } label: {
                            Label("关联 B 站账号", systemImage: "person.crop.circle")
                        }.help("关联 B 站账号")
                    }
                }
            }
        }
        .sheet(isPresented: $showLoginDialog) { loginDialog }
        #endif
    }

    #if os(iOS)
    /// 两个入口共用账号管理。单独打开时不加载热门、关注或动态。
    private var accountPanel: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("关联后可查看哔哩哔哩的关注和投稿。收听播客无需登录。")
                        .font(.subheadline).foregroundStyle(.secondary)
                    if let auth {
                        Label("已关联", systemImage: "checkmark.circle")
                        BiliAccountIdentity(nickname: auth.uname, number: auth.mid)
                            .id(auth.mid)
                        Button("退出登录", role: .destructive) { signOut() }
                    } else {
                        Picker("", selection: $loginMode) {
                            Text("短信登录").tag(LoginMode.sms)
                            Text("扫码登录").tag(LoginMode.qr)
                        }
                        .pickerStyle(.segmented)
                        if loginMode == .qr {
                            loginPane
                        } else {
                            SmsLoginView { showLoginDialog = false }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .navigationTitle("哔哩哔哩账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") {
                        if embedded { showLoginDialog = false } else { dismiss() }
                    }
                }
            }
        }
    }
    #else
    /// 1.1.6:右上角入口弹的登录对话框,扫码 / 短信两个 tab。
    private var loginDialog: some View {
        VStack(spacing: 12) {
            HStack {
                Text(NSLocalizedString("关联 B 站账号", comment: ""))
                    .font(.headline)
                Spacer()
                Button { showLoginDialog = false } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("关闭"))
            }
            Picker("", selection: $loginMode) {
                Text(NSLocalizedString("扫码登录", comment: "")).tag(LoginMode.qr)
                Text(NSLocalizedString("短信登录", comment: "")).tag(LoginMode.sms)
            }
            .pickerStyle(.segmented)
            if loginMode == .qr {
                loginPane
            } else { SmsLoginView { showLoginDialog = false } }
        }
        .padding(16)
        .frame(minWidth: 360, idealWidth: 420, minHeight: 340, idealHeight: 440)
        .neutralInitialFocus()
        .preferredColorScheme(Theme.colorScheme(settings.themeMode))
    }

    #endif

    // MARK: - 扫码登录

    private var loginPane: some View {
        VStack(spacing: 14) {
            Text(NSLocalizedString("请用 B 站 App 扫描下方二维码", comment: ""))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let qr, let image = Self.qrImage(qr.url) {
                image
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 220, height: 220)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 8))
            } else {
                ProgressView()
                    .frame(width: 220, height: 220)
            }
            if !qrMessage.isEmpty {
                Text(qrMessage).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button(NSLocalizedString("刷新二维码", comment: "")) {
                    qrRefresh += 1
                }
                .disabled(qrLoading)
                if qrLoading { ProgressView().controlSize(.small) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: qrRefresh) {
            qrLoading = true
            qrMessage = ""
            qr = nil
            let code = await source.qrcodeGenerate()
            guard !Task.isCancelled else { return }
            qrLoading = false
            qr = code
            if code == nil { qrMessage = NSLocalizedString("登录失败，请重试", comment: "") }
        }
        .task(id: qr?.qrcodeKey) { await pollLoop() }
        .onDisappear { qr = nil }
    }

    /// 每 2 秒问一次。成功时 `qrcodePoll` 自己落凭证,这里只等 `@Published auth` 变。
    /// 过期不自动刷新 —— 让用户自己点那颗按钮,免得后台一直轮询。
    private func pollLoop() async {
        guard let key = qr?.qrcodeKey else { return }
        while !Task.isCancelled, env.repository.biliAuthStore.cookieHeader() == nil {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled, let current = qr?.qrcodeKey, current == key else { return }
            let result = await source.qrcodePoll(key)
            guard !Task.isCancelled, qr?.qrcodeKey == key else { return }
            switch result.state {
            case .waiting: qrMessage = NSLocalizedString("等待扫码", comment: "")
            case .scanned: qrMessage = NSLocalizedString("已扫码，请在 App 里确认", comment: "")
            case .expired:
                qrMessage = NSLocalizedString("二维码已过期，点此刷新", comment: "")
                qr = nil
                return
            case .success: return
            case .error:
                qrMessage = NSLocalizedString("登录失败，请重试", comment: "")
                return
            }
        }
    }

    // MARK: - 公开热门 / 搜索

    private func searchField(_ placeholder: String, text: Binding<String>, submit: @escaping () -> Void = {}) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .onSubmit(submit)
            if !text.wrappedValue.isEmpty {
                Button { text.wrappedValue = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("清除"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).stroke(.secondary.opacity(0.35)))
    }

    private var searchPane: some View {
        VStack(spacing: 8) {
            searchField(NSLocalizedString("搜索 B 站节目", comment: ""), text: $query) {
                Task { await doSearch(page: 1) }
            }
            episodeList(results, empty: searched
                ? NSLocalizedString("没有找到节目，换个关键词试试", comment: "")
                : NSLocalizedString("输入关键词搜索节目", comment: ""))
            if !results.isEmpty {
                Button(NSLocalizedString("加载更多", comment: "")) {
                    Task { await doSearch(page: page + 1) }
                }
                .disabled(busy)
            }
        }
    }

    private func loadHot() async {
        busy = true
        hot = await source.fetchPopular()
        busy = false
    }

    private func doSearch(page target: Int) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty || busy { return }
        busy = true
        let got = target == 1
            ? await env.repository.bilibili.searchEpisodes(q, page: 1)
            : await env.repository.searchMoreEpisodes(q, page: target)
        if target == 1 {
            results = got
            page = 1
        } else if !got.isEmpty {
            results.append(contentsOf: got)
            page = target
        }
        searched = true
        busy = false
    }

    // MARK: - 数据

    private func reload() async {
        guard env.repository.biliAuthStore.cookieHeader() != nil else { return }
        busy = true
        feedOffset = ""
        feedHasMore = false
        feedMoreFailed = false
        upPage = 1
        upHasMore = false
        upMoreFailed = false
        let a = await source.fetchFollowingFeedPage()
        guard !Task.isCancelled else { return }
        feed = a?.items ?? []
        feedOffset = a?.offset ?? ""
        feedHasMore = a?.hasMore ?? false
        busy = false
    }

    private func loadMoreFeed(force: Bool = false) async {
        guard !feedLoadingMore, feedHasMore else { return }
        if feedMoreFailed && !force { return }
        feedLoadingMore = true
        if let page = await source.fetchFollowingFeedPage(offset: feedOffset) {
            feed = BilibiliSource.appendUniqueEpisodes(feed, page.items)
            feedOffset = page.offset
            feedHasMore = page.hasMore && !page.items.isEmpty
            feedMoreFailed = false
        } else {
            feedMoreFailed = true
        }
        feedLoadingMore = false
    }

    @MainActor private func loadMoreFollowing(retry: Bool = false) async {
        guard let auth, env.repository.biliAuthStore.auth == auth,
              !followingLoadingMore, following.hasMore, retry || !followingMoreFailed else { return }
        followingLoadingMore = true
        followingMoreFailed = false
        let next = await source.fetchFollowings(pn: following.page + 1)
        guard env.repository.biliAuthStore.auth == auth else { return }
        followingLoadingMore = false
        guard !Task.isCancelled else { return }
        if let next, following.append(next) { return }
        followingMoreFailed = true
    }

    private func loadMoreUp(force: Bool = false) async {
        guard let up = selectedUp, !upLoadingMore, upHasMore else { return }
        if upMoreFailed && !force { return }
        upLoadingMore = true
        let next = upPage + 1
        let got = await source.fetchUpVideos(mid: up.mid, pn: next)
        guard selectedUp == up, !Task.isCancelled else { return }
        if let got {
            if !got.isEmpty {
                upVideos = BilibiliSource.appendUniqueEpisodes(upVideos, got)
                upPage = next
                upHasMore = got.count >= 30
            } else {
                upHasMore = false
            }
            upMoreFailed = false
        } else {
            upMoreFailed = true
        }
        upLoadingMore = false
    }

    private func openUp(_ up: BiliUser) async {
        selectedUp = up
        upLoadingMore = false
        busy = true
        upPage = 1
        upHasMore = false
        upMoreFailed = false
        upLoadFailed = false
        let first = await source.fetchUpVideos(mid: up.mid)
        guard !Task.isCancelled, selectedUp == up else { return }
        upVideos = first ?? []
        upLoadFailed = first == nil
        upHasMore = upVideos.count >= 30
        busy = false
    }

    // MARK: - 列表

    @ViewBuilder
    private func episodeList(_ list: [Episode], empty: String,
                             hasMore: Bool = false, loadingMore: Bool = false,
                             moreFailed: Bool = false,
                             onMore: (() -> Void)? = nil) -> some View {
        if busy && list.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if list.isEmpty {
            Text(empty).font(.subheadline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ModuleScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(list) { ep in
                        Button { player.playOrToggle(ep, queue: list) } label: {
                            HStack(spacing: 10) {
                                Text(ep.title).font(.subheadline).lineLimit(2)
                                Spacer()
                                Text(ep.podcastTitle).font(.caption).foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        #if os(macOS)
                        .libraryRow(ep.id)
                        #endif
                        Divider()
                    }
                    if let onMore, hasMore || loadingMore || moreFailed {
                        moreFooter(hasMore: hasMore, loading: loadingMore,
                                   failed: moreFailed, token: list.count, onMore: onMore)
                    }
                }
            }
            #if os(macOS)
            .libraryList(.videoFeed)
            #endif
        }
    }

    /// 列表底部的续页脚。`.id(token)` 让每次追加后重新出现并触发 `onAppear`,
    /// 滚到脚附近就自动拉下一页;失败停在这里给「重试」,避免网络抖动时反复空转。
    @ViewBuilder
    private func moreFooter(hasMore: Bool, loading: Bool, failed: Bool,
                            token: Int, onMore: @escaping () -> Void) -> some View {
        if loading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .id("loading-\(token)")
        } else if failed {
            Button(NSLocalizedString("重试", comment: "")) { onMore() }
                .buttonStyle(.borderless)
                .padding(.vertical, 10)
        } else if hasMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .id("more-\(token)")
                .onAppear { onMore() }
        }
    }

    private var followingList: some View {
        let term = followQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = following.matching(term)
        return VStack(spacing: 8) {
            searchField(NSLocalizedString("搜索已关注的 UP 主或 UID", comment: ""), text: $followQuery)
                .accessibilityIdentifier("bilibili.followSearch")
            if matches.isEmpty && !following.hasMore {
                Text(term.isEmpty ? NSLocalizedString("还没有关注任何账号", comment: "")
                                  : NSLocalizedString("关注列表中没有匹配的 UP 主", comment: ""))
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let list = followingRows(matches, filtering: !term.isEmpty)
                #if os(macOS)
                if term.isEmpty { list.libraryList(.following) } else { list.id(term) }
                #else
                list.id(term)
                #endif
            }
        }
        .task(id: followingMoreFailed ? nil : term) {
            // 搜索不依赖页脚可见性。更换关键词、切走或退出时停止续页。
            guard !term.isEmpty, !followingMoreFailed else { return }
            while following.hasMore && !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 300_000_000) } catch { return }
                if followingMoreFailed || auth == nil { return }
                await loadMoreFollowing()
            }
        }
    }

    @ViewBuilder private func creatorLink(_ up: BiliUser) -> some View {
        let label = HStack(spacing: 10) {
            Text(verbatim: up.uname).font(.subheadline).lineLimit(1)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
        .frame(minHeight: 44).contentShape(Rectangle())
        #if os(macOS)
        if embedded {
            NavigationLink(value: DesktopPage.creator(up)) { label }
        } else {
            Button { Task { await openUp(up) } } label: { label }
        }
        #else
        NavigationLink(value: up) { label }
        #endif
    }

    private func followingRows(_ matches: [BiliUser], filtering: Bool) -> some View {
        ModuleScrollView {
            LazyVStack(spacing: 8) {
                ForEach(matches) { up in
                    creatorLink(up)
                        .buttonStyle(.plain)
                    #if os(macOS)
                    .libraryRow(up.id)
                    #endif
                    Divider()
                }
                if following.hasMore {
                    moreFooter(hasMore: true,
                               loading: followingLoadingMore || (filtering && !followingMoreFailed),
                               failed: followingMoreFailed, token: following.page) {
                        Task { await loadMoreFollowing(retry: true) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func upPage(_ up: BiliUser) -> some View {
        if upLoadFailed && upVideos.isEmpty && !busy {
            Button(NSLocalizedString("重试", comment: "")) {
                Task { await openUp(up) }
            }
            .buttonStyle(.borderless)
        } else {
            episodeList(upVideos, empty: NSLocalizedString("没有动态", comment: ""),
                        hasMore: upHasMore, loadingMore: upLoadingMore, moreFailed: upMoreFailed,
                        onMore: { Task { await loadMoreUp(force: true) } })
        }
    }

    // MARK: - 二维码

    /// CoreImage 生成二维码。纠错等级 L —— 与另两端手写编码器同口径,
    /// 且登录 URL 不长,L 已经足够;等级越高码越密,小尺寸下反而难扫。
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

// 身份变动时由父级重建，默认界面与辅助树均不含数字 ID。
struct BiliAccountIdentity: View {
    let nickname: String
    let number: String
    @State private var showingDetails = false
    @State private var copied = false

    var body: some View {
        HStack {
            Text(verbatim: nickname).lineLimit(1)
                .accessibilityIdentifier("bilibili.nickname")
            if !number.isEmpty {
                Button("账号详情") {
                    copied = false
                    showingDetails = true
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("bilibili.details")
                .popover(isPresented: $showingDetails) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(verbatim: nickname).font(.headline)
                        Text(verbatim: "ID · " + number).monospacedDigit()
                            .accessibilityIdentifier("bilibili.number")
                        HStack {
                            Button {
                                #if os(macOS)
                                let board = NSPasteboard.general
                                board.clearContents()
                                copied = board.setString(number, forType: .string)
                                #else
                                UIPasteboard.general.string = number
                                copied = true
                                #endif
                            } label: {
                                Text(copied ? "已复制" : "复制账号 ID")
                            }
                            .accessibilityIdentifier("bilibili.copy")
                            Spacer()
                            Button("完成") { showingDetails = false }
                        }
                    }
                    .padding(20)
                    .frame(idealWidth: 300)
                    #if os(iOS)
                    .presentationDetents([.medium])
                    #else
                    .frame(width: 300)
                    .neutralInitialFocus()
                    #endif
                }
            }
        }
        .font(.callout)
        .onDisappear { showingDetails = false }
    }
}
