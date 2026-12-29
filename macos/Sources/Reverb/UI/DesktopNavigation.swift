import SwiftUI

enum DesktopPage: Hashable {
    case podcast(Podcast)
    case listenStats
    case music(MusicDestination)
    case creator(BiliUser)

    var title: String {
        switch self {
        case .podcast(let podcast): return podcast.title
        case .creator(let up): return up.uname
        case .music(let destination): return destination.title
        case .listenStats: return NSLocalizedString("收听时长", comment: "")
        }
    }
}

/// 保留已访问栏目的视图身份，避免重建列表，首次访问前不触发网络任务。
struct DesktopNavigation {
    typealias Section = NavRoute
    private(set) var current: Section
    private var paths: [Section: [DesktopPage]]
    init(home: Section = .discover) {
        current = home
        paths = [home: []]
    }
    var visited: [Section] {
        Section.classic.filter { paths[$0] != nil } + paths.keys.filter { !Section.classic.contains($0) }.sorted { $0.id < $1.id }
    }
    mutating func reconcile(_ layout: NavScene, reset: Bool) {
        paths = paths.filter { layout.items.contains($0.key) }
        if reset || !layout.items.contains(current) {
            current = layout.home
            paths[current] = []
        }
    }
    var detail: DesktopPage? { self[current].last }

    subscript(section: Section) -> [DesktopPage] {
        get { paths[section] ?? [] }
        set { paths[section] = newValue }
    }

    mutating func select(_ section: Section) {
        if section == current || paths[section] == nil { paths[section] = [] }
        current = section
    }

    /// 空态的「去发现」应直接落在目录，即使这个窗口之前停在某个节目详情。
    mutating func showDiscovery() {
        self[.discover] = []
        current = .discover
    }

    mutating func open(_ podcast: Podcast) {
        self[current].append(.podcast(podcast))
    }
}

private struct ColumnActiveKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var columnActive: Bool {
        get { self[ColumnActiveKey.self] }
        set { self[ColumnActiveKey.self] = newValue }
    }
}

/// 原生分段控件对重复点击也发送 action。Picker 的 onChange 只能观察值变化。
struct DesktopSectionPicker: NSViewRepresentable {
    typealias Section = DesktopNavigation.Section
    let routes: [Section]
    let titles: [String]
    let current: Section
    let select: (Section) -> Void

    final class Coordinator: NSObject {
        var routes = Section.classic
        var select: (Section) -> Void
        init(_ select: @escaping (Section) -> Void) { self.select = select }

        @objc func changed(_ control: NSSegmentedControl) {
            let index = control.selectedSegment
            guard routes.indices.contains(index) else { return }
            if control.window?.firstResponder is NSTextView { control.window?.makeFirstResponder(nil) }
            select(routes[index])
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(select) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(labels: titles,
                                         trackingMode: .selectOne, target: context.coordinator,
                                         action: #selector(Coordinator.changed))
        control.segmentDistribution = .fillEqually
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.select = select
        context.coordinator.routes = routes
        control.segmentCount = routes.count
        for (index, title) in titles.enumerated() { control.setLabel(title, forSegment: index) }
        control.selectedSegment = routes.firstIndex(of: current) ?? -1
    }
}
