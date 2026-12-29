import SwiftUI

struct NavWindow: NSViewRepresentable {
    // 每一个文稿窗口独立，不拿设置窗口或标识相同的其他窗口消费跳转。
    @MainActor private static let hosts = NSHashTable<NSWindow>.weakObjects()
    @MainActor static var frontmost: NSWindow? {
        NSApp.orderedWindows.first { $0.isVisible && hosts.contains($0) }
    }
    let found: (NSWindow) -> Void
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { if let window = view.window { Self.hosts.add(window); found(window) } }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct RouteMenu: FocusedValueKey {
    typealias Value = RouteMenu
    let names: [String]
    let select: (Int) -> Void
}
extension FocusedValues {
    var routeMenu: RouteMenu? {
        get { self[RouteMenu.self] }
        set { self[RouteMenu.self] = newValue }
    }
}

struct NavigationCommands: Commands {
    @FocusedValue(\.routeMenu) var menu
    var body: some Commands {
        CommandGroup(after: .sidebar) {
            if let menu {
                ForEach(menu.names.indices, id: \.self) { index in
                    Button(menu.names[index]) { menu.select(index) }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                }
            }
        }
    }
}

struct DesktopDestination: View {
    let route: NavRoute
    @State private var range = LibraryHistoryRange.all
    @State private var reading = LibraryReading()
    var body: some View {
        if route.validObject { PinnedDestination(route: route) }
        else if let segment = LibraryView.Section.allCases.first(where: { String(describing: $0) == route.id }) {
            LibrarySectionPage(segment: segment, historyRange: $range)
                .environment(\.libraryReading, reading)
        } else { Text("暂时无法打开此入口") }
    }
}

struct DesktopRoutePicker: View {
    @Environment(\.desktopLayout) private var layout
    @EnvironmentObject private var env: AppEnvironment
    let items: [NavRoute]
    let current: NavRoute
    let select: (NavRoute) -> Void
    var body: some View {
        let titles = items.map { $0.title(env) }
        if (layout.compact && items.count > 3) || titles.contains(where: { $0.count > 13 }) || !items.contains(current) {
            Menu(current.title(env)) {
                ForEach(items) { item in Button(item.title(env)) { select(item) } }
            }.frame(maxWidth: 220)
        } else {
            DesktopSectionPicker(routes: items, titles: titles, current: current, select: select)
                .frame(width: CGFloat(items.count) * 100)
        }
    }
}
