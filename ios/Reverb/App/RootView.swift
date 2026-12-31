import SwiftUI
import UIKit

/// 根视图:五格 Tab(发现 / 电台 / 追更 / 音阁 / 设置),每格自带 `NavigationStack`。
/// 迷你播放条挂在内容底部、Tab 栏之上;点开是全屏播放页。
struct RootView: View {
    typealias Tab = NavRoute

    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var env: AppEnvironment

    @State private var tab: Tab = .discover
    @State private var showPlayer = false
    @ObservedObject private var store = NavigationStore.shared
    @State private var paths: [Tab: NavigationPath] = [:]
    @State private var modal: Tab?
    @State private var temporaryPlayer = false
    @State private var temporaryPath = NavigationPath()
    @Environment(\.horizontalSizeClass) private var widthClass
    private var layout: NavScene { store.value.visible(settings.radioEnabled) }
    private func path(_ route: Tab) -> Binding<NavigationPath> {
        Binding(get: { paths[route] ?? NavigationPath() }, set: { paths[route] = $0 })
    }
    /// 双击底部 tab 回顶:每一格自己一个计数器,改哪个就只让哪一页滚。
    /// 为什么不用"滚到第 0 项"的共享状态:三页各有一批滚动容器(音阁各子页独立),
    /// 由各页按自己当前那一段去解释这个数,外壳不掺和(与 Android 三个 token 同形)。
    @State private var discoverTopToken = 0
    @State private var inboxTopToken = 0
    @State private var libraryTopToken = 0
    @State private var moduleTopTokens: [Tab: Int] = [:]

