import SwiftUI

enum LibraryHistoryRange: String, CaseIterable {
    case all = "全部时间"
    case week = "本周"
    case month = "本月"

    func interval(at date: Date, calendar: Calendar = .current) -> DateInterval? {
        switch self {
        case .all: return nil
        case .week: return calendar.dateInterval(of: .weekOfYear, for: date)
        case .month: return calendar.dateInterval(of: .month, for: date)
        }
    }
}

/// 只存在于音阁所在的窗口。多选、确认、账号和网络请求都归原页面持有。
final class LibraryReading {
    enum ListKey: Hashable {
        case section(LibraryView.Section)
        case history(LibraryHistoryRange)
        case localMusic, myMusic, videoFeed, following
    }
    var anchors: [ListKey: String] = [:]
    var musicPage: Int?
    var musicFilter = "*"
    var localQuery = ""
    var netEase = false
    var videoTab = 0
    var videoAccount: String?
    var radioQuery = ""
    var radioResults: [Station]?

    func videoSection(account: String?) -> Int {
        if videoAccount != account {
            videoAccount = account
            videoTab = 0
            anchors[.videoFeed] = nil
            anchors[.following] = nil
        }
        return videoTab
    }
}

private struct ReadingKey: EnvironmentKey {
    static let defaultValue: LibraryReading? = nil
}

extension EnvironmentValues {
    var libraryReading: LibraryReading? {
        get { self[ReadingKey.self] }
        set { self[ReadingKey.self] = newValue }
    }
}

private struct FirstVisible: PreferenceKey {
    struct Row: Equatable {
        let id: String
        let y: CGFloat
    }
    static let defaultValue: Row? = nil
    static func reduce(value: inout Row?, nextValue: () -> Row?) {
        guard let next = nextValue(), next.y < (value?.y ?? .infinity) else { return }
        value = next
    }
}

private struct ReadingSpace: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

private extension EnvironmentValues {
    var readingSpace: Namespace.ID? {
        get { self[ReadingSpace.self] }
        set { self[ReadingSpace.self] = newValue }
    }
}

private struct ReadingRow: ViewModifier {
    @Environment(\.readingSpace) private var space
    let id: String

    func body(content: Content) -> some View {
        content.background {
            if let space {
                GeometryReader { geo in
                    let frame = geo.frame(in: .named(space))
                    Color.clear.preference(key: FirstVisible.self, value: frame.maxY > 1
                        ? .init(id: id, y: frame.minY) : nil)
                }
            }
        }
    }
}

private struct ReadingList: ViewModifier {
    @Environment(\.libraryReading) private var reading
    @Namespace private var space
    let key: LibraryReading.ListKey

    // 滚动时不刷新父视图。只在离开时提交，避免初次布局的第一行覆盖待恢复的锚点。
    private final class Cursor { var id: String? }
    @State private var cursor = Cursor()

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .environment(\.readingSpace, space)
                .coordinateSpace(name: space)
                .onPreferenceChange(FirstVisible.self) { row in
                    if let row { cursor.id = row.id }
                }
                .onAppear {
                    guard let id = reading?.anchors[key] else { return }
                    proxy.scrollTo(id, anchor: .top)
                }
                .onDisappear {
                    if let id = cursor.id { reading?.anchors[key] = id }
                }
        }
    }
}

extension View {
    func libraryRow(_ id: String) -> some View { modifier(ReadingRow(id: id)) }
    func libraryList(_ key: LibraryReading.ListKey) -> some View { modifier(ReadingList(key: key)) }
}
