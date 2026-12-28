import SwiftUI

/// 主窗口按内容区实宽和实高独立调整，缩放时不替换栏目视图。
struct DesktopLayout: Equatable {
    static let minimum = CGSize(width: 760, height: 560)
    let compact: Bool
    let short: Bool

    init(size: CGSize) {
        compact = size.width < 960
        short = size.height < 640
    }

    var barPadding: CGFloat { short ? 6 : 12 }
    var artSize: CGFloat { short ? 40 : 46 }
}

private struct DesktopLayoutKey: EnvironmentKey {
    static let defaultValue = DesktopLayout(size: CGSize(width: 1240, height: 860))
}

extension EnvironmentValues {
    var desktopLayout: DesktopLayout {
        get { self[DesktopLayoutKey.self] }
        set { self[DesktopLayoutKey.self] = newValue }
    }
}

struct DesktopFrame<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            content()
                .environment(\.desktopLayout, DesktopLayout(size: proxy.size))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(minWidth: DesktopLayout.minimum.width, minHeight: DesktopLayout.minimum.height)
    }
}