    init() {
        let radio = UserDefaults.standard.object(forKey: "radio_enabled") as? Bool ?? true
        _tab = State(initialValue: NavigationStore.shared.value.visible(radio).home)
        #if DEBUG
        // 模拟器上没有可用的点击注入工具(Xcode 27 不再带 Simulator.app),
        // 所以留两个 Debug 启动参数给验收用,Release / TestFlight 里不存在:
        // `-start-tab settings` / `-open-player`。
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-start-tab"), i + 1 < args.count {
            switch args[i + 1] {
            case "discover": _tab = State(initialValue: .discover)
            case "radio": _tab = State(initialValue: .radio)
            case "inbox": _tab = State(initialValue: .inbox)
            case "library": _tab = State(initialValue: .library)
            case "settings": _tab = State(initialValue: .settings)
            default: break
            }
        }
        _showPlayer = State(initialValue: args.contains("-open-player"))
        #endif
    }

    @ViewBuilder private func page(_ route: Tab, playerSheet: Binding<Bool>) -> some View {
        switch route {
        case .discover:
            DiscoverView(scrollTopToken: discoverTopToken, active: tab == .discover && path(route).wrappedValue.isEmpty && !showPlayer)
        case .inbox: InboxView(scrollTopToken: inboxTopToken)
        case .radio: RadioView()
        case .library:
            LibraryView(scrollTopToken: libraryTopToken)
                .navigationDestination(for: LibrarySection.self) { section in
                    LibrarySectionView(section: section, scrollTopToken: libraryTopToken)
                        .toolbarTitleDisplayMode(.inline)
                        .miniPlayerInset(player: player, showPlayer: playerSheet)
                }
        case .settings: SettingsView()
        default:
            if route.validObject { PinnedDestination(route: route) }
            else if let section = LibrarySection.allCases.first(where: { String(describing: $0) == route.id }) {
                LibrarySectionView(section: section, scrollTopToken: moduleTopTokens[route, default: 0])
            } else { Text("暂时无法打开此入口") }
        }
    }
    private func reselect(_ route: Tab) {
        if !path(route).wrappedValue.isEmpty { paths[route] = NavigationPath(); return }
        switch route {
        case .discover: discoverTopToken += 1
        case .inbox: inboxTopToken += 1
        case .library: libraryTopToken += 1
        default: moduleTopTokens[route, default: 0] += 1
        }
    }
    private var tabs: some View {
        TabView(selection: $tab) {
            ForEach(layout.items) { route in
                TabRoot(path: path(route), showPlayer: $showPlayer) {
                    // 标题层级取决于入口，同一模块也能作为音阁子页打开。
                    page(route, playerSheet: $showPlayer)
                        .toolbarTitleDisplayMode(.inlineLarge)
                        .toolbar {
                            if !layout.items.contains(.settings) {
                                ToolbarItem(placement: .topBarLeading) {
                                    Button { modal = .settings } label: { Label("设置", systemImage: "gearshape") }
                                }
                            }
                        }
                }
                .tabItem { Label(route.title(env), systemImage: route.symbol) }
                .tag(route)
            }
        }
    }

    var body: some View {
        Group {
            if #available(iOS 18, *), widthClass == .regular {
                tabs.tabViewStyle(.sidebarAdaptable)
            } else {
                tabs.background {
                    TabBarDoubleTapProbe { index in
                        if layout.items.indices.contains(index) { reselect(layout.items[index]) }
                    }
                }
            }
        }
        .sheet(item: $modal, onDismiss: { temporaryPath = NavigationPath(); temporaryPlayer = false }) { route in
            TabRoot(path: $temporaryPath, showPlayer: $temporaryPlayer) {
                page(route, playerSheet: $temporaryPlayer)
                    .toolbarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("完成") { modal = nil }
                        }
                    }
            }
            // 临时入口已经占用根视图的呈现层，播放器须从该入口展开。
            .fullScreenCover(isPresented: $temporaryPlayer) { PlayerView() }
        }
        .modifier(NavigationRemovalNotice())
        .onReceive(NotificationCenter.default.publisher(for: NavigationStore.open)) { note in
            guard let route = note.object as? Tab, store.value.choices(settings.radioEnabled).contains(route) else { return }
            if layout.items.contains(route) { modal = nil; tab = route }
            else { temporaryPath = NavigationPath(); modal = route }
        }
        .onChange(of: store.value) { old, new in
            paths = paths.filter { layout.items.contains($0.key) }
            if old.activeScene != new.activeScene || !layout.items.contains(tab) {
                tab = layout.home
                paths[tab] = NavigationPath()
                modal = nil
            }
        }
        .tint(Theme.accent(settings.accentIndex))
        .preferredColorScheme(Theme.colorScheme(settings.themeMode))
        // 在同一张设置页里关掉电台:如果正停在那一格,切回发现。
        .onChange(of: settings.radioEnabled) { on in
            if !on && tab == .radio { tab = layout.home }
        }
        // 字号:手机端沿用 Android / 鸿蒙那四档(0.85 / 1.0 / 1.15 / 1.3)。
        // SwiftUI 没有任意倍率的全局字号,只能映射到最接近的 `DynamicTypeSize`;
        // 「标准」不施加约束 ⇒ 跟随系统辅助功能字号,这是 iOS 用户预期内的行为。
        .dynamicTypeSize(FontScale.dynamicTypeSize(settings.fontScale))
        .overlay(alignment: .top) {
            TopToast(text: env.toast.text)
                .animation(.spring(response: 0.3, dampingFraction: 0.85), value: env.toast.text)
        }
        .overlay(alignment: .bottom) {
            if let point = player.episodeReturn, !showPlayer {
                EpisodeReturnButton(point: point).padding(.bottom, 168)
            } else if let undo = player.undoClose {
                HStack(spacing: 16) {
                    Text("已关闭播放器")
                    Button(action: undo) {
                        Text("撤销").fontWeight(.semibold).underline()
                            .foregroundStyle(.primary)
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18).background(.regularMaterial, in: Capsule())
                .padding(.bottom, 76)
            }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(settings)
                .environmentObject(player)
        }
        // 卡片深链 `reverb://player[?id=…]`。接收点在 `ReverbApp` 的 `.onOpenURL`(同意门外),
        // 这里只消费 `DeepLinkInbox`:后续到达走订阅,「RootView 还没出现就投递」的那次
        // 由 onAppear 取走(与 macOS 同形,见 H249)。
        .onReceive(DeepLinkInbox.shared.$arrival.compactMap { $0 }) { _ in
            if let url = DeepLinkInbox.shared.takePending() { openFromWidget(url) }
        }
        .onAppear {
            if let url = DeepLinkInbox.shared.takePending() { openFromWidget(url) }
        }
    }

    /// 带 id 时先按历史装载成暂停态再开播放页 —— 与 Android 的 `EXTRA_OPEN_EPISODE` 同一条:
    /// **不自动播放**。重复到达无副作用:`prepare` 同 id 短路,`showPlayer` 是幂等置位。
    private func openFromWidget(_ url: URL) {
        guard url.scheme == "reverb", url.host == "player" else { return }
        let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "id" }?.value ?? ""
        if !id.isEmpty, player.current?.id != id,
           let ep = env.history.history.first(where: { $0.episode.id == id })?.episode {
            player.prepare(ep)
        }
        if modal != nil { temporaryPlayer = true } else { showPlayer = true }
    }
}

/// 四档字号的映射表。数值与 Android `SettingsStore.FONT_SCALES` / 鸿蒙 `Theme.FONT_SCALES`
/// 逐项相同,但 iOS 只能落到离散的 `DynamicTypeSize` 上 —— 两边都是「同一档叫法、最接近的倍率」,
/// 不承诺逐像素一致(见 `docs/FEATURES.md` 字号那一行)。
enum FontScale {
    static let scales: [Double] = [0.85, 1.0, 1.15, 1.3]
    static let labels = ["小", "标准", "大", "特大"]

    static func index(for scale: Double) -> Int {
        var best = 1
        var diff = Double.greatestFiniteMagnitude
        for (i, s) in scales.enumerated() {
            let d = abs(s - scale)
            if d < diff { diff = d; best = i }
        }
        return best
    }

    static func dynamicTypeSize(_ scale: Double) -> DynamicTypeSize {
        switch index(for: scale) {
        case 0: return .small      // ≈0.88
        case 2: return .xLarge     // ≈1.12
        case 3: return .xxxLarge   // ≈1.35(最接近 1.3 的一档)
        default: return .large     // 系统默认,跟随辅助功能设置
        }
    }
}

