import SwiftUI
#if os(macOS)
import WidgetContract
#endif

/// 海报和播放器共用同一套封面选择规则。频道图仅来自当前单集所属的订阅。
enum CoverArt {
    static func channel(for ep: Episode, in subscriptions: [Podcast]) -> String {
        guard !ep.feedUrl.isEmpty else { return "" }
        return subscriptions.first { $0.feedUrl == ep.feedUrl }?.artworkUrl ?? ""
    }

    static func sources(_ url: String, channel: String = "") -> [String] {
        (url == channel ? [url] : [url, channel]).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    static let fallback = MountainEcho.image

    static func load(_ sources: [String]) async -> Image? {
        for source in sources {
            guard !Task.isCancelled else { return nil }
            guard let data = await ArtworkCache.shared.data(for: source) else { continue }
            #if os(iOS)
            if let image = UIImage(data: data) { return Image(uiImage: image) }
            #else
            if let image = NSImage(data: data) { return Image(nsImage: image) }
            #endif
        }
        return nil
    }
}

struct CoverImage: View {
    let url: String
    var channel: String = ""
    @State private var image: Image?

    var body: some View {
        let sources = CoverArt.sources(url, channel: channel)
        // 由容器决定尺寸，防止宽图反向撑大网格列宽。
        Rectangle().fill(.quaternary)
            .overlay {
                if let image { image.resizable().scaledToFill() }
            }
            .clipped()
            .task(id: sources) {
                image = nil
                // 冷启动时网络栈可能尚未就绪，沿用原有的两次重试。
                for attempt in 0..<3 where !sources.isEmpty {
                    if attempt > 0 { try? await Task.sleep(nanoseconds: 400_000_000) }
                    if let result = await CoverArt.load(sources) {
                        guard !Task.isCancelled else { return }
                        image = result
                        return
                    }
                    guard !Task.isCancelled else { return }
                }
                image = CoverArt.fallback
            }
    }
}
