import SwiftUI

/// 收听时长:按频道汇总本机各设备的累计收听毫秒,降序排列。
struct ListenStatsView: View {
    @EnvironmentObject var listenStats: ListenStatsStore
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    private var accent: Color { Theme.accent(settings.accentIndex) }
    private var rows: [ChannelListen] {
        listenStats.stats.filter { $0.listenedMs > 0 }.sorted { $0.listenedMs > $1.listenedMs }
    }

    var body: some View {
        let channels = rows
        NavigationStack {
            Group {
                if channels.isEmpty {
                    StateView(symbol: "headphones", text: "还没有收听记录")
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(channels) { row($0, maximum: channels.first?.listenedMs ?? 1) }
                        }
                        .padding(.horizontal, Metrics.pagePadding)
                        .padding(.vertical, 16)
                    }
                }
            }
            .pageSurface()
            .navigationTitle("收听时长")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .tint(accent)
    }

    private func row(_ c: ChannelListen, maximum: Int) -> some View {
        let title = c.title.isEmpty ? String(localized: "未知频道") : c.title
        let fraction = Double(c.listenedMs) / Double(maximum)
        let duration = Duration.milliseconds(c.listenedMs)
        let units: Set<Duration.UnitsFormatStyle.Unit> = c.listenedMs < 1000 ? [.milliseconds] : [.hours, .minutes, .seconds]
        let readout = duration.formatted(.units(allowed: units, width: .abbreviated, fractionalPart: .hide(rounded: .down)))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Artwork(url: c.artworkUrl, size: 40, corner: 8)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        Text(title).fixedSize().font(.callout.weight(.medium))
                        Spacer(minLength: 0)
                        Text(readout).fixedSize().font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.callout.weight(.medium)).lineLimit(2)
                        Text(readout).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            GeometryReader { geo in
                let width = geo.size.width * fraction
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    if width < 1 {
                        // 空心点表示小于 1pt 的非零值，不参与长度比较。
                        Circle().strokeBorder(accent, lineWidth: 2).frame(width: 8, height: 8)
                    } else {
                        Capsule().fill(accent).frame(width: width)
                    }
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: duration.formatted(.units(allowed: [.hours, .minutes, .seconds, .milliseconds], width: .wide))))
    }
}
