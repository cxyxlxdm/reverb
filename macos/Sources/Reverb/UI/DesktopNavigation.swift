import SwiftUI

/// 保留已访问栏目的视图身份，避免重建列表，首次访问前不触发网络任务。
struct DesktopNavigation {
    enum Section: String, CaseIterable, Identifiable {
        case discover = "发现"
        case inbox = "追更"
        case library = "音阁"
        var id: String { rawValue }
    }

    private(set) var current: Section = .discover
    private var paths: [Section: [Podcast]] = [.discover: []]
    var visited: [Section] { Section.allCases.filter { paths[$0] != nil } }
    var detail: Podcast? { self[current].last }

    subscript(section: Section) -> [Podcast] {
        get { paths[section] ?? [] }
        set { paths[section] = newValue }
    }

    mutating func select(_ section: Section) {
        if section == current || paths[section] == nil { paths[section] = [] }
        current = section
    }

    mutating func open(_ podcast: Podcast) {
        self[current].append(podcast)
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
    let current: Section
    let select: (Section) -> Void

    final class Coordinator: NSObject {
        var select: (Section) -> Void
        init(_ select: @escaping (Section) -> Void) { self.select = select }

        @objc func changed(_ control: NSSegmentedControl) {
            let index = control.selectedSegment
            guard Section.allCases.indices.contains(index) else { return }
            if control.window?.firstResponder is NSTextView { control.window?.makeFirstResponder(nil) }
            select(Section.allCases[index])
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(select) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(labels: Section.allCases.map { NSLocalizedString($0.rawValue, comment: "") },
                                         trackingMode: .selectOne, target: context.coordinator,
                                         action: #selector(Coordinator.changed))
        control.segmentDistribution = .fillEqually
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.select = select
        control.selectedSegment = Section.allCases.firstIndex(of: current) ?? 0
    }
}
