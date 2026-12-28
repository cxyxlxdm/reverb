import SwiftUI

extension NavRoute {
    var caption: String {
        switch module {
        case "discover": return "发现"
        case "inbox": return "追更"
        case "library": return "音阁"
        case "settings": return "设置"
        case "music": return "音乐"
        case "radio": return "直播电台"
        case "bilibili": return "哔哩哔哩"
        case "subscriptions": return "订阅"
        case "queue": return "待播"
        case "history": return "历史"
        case "notes": return "批注"
        case "downloads": return "下载"
        default: return "暂时无法打开此入口"
        }
    }
    var symbol: String {
        switch module {
        case "discover": return "sparkles"
        case "inbox": return "tray.full"
        case "settings": return "gearshape"
        case "music": return validObject ? "music.note.list" : "music.note"
        case "radio": return "radio"
        case "bilibili": return "play.rectangle"
        case "subscriptions": return validObject ? "antenna.radiowaves.left.and.right" : "square.stack"
        case "queue": return "list.bullet"
        case "history": return "clock.arrow.circlepath"
        case "notes": return "square.and.pencil"
        case "downloads": return "arrow.down.to.line"
        default: return "books.vertical"
        }
    }
    @MainActor func title(_ env: AppEnvironment) -> String {
        if validObject {
            if module == "music" { return MusicShelf.shared.data.name(for: self) ?? NSLocalizedString("歌单", comment: "") }
            return env.subscriptions.subscriptions.first { NavRoute.channel($0.id) == self }?.title
                ?? NSLocalizedString("频道", comment: "")
        }
        return NSLocalizedString(caption, comment: "")
    }
}

extension NavigationLayout {
    func visible(_ radio: Bool) -> NavScene {
        var result = scene
        result.repair { permits($0) && (radio || $0 != .radio) }
        return result
    }
    func choices(_ radio: Bool) -> [NavRoute] {
        var options = NavRoute.builtins
        #if os(iOS)
        options.append(.settings)
        #endif
        return options.filter { permits($0) && (radio || $0 != .radio) }
    }
}

extension NavigationStore {
    static let open = Notification.Name("ReverbOpenNavigationTarget")
    static let titles = ["日常", "通勤", "睡前"]
}

// 仅在清理引用成功后反馈受影响的场景。事件不落盘，不在重启时重放。
struct NavigationRemovalNotice: ViewModifier {
    var active: () -> Bool = { true }
    @State private var message = ""
    @State private var sequence = 0

    func body(content: Content) -> some View {
        content
            .onReceive(NavigationStore.shared.removedFromScenes) { scenes in
                guard active() else { return }
                let labels = NavigationLayout.names.enumerated().compactMap { index, key in
                    scenes.contains(key) ? NSLocalizedString(NavigationStore.titles[index], comment: "") : nil
                }
                message = NSLocalizedString("移出导航", comment: "") + " · " + labels.formatted()
                sequence += 1
            }
            .overlay(alignment: .top) {
                if !message.isEmpty {
                    Text(verbatim: message).font(.callout)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                        .padding().allowsHitTesting(false)
                }
            }
            .task(id: sequence) {
                guard !message.isEmpty else { return }
                do { try await Task.sleep(nanoseconds: 3_000_000_000); message = "" } catch {}
            }
    }
}

struct NavigationPreferences: View {
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var env: AppEnvironment
    @ObservedObject private var store = NavigationStore.shared
    @State private var editor = false
    @State private var confirmReset = false
    @State private var failed = false

