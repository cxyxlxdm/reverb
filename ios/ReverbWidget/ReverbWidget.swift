import SwiftUI
import WidgetKit
import AppIntents

/// 「继续收听」桌面卡片(WidgetKit)。
///
/// 三档尺寸共用一套视图,按 `widgetFamily` 换排法 —— 与 Android 的四套 layout、鸿蒙
/// `WidgetCard` 的三分支同一个取舍:
///  - 小卡:两行标题优先，保留剩余时间和播放键，空间够时补频道名
///  - 中卡:左封面 + 右文字,进度条压在最下面(对应 Android `widget_medium`)
///  - 大卡:封面当主视觉,文字在下方(对应 Android `widget_large`)
///
/// **卡片正文不在这里本地化**:`label` / 空态文案 / `直播` 都由 App 按当前界面语言写进
/// `widget_state.json`(见 `WidgetShared.swift`)。扩展里只有画廊里那一行名字需要本地化,
/// 走同目录 4 套 `.lproj`(简中是基础语言,键名即简中文案)。
///
/// 时间线策略是 `.never`:卡片的每一次更新都由 App 主动 `WidgetCenter.reloadAllTimelines()`
/// 触发(见 `WidgetBridge.swift`),与鸿蒙那套 `formProvider.updateForm` 同口径 ——
/// 不排期就不会出现"系统按自己的节奏刷新、读到半截旧数据"。
@main
struct ReverbWidgetBundle: WidgetBundle {
    var body: some Widget {
        ReverbWidget()
        // 播放中的锁屏 / 灵动岛。与主屏卡片共用同一个扩展(target 与 Info.plist 的
        // widgetkit-extension 扩展点),不另起 target —— Live Activity 与 WidgetKit
        // 本来就是同一个进程模型。
        PlaybackLiveActivity()
    }
}

struct ReverbEntry: TimelineEntry {
    let date: Date
    let state: WidgetState
    let art: UIImage?
}

struct ReverbProvider: TimelineProvider {
    func placeholder(in context: Context) -> ReverbEntry {
        ReverbEntry(date: Date(), state: ReverbProvider.sample, art: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (ReverbEntry) -> Void) {
        completion(ReverbProvider.load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ReverbEntry>) -> Void) {
        completion(Timeline(entries: [ReverbProvider.load()], policy: .never))
    }

    /// 读组容器里 App 写的那一份。**任何一步失败都退回空态**,不抛错、不留半张卡。
    static func load() -> ReverbEntry {
        guard let container = WidgetShared.containerURL else {
            return ReverbEntry(date: Date(), state: WidgetProviderDefaults.emptyState, art: nil)
        }
        let stateData = try? Data(contentsOf: WidgetShared.stateURL(container))
        var state = stateData.flatMap { try? JSONDecoder().decode(WidgetState.self, from: $0) }
            ?? WidgetProviderDefaults.emptyState
        var art: UIImage? = nil
        if !state.art.isEmpty {
            let url = container.appendingPathComponent(state.art)
            art = UIImage(data: (try? Data(contentsOf: url)) ?? Data())
        } else {
            art = nil
        }
        // 文案与图片必须成对:JSON 说"有集"但封面文件被清过,就当没封面,不显示破图
        state.art = art == nil ? "" : state.art
        return ReverbEntry(date: Date(), state: state, art: art)
    }

    /// 画廊预览用。**故意给一条假数据**:用户第一次看到卡片应该知道"这里会显示什么"。
    static var sample: WidgetState {
        var s = WidgetState()
        s.title = NSLocalizedString("余音 · 继续收听", comment: "卡片预览标题")
        s.podcast = NSLocalizedString("上次听到哪一集，会出现在这里", comment: "卡片预览副标题")
        s.time = String(format: NSLocalizedString("还需 %lld 分钟", comment: ""), Int64(18))
        s.percent = 28.0
        s.hasProgress = true
        s.playing = true
        s.empty = false
        return s
    }
}

/// 空态默认值。App 还没写过数据(刚装、还没听过)时用。
enum WidgetProviderDefaults {
    static var emptyState: WidgetState {
        var s = WidgetState()
        s.title = NSLocalizedString("挑一集开始听", comment: "卡片空态标题")
        s.podcast = NSLocalizedString("上次听到哪一集，会出现在这里", comment: "卡片空态副标题")
        s.empty = true
        return s
    }
}

struct ReverbWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ReverbContinueListening", provider: ReverbProvider()) { entry in
            ReverbWidgetView(entry: entry)
        }
        .configurationDisplayName(Text("余音 · 继续收听"))
        .description(Text("显示上次听到的节目与进度，点一下接着听"))
        .contentMarginsDisabled()
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - 视图

