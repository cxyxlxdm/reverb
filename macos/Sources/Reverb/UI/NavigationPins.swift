import SwiftUI

struct NavigationPin: View {
    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var settings: SettingsStore
    @ObservedObject private var store = NavigationStore.shared
    @State private var replacing = false
    @State private var unpin = false
    @State private var ask = false
    @State private var failed = false
    @State private var baseline: NavigationLayout?
    let route: NavRoute
    var rename: (() -> Void)?
    private var current: NavScene { store.value.visible(settings.radioEnabled) }
    private var pinned: Bool { current.items.contains(route) }

    private func save(_ edit: (inout NavScene) -> Void) -> Bool {
        guard var draft = baseline, draft.permits(route) else { failed = true; return false }
        var scene = draft.visible(settings.radioEnabled)
        edit(&scene)
        draft.scene = scene
        do {
            if route.module == "music" { try MusicShelf.shared.persistIDs() }
            try store.commit(draft)
            baseline = store.value
            return true
        } catch { failed = true; return false }
    }
    private func pin(_ old: NavRoute? = nil) {
        if save({ $0.add(route, replacing: old) }) { ask = current.home != route }
    }
    var body: some View {
        Menu {
            Button {
                baseline = store.value
                if pinned { unpin = true }
                else if current.items.count == 5 { replacing = true }
                else { pin() }
            } label: {
                if pinned { Label("已固定到主导航", systemImage: "checkmark") }
                else { Label("固定到主导航", systemImage: "pin") }
            }.disabled(pinned && current.items.count == 1)
            if pinned && current.home != route {
                Button("设为启动页") { baseline = store.value; ask = true }
            }
            if let rename { Button("重命名", action: rename) }
        } label: {
            Image(systemName: pinned ? "pin.fill" : "ellipsis.circle")
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(pinned ? Text("已固定到主导航") : Text("固定到主导航"))
        .confirmationDialog("选择要替换的入口", isPresented: $replacing, titleVisibility: .visible) {
            ForEach(current.items) { old in
                Button((old == current.home ? NSLocalizedString("启动页", comment: "") + " · " : "") + old.title(env)) { pin(old) }
            }
        }
        .alert("移出导航", isPresented: $unpin) {
            Button("移出导航", role: .destructive) { _ = save { $0.remove(route) } }
            Button("取消", role: .cancel) {}
        }
        .alert("设为启动页", isPresented: $ask) {
            Button("设为启动页") { _ = save { $0.home = route } }
            Button("取消", role: .cancel) {}
        }
        .alert("布局未保存", isPresented: $failed) { Button("取消", role: .cancel) {} }
    }
}

struct PinnedDestination: View {
    let route: NavRoute
    @EnvironmentObject private var env: AppEnvironment
    #if os(macOS)
    @Environment(\.columnActive) private var columnActive
    #endif
    @ObservedObject private var shelf = MusicShelf.shared
    @State private var local: [String: Episode] = [:]
    @State private var reload = 0
    @State private var loading = true
    private var retry: some View {
        VStack {
            Text("暂时无法打开此入口").foregroundStyle(.secondary)
            Button("重试") {
                if route.id.hasPrefix("playlist:") && shelf.data.name(for: route) == nil { shelf.retry(route) }
                reload += 1
            }
        }.padding()
    }

    var body: some View {
        Group {
            if route.module == "music", let name = shelf.data.name(for: route) {
                let ids = shelf.data.lists[name] ?? []
                let items = ids.compactMap { local[$0] ?? shelf.data.episode($0) }
                VStack {
                    if loading { ProgressView() }
                    else if ids.count != items.count { retry }
                    MusicTrackList(items: items)
                }
                #if os(iOS)
                .navigationTitle(Text(verbatim: name))
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { NavigationPin(route: route) }
                }
                #else
                // 窗口标题已显示歌单名，隐藏列不能向当前窗口提供操作。
                .toolbar {
                    if columnActive {
                        ToolbarItem(placement: .primaryAction) { NavigationPin(route: route) }
                    }
                }
                #endif
            } else if let channel = env.subscriptions.subscriptions.first(where: { NavRoute.channel($0.id) == route }) {
                PodcastDetailView(podcast: channel)
            } else { retry }
        }
        .task(id: reload) {
            guard route.module == "music" else { return }
            loading = true
            let tracks = await Task.detached { LocalMusic.scan().map(LocalMusic.episode) }.value
            guard !Task.isCancelled else { return }
            local = Dictionary(tracks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            loading = false
        }
    }
}