    var body: some View {
        Section("自定义导航") {
            HStack {
                ForEach(Array(NavigationLayout.names.enumerated()), id: \.element) { index, key in
                    Button {
                        var draft = store.value
                        guard key != draft.activeScene else { return }
                        draft.activeScene = key
                        do { try store.commit(draft) } catch { failed = true }
                    } label: {
                        Text(LocalizedStringKey(NavigationStore.titles[index]))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.accentColor.opacity(key == store.value.activeScene ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(.borderless).accessibilityAddTraits(key == store.value.activeScene ? .isSelected : [])
                }
            }
            Button { editor = true } label: { Label("自定义导航", systemImage: "slider.horizontal.3") }
                .accessibilityIdentifier("navigation.editor")
                .sheet(isPresented: $editor) { NavigationEditor(layout: store.value, radio: settings.radioEnabled) }
            Menu {
                ForEach(store.value.choices(settings.radioEnabled)) { route in
                    Button { NotificationCenter.default.post(name: NavigationStore.open, object: route) } label: {
                        Label(route.title(env), systemImage: route.symbol)
                    }
                }
            } label: { Label("全部入口", systemImage: "square.grid.2x2") }
            if store.problem != nil {
                Text("布局无法读取，正在使用备用布局")
                Button("重新载入") { store.reload() }
            }
            if failed { Text("布局未保存").foregroundStyle(.red) }
            Button("重置全部布局") { confirmReset = true }
                .confirmationDialog("重置全部布局", isPresented: $confirmReset) {
                    Button("重置全部布局", role: .destructive) {
                        do { try store.commit(store.value, reset: true); failed = false } catch { failed = true }
                    }
                }
        }
    }
}

struct NavigationEditor: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = NavigationStore.shared
    @State private var baseline: NavigationLayout
    @State private var draft: NavScene
    @State private var original: NavScene
    @State private var undo: [NavScene] = []
    // 拖放只携带本轮随机标记和序号，不把资料标识暴露给其他应用。
    @State private var dragSession = UUID().uuidString
    @State private var replacing: NavRoute?
    @State private var discarding = false
    @State private var failed = false
    @State private var conflict = false
    let radio: Bool

    init(layout: NavigationLayout, radio: Bool) {
        self.radio = radio
        _baseline = State(initialValue: layout)
        _draft = State(initialValue: layout.visible(radio))
        _original = State(initialValue: layout.visible(radio))
    }
    private func change(_ fn: (inout NavScene) -> Void) {
        var next = draft
        fn(&next)
        if next != draft { undo.append(draft); draft = next }
    }
    private func save() {
        var next = baseline
        next.scene = draft
        do { try store.commit(next); dismiss() }
        catch NavigationStore.Problem.conflict { conflict = true }
        catch NavigationStore.Problem.newer { conflict = true }
        catch { failed = true }
    }
    private var presets: [[NavRoute]] {
        [[.music, .inbox, .discover, .library], [.inbox, .discover, .library], [.inbox, .music], NavigationLayout.classic]
    }
    private var templates: some View {
        HStack {
            ForEach(0..<4, id: \.self) { i in
                Button(LocalizedStringKey(["音乐优先","播客优先","极简","经典"][i])) {
                    change { scene in
                        let list = presets[i].filter { baseline.choices(radio).contains($0) }
                        scene = NavScene(items: list, home: list[0], musicLanding: i == 0 ? "mine" : "last")
                    }
                }
                .accessibilityIdentifier("template.\(i)")
            }
        }.buttonStyle(.bordered)
    }

    @ViewBuilder private func item(_ target: NavRoute, index: Int) -> some View {
        HStack(spacing: 0) {
            Image(systemName: "line.3.horizontal")
                .frame(width: touch, height: touch).contentShape(Rectangle())
                .draggable(dragSession + "/" + String(index)).accessibilityLabel(Text("拖动排序"))
            Text(verbatim: target.title(env)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityValue("\(index + 1) / \(draft.items.count)")
            action("设为启动页", draft.home == target ? "house.fill" : "house") { change { $0.home = target } }
                .accessibilityAddTraits(draft.home == target ? .isSelected : [])
            action("上移", "chevron.up") { change { $0.move(target, to: index - 1) } }.disabled(index == 0)
            action("下移", "chevron.down") { change { $0.move(target, to: index + 1) } }.disabled(index == draft.items.count - 1)
            action("移出导航", "minus.circle") { change { $0.remove(target) } }.disabled(draft.items.count == 1)
        }
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first, id.hasPrefix(dragSession + "/"),
                  let from = Int(id.dropFirst(dragSession.count + 1)), draft.items.indices.contains(from) else { return false }
            let route = draft.items[from]
            change { $0.move(route, to: index) }
            return true
        }
    }
    private var touch: CGFloat {
        #if os(macOS)
        32
        #else
        44
        #endif
    }
    private func action(_ label: LocalizedStringKey, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: symbol).frame(width: touch, height: touch).contentShape(Rectangle())
        }.buttonStyle(.borderless).accessibilityLabel(Text(label)).help(Text(label))
    }
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button("取消") { if draft != original { discarding = true } else { dismiss() } }
                Spacer()
                Text("自定义导航").font(.headline)
                Spacer()
                Button("撤销") { if let last = undo.popLast() { draft = last } }.disabled(undo.isEmpty)
            }
            Divider()
            ScrollView {
                VStack(spacing: 12) {
                    templates
                    HStack {
                        ForEach(draft.items) { route in
                            Button { change { $0.home = route } } label: {
                                VStack {
                                    Image(systemName: route.symbol)
                                    Text(verbatim: route.title(env)).font(.caption).lineLimit(2)
                                }.frame(maxWidth: .infinity, minHeight: 58)
                            }.buttonStyle(.plain)
                            .background(Color.accentColor.opacity(route == draft.home ? 0.17 : 0), in: Capsule())
                        }
                    }
                    ForEach(Array(draft.items.enumerated()), id: \.element) { index, route in
                        item(route, index: index)
                    }
                    Divider()
                    Picker("音乐首选页", selection: Binding(get: { draft.musicLanding }, set: { value in change { $0.musicLanding = value } })) {
                        Text("上次停留").tag("last")
                        Text("在线").tag("online")
                        Text("本地").tag("local")
                        Text("我的音乐").tag("mine")
                    }.disabled(!baseline.permits(.music))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))]) {
                        ForEach(baseline.choices(radio).filter { !draft.items.contains($0) }) { route in
                            Button {
                                if draft.items.count == 5 { replacing = route }
                                else { change { $0.add(route) } }
                            } label: {
                                Label(route.title(env), systemImage: "plus").frame(minHeight: touch)
                            }.buttonStyle(.bordered)
                        }
                    }
                }.padding(.horizontal, 2)
            }
            Divider()
            if conflict {
                Text("布局已更新，请重新载入")
                Button("重新载入") {
                    store.reload()
                    baseline = store.value
                    original = baseline.visible(radio)
                    draft = original
                    undo = []
                    conflict = false
                }
            }
            if failed { Text("布局未保存").foregroundStyle(.red) }
            HStack {
                Label("启动页", systemImage: "house.fill")
                Text(verbatim: draft.home.title(env)).lineLimit(1)
                Spacer()
                Button(action: save) { Text(failed ? "重试" : "保存布局").frame(minHeight: touch) }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("navigation.save")
            }
        }.padding()
        #if os(macOS)
        .frame(width: 510, height: 510)
        #endif
        #if os(iOS)
        .background(NavigationDismissGuard(dirty: draft != original) { discarding = true })
        #else
        .interactiveDismissDisabled(draft != original)
        #endif
        // iOS 的弹出菜单可能隐藏取消项，草稿确认需要同时展示两个选择。
        .alert("放弃修改", isPresented: $discarding) {
            Button("放弃修改", role: .destructive) { dismiss() }
            Button("继续编辑", role: .cancel) {}
        }
        .confirmationDialog("选择要替换的入口", isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }), titleVisibility: .visible, presenting: replacing) { target in
            ForEach(draft.items) { old in
                Button((old == draft.home ? "⌂ " : "") + old.title(env)) { change { $0.add(target, replacing: old) } }
            }
        }
    }
}

