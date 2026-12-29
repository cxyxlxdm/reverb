import SwiftUI

/// 根视图:顶部工具栏内的 发现/追更/音阁 三格切换 + 齿轮设置,内容区填满窗口,
/// 底部常驻播放条(仅当有正在播放的内容)。使用 NavigationStack 让详情页原生推入。
struct RootView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var settings: SettingsStore
    @ObservedObject private var store = NavigationStore.shared
    @State private var navigation: DesktopNavigation
    @SceneStorage("navigation.selection") private var restored = ""
    @State private var windowNumber: Int?
    @State private var activeScene = ""
    private var layout: NavScene { store.value.visible(settings.radioEnabled) }
    init() {
        let radio = UserDefaults.standard.object(forKey: "radio_enabled") as? Bool ?? true
        _navigation = State(initialValue: DesktopNavigation(home: NavigationStore.shared.value.visible(radio).home))
    }
    /// 点 X 的粒子消散(三端同款,见 UI/DissolveParticles.swift):条子隐身但占位保留,
    /// 430ms 后才 close() —— 内容补位落在粒子散尽之后(参考视频的次序)。
    @State private var dissolveTick = 0
    @State private var dissolveRect = CGRect.zero
    @State private var barGhost = false
    // 播放条和卡片深链共用窗口内的播放器，不依赖播放条是否已经挂载。
    @State private var showPlayer = false

    var body: some View {
        DesktopFrame { windowContent }
    }

    private var windowContent: some View {
        ZStack {
        VStack(spacing: 0) {
            ZStack {
                ForEach(navigation.visited) { section in
                    column(section)
                }
            }
            .navigationTitle(navigation.detail.map { Text(verbatim: $0.title) }
                             ?? Text(verbatim: navigation.current.title(env)))
            .toolbar {
                ToolbarItem(placement: .principal) {
                    DesktopRoutePicker(items: layout.items, current: navigation.current) { navigation.select($0) }
                }
                ToolbarItem(placement: .primaryAction) { SettingsButton() }
            }

            if player.current != nil {
                // 点 X 走「粒子消散」:close() 延迟到散尽之后,这里的塌陷过渡发生在
                // 条子已经隐身时 —— 读出来只剩布局收拢,正好接在粒子之后。
                // 出现方向仍走这条 .animation(value:) 的反向弹出。
                Group {
                    Divider()
                    NowPlayingBar(
                        onExpand: { showPlayer = true },
                        onOpenChannel: { navigation.open($0) },
                        ghost: barGhost,
                        onDissolve: { rect in
                            dissolveRect = rect
                            dissolveTick += 1
                            barGhost = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                                player.close()
                                barGhost = false
                            }
                        })
                }
                .opacity(barGhost ? 0 : 1)
                .transition(AnyTransition.modifier(
                    active: CollapseModifier(collapsed: true),
                    identity: CollapseModifier(collapsed: false)
                ))
            }
        }
        // 粒子层:铺满全窗、声明在 VStack 之后(压过一切),碎片上飞不被裁。
        DissolveParticles(tick: dissolveTick, rect: dissolveRect,
                          primary: Theme.accent(settings.accentIndex))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .disabled(showPlayer)
        .accessibilityHidden(showPlayer)
        .overlay {
            if showPlayer {
                ZStack {
                    Color.black.opacity(0.24).onTapGesture { showPlayer = false }
                    PlayerView(onClose: { showPlayer = false }, onOpenChannel: { pod in
                        showPlayer = false
                        navigation.open(pod)
                    })
                    .environmentObject(env.transcripts)
                    .environmentObject(env.translator)
                    .accentColor(Theme.accent(settings.accentIndex))
                    .frame(width: 440)
                    .frame(maxHeight: 700)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .shadow(radius: 18, y: 6)
                    .padding(.vertical, 12)
                    .onExitCommand { showPlayer = false }
                }
            }
        }
        .onChange(of: player.current == nil) { empty in if empty { showPlayer = false } }
        // 「这一集暂时播不了」的一次性提示(H232)。挂在外壳而不是播放页:解析失败时
        // 播放页显示的仍是**上一集**,那条提示根本不该随它出现;桌面也没有 Toast 可用。
        .overlay(alignment: .top) { TopToast(text: player.notice) }
        // 应用内更新:每次启动自动查询一次发布页(只在这一棵树里 —— 未同意隐私政策时
        // `PrivacyGate` 根本不构建它,所以这条请求天然在同意之后)。`start()` 自带
        // 「每次进程只跑一次」的闸,分段切换导致的重建不会重复请求。
        .task { env.update.start() }
        .background(NavWindow { windowNumber = $0.windowNumber })
        .focusedSceneValue(\.routeMenu, RouteMenu(names: layout.items.map { $0.title(env) }, select: { index in
            if !showPlayer, layout.items.indices.contains(index), !(NSApp.keyWindow?.firstResponder is NSTextView) {
                navigation.select(layout.items[index])
            }
        }))
        .onAppear {
            let last = NavRoute(restored)
            if layout.items.contains(last), navigation.current != last { navigation.select(last) }
            activeScene = store.value.activeScene
        }
        .onChange(of: navigation.current) { restored = $0.id }
        .onChange(of: store.value) { value in
            navigation.reconcile(layout, reset: activeScene != value.activeScene)
            activeScene = value.activeScene
        }
        .onChange(of: settings.radioEnabled) { _ in navigation.reconcile(layout, reset: false) }
        .modifier(NavigationRemovalNotice(active: { windowNumber != nil && windowNumber == NavWindow.frontmost?.windowNumber }))
        .onReceive(NotificationCenter.default.publisher(for: NavigationStore.open)) { note in
            guard let route = note.object as? NavRoute, store.value.choices(settings.radioEnabled).contains(route),
                  let windowNumber, let window = NavWindow.frontmost, window.windowNumber == windowNumber
                  else { return }
            window.makeKeyAndOrderFront(nil)
            navigation.select(route)
        }
        // 全屏(尤其刘海屏)时用窗口底色铺满安全区,避免顶部菜单栏那条露出黑色背衬
        .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
        .tint(Theme.accent(settings.accentIndex))
        .preferredColorScheme(Theme.colorScheme(settings.themeMode))
        .neutralInitialFocus()
        // 「current 有无」翻转的统一动画源:驱动上面那条塌陷过渡(出现/消失两个方向),
        // 曲线与另两端收束 morph 的手感同档(欠阻尼小弹簧)。
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: player.current != nil)
        // 卡片点开:`reverb://player?id=<episodeId>`(scheme 在 Info.plist 的 CFBundleURLTypes 里声明)。
        // 系统投递先进 `DeepLinkInbox`(见 ReverbApp.swift 的 AppDelegate 与那里的实测注释);
        // 这里接两路:后续到达走订阅,「RootView 还没出现就投递」的那次由 onAppear 取走。
        .onReceive(DeepLinkInbox.shared.$arrival.compactMap { $0 }) { _ in
            // 走 takePending 而不是直接用发布值:不清空的话,下一次 onAppear
            // (换语言会重建这棵树)会把同一条旧深链再执行一遍。
            if let url = DeepLinkInbox.shared.takePending() { openFromWidget(url) }
        }
        .onAppear {
            if let url = DeepLinkInbox.shared.takePending() { openFromWidget(url) }
        }
    }

    private func column(_ section: DesktopNavigation.Section) -> some View {
        let active = navigation.current == section
        let path = $navigation[section]
        return NavigationStack(path: path) {
            Group {
                switch section {
                case .discover:
                    DiscoverView(active: active && navigation[section].isEmpty && !showPlayer)
                case .inbox: InboxView { navigation.showDiscovery() }
                case .library: LibraryView(path: path)
                default: DesktopDestination(route: section)
                }
            }
            .navigationDestination(for: DesktopPage.self) { page in
                Group {
                    switch page {
                    case .podcast(let podcast): PodcastDetailView(podcast: podcast)
                    case .listenStats: ListenStatsView()
                    case .creator(let up): BilibiliFollowSheet(embedded: true, profile: up)
                    case .music(let destination): MusicDiscovery(root: destination)
                    }
                }
                .navigationBarBackButtonHidden(!active)
            }
        }
        .environment(\.columnActive, active)
        .opacity(active ? 1 : 0)
        .disabled(!active)
        .allowsHitTesting(active)
        .accessibilityHidden(!active)
    }

    /// 卡片深链:**只装载不播放** —— 冷启动时当前集可能还不是卡片那条,所以要显式 `prepare`
    /// (与 iOS / Android 的 `EXTRA_OPEN_EPISODE` 同一条理由,见 PlayerController.prepare)。
    /// 重复到达无副作用:`prepare` 自带同 id 短路,`showPlayer` 是幂等的置位。
    private func openFromWidget(_ url: URL) {
        guard url.scheme == "reverb", url.host == "player" else { return }
        let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "id" }?.value ?? ""
        if !id.isEmpty, player.current?.id != id,
           let ep = env.history.history.first(where: { $0.episode.id == id })?.episode {
            player.prepare(ep)
        }
        showPlayer = true
    }
}

/// 播放条的塌陷形状:收到高度 0 + 裁剪 + 淡出。挂法见 `RootView` 那条 transition 注释。
private struct CollapseModifier: ViewModifier {
    let collapsed: Bool
    func body(content: Content) -> some View {
        if collapsed {
            content.frame(height: 0).clipped().opacity(0)
        } else {
            content
        }
    }
}

/// 齿轮设置按钮:macOS 14+ 用 SettingsLink,否则回退到打开设置窗口的 AppKit 动作。
struct SettingsButton: View {
    var body: some View {
        Group {
            if #available(macOS 14.0, *) {
                SettingsLink {
                    Image(systemName: "gearshape")
                }
            } else {
                Button {
                    openSettingsLegacy()
                } label: {
                    Image(systemName: "gearshape")
                }
            }
        }
        .help("设置")
    }

    private func openSettingsLegacy() {
        // Ventura 起为 showSettingsWindow:,更早为 showPreferencesWindow:。
        if !NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}
