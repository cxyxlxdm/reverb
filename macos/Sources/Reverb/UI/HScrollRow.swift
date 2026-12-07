import SwiftUI
import AppKit

/// macOS 横向滚动行(H321)。
///
/// **问题**:SwiftUI 的 `ScrollView(.horizontal)` 在 macOS 上**不响应鼠标滚轮**
/// (滚轮只滚垂直方向),也**不响应鼠标拖动**(那是 iOS 的触摸手势,桌面没有)。
/// 于是接普通鼠标的桌面用户面对一条横向卡片,只能干看着——继续收听就踩过。
/// 安卓是触摸屏,不存在这个差异。
///
/// **做法**:两侧加左右箭头,点一下按「一屏几张卡」翻页。滚动仍由系统
/// `ScrollView` 负责(触控板双指横滑照常),这里只补一个明确的鼠标入口。
/// 用 `ScrollViewReader` + 条目 id 定位,不接管布局、不自绘滚动视图。
struct HScrollRow<Item: Identifiable, Content: View>: View {
    let items: [Item]
    /// 点一下箭头翻几条。默认 3,接近一屏露出的卡数。
    var pageSize: Int = 3
    var spacing: CGFloat = 18
    @ViewBuilder var content: (Item) -> Content

    @State private var anchorIndex = 0

    private var showArrows: Bool { items.count > pageSize }

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .trailing) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: spacing) {
                        ForEach(items) { item in
                            content(item).id(item.id)
                        }
                    }
                    .padding(.vertical, 2)
                }

                if showArrows {
                    HStack {
                        edgeButton(system: "chevron.left", enabled: anchorIndex > 0) {
                            step(-pageSize, proxy: proxy)
                        }
                        Spacer()
                        edgeButton(system: "chevron.right",
                                   enabled: anchorIndex < items.count - 1) {
                            step(pageSize, proxy: proxy)
                        }
                    }
                    .padding(.horizontal, 2)
                    .allowsHitTesting(true)
                }
            }
        }
    }

    private func step(_ delta: Int, proxy: ScrollViewProxy) {
        let next = min(max(anchorIndex + delta, 0), items.count - 1)
        anchorIndex = next
        withAnimation(.easeOut(duration: 0.22)) {
            proxy.scrollTo(items[next].id, anchor: .leading)
        }
    }

    private func edgeButton(system: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(enabled ? Color.primary : Color.primary.opacity(0.25))
                .frame(width: 28, height: 28)
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.08)))
                .shadow(color: .black.opacity(0.12), radius: 4, y: 1)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(system == "chevron.left" ? "向左翻" : "向右翻")
    }
}