// 推入音阁子页后，根页面的 safeAreaInset 不会随导航栈显示。
private extension View {
    func miniPlayerInset(player: PlayerController, showPlayer: Binding<Bool>) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if player.current != nil {
                MiniPlayer { showPlayer.wrappedValue = true }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

/// 每格 Tab 的外壳:导航栈 + 频道页目的地 + 底部迷你播放条。
private struct TabRoot<Content: View>: View {
    @Binding var path: NavigationPath
    @Binding var showPlayer: Bool
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack(path: $path) {
            content()
                .navigationDestination(for: BiliUser.self) { up in
                    BilibiliFollowSheet(embedded: true, profile: up)
                        .navigationTitle(Text(verbatim: up.uname))
                        .navigationBarTitleDisplayMode(.inline)
                        .miniPlayerInset(player: player, showPlayer: $showPlayer)
                }
                .navigationDestination(for: MusicDestination.self) { destination in
                    MusicDiscovery(root: destination)
                        .navigationTitle(Text(verbatim: destination.title))
                        .navigationBarTitleDisplayMode(.inline)
                        .miniPlayerInset(player: player, showPlayer: $showPlayer)
                }
                .navigationDestination(for: Podcast.self) { PodcastDetailView(podcast: $0) }
                .miniPlayerInset(player: player, showPlayer: $showPlayer)
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: player.current != nil)
        .tint(Theme.accent(settings.accentIndex))
    }
}

/**
 双击底部 tab 的探针。
 
 为什么必须走 UIKit 这一层:SwiftUI 的 `TabView` 只在**真的换格**时触发 `selection` 变化,
 点当前这颗 tab 没有任何回调 —— 与 Android `GlassNavBar`(点已选中的那颗不走 `onSelect`)
 和鸿蒙 `onTabBarClick`(@since 6.0.0 才提供原始点击)是同一条限制。三端都只能自己在
 底栏层接一次点击。
 
 探针本身宽高 0、不绘制:它存在的唯一目的是拿到窗口里的 `UITabBar`,在上面装一个
 **两击**手势(`numberOfTapsRequired = 2`,系统自己按双击间隔判时,与 Android/鸿蒙那个 380ms
 窗口等价)。`cancelsTouchesInView` 与 `delaysTouchesEnded` 都关掉 —— 第一下必须照常切格,
 不能被"等第二下"拖慢。
 
 哪个格子被点:按 `bounds.width / items.count` 等分算。⚠️ 不要去遍历 `subviews` 找
 `UITabBarButton` 的 frame:那要按私有类名匹配,系统一改名就静默失效;系统 tab 栏的格子
 本来就是等分的,等分法只依赖公开 API。
 */
private struct TabBarDoubleTapProbe: UIViewRepresentable {
    let onDoubleTap: (Int) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.onDoubleTap = onDoubleTap
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.onDoubleTap = onDoubleTap
    }

    final class ProbeView: UIView {
        var onDoubleTap: ((Int) -> Void)?
        /// 已经装过手势的那一条 tab 栏。换窗口/换控制器时重装,同一根不重复装。
        private weak var observedBar: UITabBar?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            attachIfNeeded()
        }

        /// `didMoveToWindow` 可能早于 SwiftUI 建出 `UITabBarController`,所以布局期再试一次;
        /// `observedBar` 那层判断保证反复调用只装一次。
        override func layoutSubviews() {
            super.layoutSubviews()
            attachIfNeeded()
        }

        private func attachIfNeeded() {
            guard let root = window?.rootViewController,
                  let tabs = Self.findTabBarController(in: root) else { return }
            let bar = tabs.tabBar
            guard bar !== observedBar else { return }
            let tap = UITapGestureRecognizer(target: self, action: #selector(handle(_:)))
            tap.numberOfTapsRequired = 2
            tap.cancelsTouchesInView = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            bar.addGestureRecognizer(tap)
            observedBar = bar
            // 挂没挂上是这条功能唯一「看不见」的一步(真触摸没法自动注入),留一行日志给验收。
            Log.i("TabBar", "双击回顶探针已挂上 items=\(bar.items?.count ?? 0)")
        }

        @objc private func handle(_ gesture: UITapGestureRecognizer) {
            guard let bar = observedBar, let items = bar.items, !items.isEmpty else { return }
            let point = gesture.location(in: bar)
            guard bar.bounds.width > 0 else { return }
            let slice = bar.bounds.width / CGFloat(items.count)
            let index = min(max(Int(point.x / slice), 0), items.count - 1)
            Log.i("TabBar", "双击 tab idx=\(index) → 回顶")
            onDoubleTap?(index)
        }

        private static func findTabBarController(in vc: UIViewController) -> UITabBarController? {
            if let tabs = vc as? UITabBarController { return tabs }
            for child in vc.children {
                if let found = findTabBarController(in: child) { return found }
            }
            if let presented = vc.presentedViewController {
                return findTabBarController(in: presented)
            }
            return nil
        }
    }
}

extension TabBarDoubleTapProbe.ProbeView: UIGestureRecognizerDelegate {
    /// 与 tab 栏自己的点击处理并存:两击被识别时也不抢掉系统的选中逻辑。
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