private struct Palette {
    let bg: Color
    let text: Color
    let sub: Color
    let accent: Color
    let track: Color
    /// 压在 accent 圆底上的图标色。深色档的 accent 是浅青,白图标会糊在一起,
    /// 所以用深底那一档墨色(与鸿蒙 `onAccent()` 同一取舍)。
    let onAccent: Color

    static func of(dark: Bool) -> Palette {
        dark
            ? Palette(bg: Color(hex: 0x161D20), text: Color(hex: 0xF2F2ED),
                      sub: Color(hex: 0x9AA8A6), accent: Color(hex: 0x7FD1C0),
                      track: Color(hex: 0x1F2A2E), onAccent: Color(hex: 0x10181A))
            : Palette(bg: Color(hex: 0xFCFAF4), text: Color(hex: 0x1B2426),
                      sub: Color(hex: 0x66716F), accent: Color(hex: 0x24695E),
                      track: Color(hex: 0xE7E0D1), onAccent: Color(hex: 0xFFFFFF))
    }
}

private extension Color {
    /// 与另三端逐字对齐的十六进制色。不走 assets:卡片只需要这五个值,
    /// 放进目录反而多一处要跟着主题改的地方。
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

struct ReverbWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ReverbEntry

    private var palette: Palette { Palette.of(dark: entry.state.dark) }

    var body: some View {
        layout(for: family)
            .containerBackground(for: .widget) { palette.bg }
            .widgetURL(WidgetShared.playerURL(id: entry.state.id))
    }

    @ViewBuilder
    func layout(for size: WidgetFamily) -> some View {
        switch size {
        case .systemLarge: largeLayout
        case .systemMedium: mediumLayout
        default: smallLayout
        }
    }

    private var compactTitle: some View {
        Text(entry.state.title)
            .font(.subheadline.bold())
            .foregroundStyle(palette.text)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
    }