struct ModuleSwitches: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var player: PlayerController
    @ObservedObject private var store = NavigationStore.shared
    @State private var pending: NavRoute?
    @State private var failed = false
    private func enabled(_ item: NavRoute) -> Bool {
        item == .radio ? settings.radioEnabled : store.value.permits(item)
    }
    private func apply(_ item: NavRoute, on: Bool) {
        var next = store.value
        if on { next.disabled.remove(item.module) }
        else { next.disabled.insert(item.module) }
        next.repair()
        // 广播沿用旧偏好作为唯一开关。开回时不复原已移出的入口。
        if item == .radio { next.disabled.remove("radio") }
        do {
            try store.commit(next)
            if item == .radio { settings.radioEnabled = on }
            if !on && player.current?.navigationModule == item.module { player.close() }
        } catch { failed = true }
    }
    private func impact(_ item: NavRoute) -> String {
        let affected = store.value.scenes.values.filter { scene in
            scene.items.contains { $0.module == item.module }
        }
        var lines = [NSLocalizedString(item.caption, comment: ""),
                     NSLocalizedString("将移出相关入口，保留资料。影响场景数", comment: "") + " " + String(affected.count)]
        if affected.contains(where: { $0.items.allSatisfy { $0.module == item.module } }) {
            lines.append(NSLocalizedString("空布局将补入音阁", comment: ""))
        }
        if player.current?.navigationModule == item.module { lines.append(NSLocalizedString("将停止当前音频", comment: "")) }
        return lines.joined(separator: "\n")
    }
    var body: some View {
        ForEach([NavRoute.music, .radio, NavRoute("bilibili")]) { route in
            Toggle(LocalizedStringKey(route.caption), isOn: Binding(get: { enabled(route) }, set: { on in
                if on { apply(route, on: true) } else { pending = route }
            }))
        }
        .alert("确认停用", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { item in
            Button("确认停用", role: .destructive) { apply(item, on: false) }
            Button("取消", role: .cancel) {}
        } message: { item in Text(verbatim: impact(item)) }
        .alert("布局未保存", isPresented: $failed) { Button("取消", role: .cancel) {} }
    }
}
