import SwiftUI

/// 听觉足迹画廊:印章格网 + 分享 / 保存海报。
struct FootprintView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var settings: SettingsStore

    @State private var preview = false
    @State private var calendarOpen = false
    private var accent: Color { Theme.accent(settings.accentIndex) }
    private let columns = [GridItem(.adaptive(minimum: 120, maximum: 160), spacing: 16)]

    var body: some View {
        Group {
            if env.stamps.stamps.isEmpty {
                StateView(symbol: "seal", text: "还没有留下听觉印记")
            } else {
                ScrollView {
                    Button { calendarOpen = true } label: {
                        Label("月视图", systemImage: "calendar")
                    }
                    .buttonStyle(.bordered).padding(.top, 8)
                    .accessibilityIdentifier("stamp.month")
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(env.stamps.stamps) { s in chip(s) }
                    }
                    .padding(24)
                }
            }
        }
        .navigationTitle("听觉足迹")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar {
            if !env.stamps.stamps.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button { preview = true } label: {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .tint(accent)
        .navigationDestination(isPresented: $calendarOpen) { StampMonthView(store: env.stamps) }
        .navigationDestination(isPresented: $preview) {
            let stamps = env.stamps.stamps
            let count = String(format: NSLocalizedString("共 %lld 枚印记", comment: ""), Int64(stamps.count))
            StampPreviewPage(title: "听觉足迹", name: "reverb-footprint.png",
                               caption: NSLocalizedString("听觉足迹", comment: "") + " · " + count) { branded in
                FootprintPoster(stamps: stamps, branded: branded, accent: accent)
            }
        }
    }

    private func chip(_ s: Stamp) -> some View {
        VStack(spacing: 10) {
            Text(s.seal)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 64, height: 64)
                .background(accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            Text(s.title)
                .font(.caption)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            if !s.podcastTitle.isEmpty {
                Text(s.podcastTitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// 设置窗口内保留系统返回按钮，预览复用其他海报的保存和分享流程。
struct StampPreviewPage<Poster: View>: View {
    let title: LocalizedStringKey
    let name: String
    let caption: String
    @ViewBuilder let poster: (Bool) -> Poster
    @State private var branded = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // 海报生成前后的理想宽高不同，不能反向改变设置窗口的最小尺寸。
        GeometryReader { space in
            SharePosterContent(name: name, caption: caption, branded: $branded, poster: poster)
                .id(ShareCredit.text(caption, branded: branded))
                .padding(16)
                .frame(width: space.size.width, height: space.size.height)
        }
        .navigationTitle(title)
        .onExitCommand { dismiss() }
    }
}

struct MonthExport: View {
    @ObservedObject var store: StampStore
    let key: Int
    let title: String

    var body: some View {
        let book = StampCalendar(store.stamps)
        StampPreviewPage(title: "导出本月印谱", name: "reverb-month.png",
                         caption: NSLocalizedString("听觉印谱", comment: "") + " · " + title) { branded in
            StampMonthPoster(book: book, month: key, title: title, branded: branded)
        }
    }
}