    private var channel: some View {
        Text(entry.state.podcast)
            .font(.caption)
            .foregroundStyle(palette.sub)
            .lineLimit(1)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var remaining: some View {
        if !entry.state.time.isEmpty {
            Text(entry.state.time)
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundStyle(palette.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var smallLayout: some View {
        // 只移除可选的频道名。widget 自行留边，避免系统默认边距再次压缩正文。
        ViewThatFits(in: .vertical) {
            smallContent(showChannel: true).fixedSize(horizontal: false, vertical: true)
            smallContent(showChannel: false)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(12)
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private func smallContent(showChannel: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            compactTitle
            if showChannel { channel }
            if entry.state.hasProgress { progressBar.padding(.top, 3) }
            if !entry.state.empty {
                HStack(spacing: 4) {
                    remaining
                    Spacer(minLength: 0)
                    filledControlButton(.toggle, size: 15, dim: 34)
                }
            }
        }
    }

    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                artView(corner: 9).frame(width: 60, height: 60).clipped()
                VStack(alignment: .leading, spacing: 3) {
                    compactTitle
                    channel
                }
            }
            Spacer(minLength: 0)
            if entry.state.hasProgress { progressBar }
            if !entry.state.empty {
                HStack(spacing: 6) {
                    remaining
                    Spacer(minLength: 0)
                    controlButton(.previous, size: 18)
                    filledControlButton(.toggle, size: 16, dim: 36)
                    controlButton(.next, size: 18)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(12)
    }

    private var largeLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            artView(corner: 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            titleText(size: 17, lines: 2)
                .padding(.top, 12)
            Text(entry.state.podcast)
                .font(.system(size: 12))
                .foregroundStyle(palette.sub)
                .lineLimit(1)
                .padding(.top, 3)
            if !entry.state.empty { controlRow(size: 24, centered: true).padding(.top, 4) }
            if entry.state.hasProgress { progressBar.padding(.top, 3) }
            if !entry.state.time.isEmpty {
                Text(entry.state.time)
                    .font(.system(size: 10))
                    .foregroundStyle(palette.sub)
                    .lineLimit(1)
                    .padding(.top, 4)
            }
        }
        .padding(14)
    }

    /// 三颗键一行。中卡左对齐、大卡居中(与鸿蒙 `controlRow(size:align:)` 同一条)。
    private func controlRow(size: CGFloat, centered: Bool) -> some View {
        HStack(spacing: 14) {
            controlButton(.previous, size: size)
            controlButton(.toggle, size: size)
            controlButton(.next, size: size)
        }
        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }

    // MARK: 零件

    /// 封面。空态(或封面没落盘)时退回一个波形符号 —— 与 Android 空态拿应用图标占位同一用意:
    /// 空卡也要是一张"完整的设计",不能让文字浮在一片空白上。
    @ViewBuilder
    private func artView(corner: CGFloat) -> some View {
        if let art = entry.art {
            Image(uiImage: art)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(palette.track)
                .overlay {
                    Image(systemName: "waveform")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(palette.accent)
                }
        }
    }

    /// 播放态决定图标翻面。**必须在按钮闭包里现读 `entry.state.playing`**:
    /// 与鸿蒙 `@Builder` 参数按值快照那条同因,把图标算好后传进去,状态翻了图标不翻。
    private func icon(_ command: WidgetCommand) -> String {
        switch command {
        case .toggle: return entry.state.playing ? "pause.fill" : "play.fill"
        case .previous: return "backward.end.fill"
        case .next: return "forward.end.fill"
        }
    }

    /// 文字色的裸键(中卡 / 大卡那一行)。
    private func actionLabel(_ command: WidgetCommand) -> Text {
        switch command {
        case .toggle: return entry.state.playing ? Text("暂停") : Text("播放")
        case .previous: return Text("上一集")
        case .next: return Text("下一集")
        }
    }

    private func controlButton(_ command: WidgetCommand, size: CGFloat) -> some View {
        Button(intent: ReverbWidgetControlIntent(command)) {
            Image(systemName: icon(command))
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(palette.text)
                .frame(width: size + 14, height: size + 10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(actionLabel(command))
    }

    /// 压在封面上的圆底键(小卡那一档)。图标色用 `onAccent` 保证深浅两档都读得清。
    private func filledControlButton(_ command: WidgetCommand, size: CGFloat, dim: CGFloat) -> some View {
        Button(intent: ReverbWidgetControlIntent(command)) {
            Image(systemName: icon(command))
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(palette.onAccent)
                .frame(width: dim, height: dim)
                .background(Circle().fill(palette.accent))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(actionLabel(command))
    }

    private func titleText(size: CGFloat, lines: Int) -> some View {
        Text(entry.state.title)
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(palette.text)
            .lineLimit(lines)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 进度条。`Gauge` / `ProgressView` 在卡片里各版本样貌不一,所以自己画两条
    /// (与鸿蒙 `WidgetCard.progressBar` 同一种画法)。
    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(palette.track)
                Capsule()
                    .fill(palette.accent)
                    .frame(width: geo.size.width * CGFloat(max(0, min(100, entry.state.percent))) / 100)
            }
        }
        .frame(height: 3)
    }
}
