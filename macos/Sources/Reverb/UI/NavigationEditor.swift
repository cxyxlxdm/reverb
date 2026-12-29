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

private extension NavigationLayout {
    @MainActor var sceneTitle: String {
        let index = Self.names.firstIndex(of: activeScene) ?? 0
        return NSLocalizedString(NavigationStore.titles[index], comment: "")
    }
}

private extension View {
    @ViewBuilder func navigationMenuStyle() -> some View {
        #if os(macOS)
        self.menuStyle(.borderlessButton).menuIndicator(.hidden)
        #else
        self.buttonStyle(.plain)
        #endif
    }
}

struct NavigationPreferences: View {
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var env: AppEnvironment
    @ObservedObject private var store = NavigationStore.shared
    @State private var editor = false
    @State private var showAll = false
    @State private var proposed: NavigationLayout?
    @State private var failed = false

    @ViewBuilder private var destinations: some View {
        ForEach(store.value.choices(settings.radioEnabled)) { route in
            Button {
                showAll = false
                NotificationCenter.default.post(name: NavigationStore.open, object: route)
            } label: {
                Label(route.title(env), systemImage: route.symbol)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading).contentShape(Rectangle())
            }
        }
    }

    private var accent: Color { Theme.accent(settings.accentIndex) }

    private var scenes: some View {
        HStack(spacing: 2) {
            ForEach(Array(NavigationLayout.names.enumerated()), id: \.element) { index, key in
                let selected = key == store.value.activeScene
                Button {
                    guard !selected else { return }
                    var next = store.value
                    next.activeScene = key
                    proposed = next
                } label: {
                    Text(LocalizedStringKey(NavigationStore.titles[index]))
                        .font(.subheadline.weight(selected ? .semibold : .regular))
                        .foregroundStyle(selected ? accent : Color.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(accent.opacity(selected ? 0.15 : 0), in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(3).background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 13))
    }

    private func row(_ title: LocalizedStringKey, _ symbol: String, hint: LocalizedStringKey? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).frame(width: 24).foregroundStyle(accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).foregroundStyle(.primary).multilineTextAlignment(.leading)
                if let hint {
                    Text(hint).font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }.frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
    }

    var body: some View {
        Section("使用场景") {
            VStack(spacing: 0) {
                scenes.padding(.bottom, 6)
                Button { editor = true } label: { row("自定义导航", "slider.horizontal.3") }
                    .buttonStyle(.plain).accessibilityIdentifier("navigation.editor")
                    .sheet(isPresented: $editor) { NavigationEditor(layout: store.value, radio: settings.radioEnabled) }
                Divider().padding(.leading, 36)
                #if os(macOS)
                Button { showAll = true } label: { row("快捷打开", "square.grid.2x2", hint: "临时打开页面，不改变导航。") }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showAll) {
                        VStack(alignment: .leading, spacing: 0) { destinations }
                            .buttonStyle(.plain).padding(12).frame(width: 240)
                            .neutralInitialFocus()
                    }
                #else
                Menu { destinations } label: { row("快捷打开", "square.grid.2x2", hint: "临时打开页面，不改变导航。") }
                    .navigationMenuStyle()
                #endif
            }
            .alert("切换场景", isPresented: Binding(get: { proposed != nil }, set: { if !$0 { proposed = nil } }),
                   presenting: proposed) { next in
                Button("取消", role: .cancel) {}
                Button("切换") {
                    do { try store.commit(next); failed = false } catch { failed = true }
                }
            } message: { next in
                let target = next.visible(settings.radioEnabled).home.title(env)
                Text(verbatim: store.value.sceneTitle + "  →  " + next.sceneTitle + "\n" +
                    NSLocalizedString("启动页", comment: "") + " · " + target)
            }
            if store.problem != nil {
                Text("布局无法读取，正在使用备用布局")
                Button("重新载入") { store.reload() }
            }
            if failed { Text("布局未保存").foregroundStyle(.red) }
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
    @State private var confirmReset = false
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
    private func save(reset: Bool = false) {
        var next = baseline
        next.scene = draft
        do { try store.commit(next, reset: reset); dismiss() }
        catch NavigationStore.Problem.conflict { conflict = true }
        catch NavigationStore.Problem.newer { conflict = true }
        catch { failed = true }
    }
    private var accent: Color { Theme.accent(env.settings.accentIndex) }

    private var presets: [[NavRoute]] {
        [[.music, .inbox, .discover, .library], [.inbox, .discover, .library], [.inbox, .music], NavigationLayout.classic]
    }
    private var templates: some View {
        HStack {
            Text(verbatim: baseline.sceneTitle + "  ·  \(draft.items.count) / 5")
                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            Spacer()
            Menu {
                ForEach(0..<4, id: \.self) { i in
                    Button(LocalizedStringKey(["音乐优先","播客优先","极简","经典"][i])) {
                        change { scene in
                            let list = presets[i].filter { baseline.choices(radio).contains($0) }
                            guard let home = list.first else { return }
                            scene = NavScene(items: list, home: home, musicLanding: i == 0 ? "mine" : "last")
                        }
                    }
                    .disabled(i == 0 && !baseline.permits(.music))
                    .accessibilityIdentifier("template.\(i)")
                }
            } label: {
                HStack(spacing: 5) {
                    Text("布局模板")
                    Image(systemName: "chevron.down").font(.caption)
                }.font(.subheadline).foregroundStyle(accent).frame(minHeight: touch)
            }.navigationMenuStyle().fixedSize()
        }
    }

    private var preview: some View {
        HStack(spacing: 2) {
            ForEach(draft.items) { route in
                let selected = route == draft.home
                Button { change { $0.home = route } } label: {
                    VStack(spacing: 4) {
                        Image(systemName: route.symbol).frame(height: 21)
                        Text(verbatim: route.title(env)).font(.caption).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(selected ? accent : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(accent.opacity(selected ? 0.15 : 0), in: RoundedRectangle(cornerRadius: 15))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(3).background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
    }

    @ViewBuilder private func item(_ target: NavRoute, index: Int) -> some View {
        HStack(spacing: 0) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                .frame(width: touch, height: touch).contentShape(Rectangle())
                .draggable(dragSession + "/" + String(index)).accessibilityLabel(Text("拖动排序"))
            Text(verbatim: target.title(env)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityValue("\(index + 1) / \(draft.items.count)")
            action("设为启动页", draft.home == target ? "house.fill" : "house") { change { $0.home = target } }
                .accessibilityAddTraits(draft.home == target ? .isSelected : [])
            Menu {
                Button("上移") { change { $0.move(target, to: index - 1) } }.disabled(index == 0)
                Button("下移") { change { $0.move(target, to: index + 1) } }.disabled(index == draft.items.count - 1)
                Divider()
                Button("移出导航", role: .destructive) { change { $0.remove(target) } }.disabled(draft.items.count == 1)
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.secondary)
                    .frame(width: touch, height: touch).contentShape(Rectangle())
            }.navigationMenuStyle().frame(width: touch).accessibilityLabel(Text("更多操作"))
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
                .foregroundStyle(symbol == "house.fill" ? accent : Color.secondary)
        }.buttonStyle(.plain).accessibilityLabel(Text(label)).help(Text(label))
    }
    private var additions: some View {
        let available = baseline.choices(radio).filter { !draft.items.contains($0) }
        return VStack(alignment: .leading, spacing: 12) {
            if !available.isEmpty {
                Text("添加入口").font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 10)], spacing: 10) {
                    ForEach(available) { route in
                        Button {
                            if draft.items.count == 5 { replacing = route }
                            else { change { $0.add(route) } }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: route.symbol).frame(width: 20).foregroundStyle(accent)
                                Text(verbatim: route.title(env)).font(.subheadline).multilineTextAlignment(.leading)
                                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                Image(systemName: "plus").font(.caption).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: max(44, touch + 6))
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var editorContents: some View {
        VStack(alignment: .leading, spacing: 10) {
            templates
            preview
            VStack(spacing: 2) {
                ForEach(Array(draft.items.enumerated()), id: \.element) { index, route in
                    item(route, index: index)
                }
            }
            if draft.items.contains(.music) {
                Divider()
                HStack {
                    Text("音乐首选页").font(.subheadline)
                    Spacer()
                    Picker("音乐首选页", selection: Binding(get: { draft.musicLanding }, set: { value in change { $0.musicLanding = value } })) {
                        Text("上次停留").tag("last")
                        Text("在线").tag("online")
                        Text("本地").tag("local")
                        Text("我的音乐").tag("mine")
                    }.pickerStyle(.menu).labelsHidden().fixedSize()
                }.frame(minHeight: touch)
            }
            additions.padding(.vertical, 6)
        }.padding(.horizontal, 2)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                action("取消", "xmark") { if draft != original { discarding = true } else { dismiss() } }
                    #if os(macOS)
                    .keyboardShortcut(.cancelAction)
                    #endif
                Text("自定义导航").font(.headline).frame(maxWidth: .infinity)
                action("撤销", "arrow.uturn.backward") { if let last = undo.popLast() { draft = last } }
                    .disabled(undo.isEmpty).opacity(undo.isEmpty ? 0.35 : 1)
            }
            ScrollView {
                editorContents
                Button("重置全部布局") { confirmReset = true }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .frame(minHeight: touch).padding(.top, 12)
                    .accessibilityIdentifier("navigation.reset")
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
                Text("启动页").foregroundStyle(.secondary)
                Text(verbatim: draft.home.title(env)).lineLimit(1)
                Spacer()
                Button { save() } label: {
                    Text(failed ? "重试" : "保存布局").font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 20).frame(minHeight: touch)
                        .foregroundStyle(.white).background(Theme.buttonFill(accent), in: Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("navigation.save")
            }
        }.padding()
        #if os(macOS)
        .frame(width: 532, height: 570)
        .neutralInitialFocus()
        #endif
        #if os(iOS)
        .background(NavigationDismissGuard(dirty: draft != original) { discarding = true })
        #else
        .interactiveDismissDisabled(draft != original)
        #endif
        // iOS 的弹出菜单可能隐藏取消项，草稿确认需要同时展示两个选择。
        .alert("重置全部布局", isPresented: $confirmReset) {
            Button("取消", role: .cancel) {}
            Button("重置全部布局", role: .destructive) { save(reset: true) }
        } message: {
            Text("日常、通勤和睡前都会恢复默认布局。")
        }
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
