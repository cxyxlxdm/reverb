import SwiftUI
import UIKit
import Translation

/// 段落 = 连续 3 句(≈3 行),段间比行间多留 `paraGap`。
///
/// **为什么段落是"排"出来的,不是"量"出来的**:本机识别出的句子之间没有停顿可测 ——
/// 2026-11-13 拿一集 1.5 小时的稿子量过,1753 个间隔里中位数 0ms、最大 840ms,
/// ≥500ms 的只有 5 个;按停顿分段等于整篇一段。所以段落只能是一条确定的排版规则,
/// 三端必须用同一个数(Android `TranscriptPane.kt` / 鸿蒙 `TranscriptPane.ets`)。
private let paraLines = 3
/// 段内行距。与 `LazyVStack` 的 `spacing` 同一个数。
private let lineGap: CGFloat = 4
/// 段间**额外**留白;与段内行距相加才是段距。
private let paraGap: CGFloat = 16

/// 播放页「逐字稿」sheet:优先发布方官方稿,没有时在本机离线转写。
/// 与 macOS 版同一套 `TranscriptStore` 状态机;差别只有系统版本门槛写 iOS。
struct TranscriptPage: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var transcripts: TranscriptStore
    @EnvironmentObject var translator: TranscriptTranslator

    let episode: Episode
    let accent: Color
    @Binding var readingLine: Int?
    var active: Bool = true

    // 进度每 0.5s 一跳,靠这对锚点在两次采样之间逐帧外推,当前句才会逐字推进。
    @State private var anchorMs: Int = 0
    @State private var anchorAt: Date = Date()

    // 全文搜索。匹配结果在**状态变化时**算一次(硬规矩 6),渲染只按句下标查表。
    @State private var searching = false
    @State private var query = ""
    @State private var cursor = 0
    @State private var searchResult = TranscriptSearch.empty
    /// 搜索把某句滚到眼前:由这一步触发列表滚动,而不是在计算里直接碰 ScrollViewProxy。
    @State private var scrollTarget: Int?

    // 导出用的临时文件。稿子就绪时写一次,不在渲染路径里做 IO。
    @State private var textFile: URL?
    @State private var markdownFile: URL?

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 译文用哪种中文:跟随界面语言 —— 繁体界面译成繁体,其余一律简体。
    private var chineseTarget: Locale.Language {
        Locale.Language(identifier: env.settings.language == "zh-Hant" ? "zh-Hant" : "zh-Hans")
    }

    /// 翻译过程的唯一一行状态。失败也走这里(重试入口仍是头部那颗按钮)。
    @ViewBuilder private var translationStatus: some View {
        switch translator.state {
        case .preparing:
            statusLine("正在准备语言包…")
        case .translating(let done, let total):
            statusLine("正在翻译 \(done)/\(total)")
        case .failed(let msg):
            statusLine(LocalizedStringKey(msg))
        case .unsupported:
            statusLine("这一集的稿子不是中文或英文，暂不支持翻译")
        default:
            EmptyView()
        }
    }

    private func statusLine(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Text(text).font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }

    /// 第 idx 句的译文;没有(未译/原文为空)时返回 nil。
    private func translated(_ idx: Int) -> String? {
        guard idx >= 0, idx < translator.lines.count else { return nil }
        let t = translator.lines[idx]
        return t.isEmpty ? nil : t
    }

    /// 开始识别时可跟随新稿。用户主动回到播放处后只跟播放头，即使识别仍在继续。
    private enum Follow { case automatic, reading, playback }
    @State private var follow: Follow = .automatic
    @State private var selection: UITextView?

    private func updateSelection(_ text: UITextView, selected: Bool) {
        if selected {
            readHere()
            selection = text
        } else if selection === text {
            selection = nil
        }
    }

    private func clearSelection() {
        selection?.selectedTextRange = nil
        selection?.resignFirstResponder()
        selection = nil
    }

    @AccessibilityFocusState private var focusedLine: Int?

    private func readHere() {
        guard follow != .reading else { return }
        follow = .reading
        scrollTarget = nil
    }

    private var localeId: String {
        switch env.settings.language {
        case "en", "fr", "es": return "en"
        case "zh-Hant": return "zh-Hant"
        case "zh-Hans": return "zh-Hans"
        default: return (Locale.current.language.languageCode?.identifier == "zh") ? "zh-Hans" : "en"
        }
    }

    private var currentIndex: Int? {
        transcripts.segments.lastIndex(where: { $0.startMs <= player.positionMs })
    }

    var body: some View {
        VStack(spacing: 12) {
            header
            translationStatus
            content
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .task(id: episode.id + "|" + localeId) {
            // 换集/换语言:在途翻译与旧译文一并作废(磁盘缓存不动)
            follow = readingLine == nil ? .automatic : .reading
            closeSearch()
            translator.reset()
            await transcripts.prepare(episode: episode, localeId: localeId)
        }
        .onDisappear { clearSelection() }
        .onChange(of: player.positionMs) { _, new in
            anchorMs = new
            anchorAt = Date()
        }
        .onChange(of: trimmedQuery) { _, _ in
            refreshSearch(transcripts.segments, locateFirst: true)
        }
        .onChange(of: focusedLine) { _, line in
            if line != nil { readHere() }
        }
        // 新增稿件只刷新匹配范围，不能把读者拉回第一处。
        .onChange(of: transcripts.segments) { _, segs in
            refreshSearch(segs)
            prepareShareFiles(segs)
        }
        .task(id: episode.id) { prepareShareFiles(transcripts.segments) }
    }

    @ViewBuilder private var header: some View {
        if searching {
            TranscriptFindBar(
                query: $query,
                count: searchResult.hits.count,
                cursor: cursor,
                onPrev: { step(-1) },
                onNext: { step(1) },
                onCancel: closeSearch)
        } else {
            HStack {
                Text("转录").font(.headline)
                Spacer()
                Button {
                    readHere()
                    searching = true
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel(Text("搜索逐字稿"))
                // 译稿入口只在稿子齐了之后出现:流式识别期间每来一句都要重译。
                if case .done = transcripts.state, !transcripts.segments.isEmpty {
                    if #available(iOS 18, *) {
                        TranslateButton(episode: episode,
                                        segments: transcripts.segments,
                                        chinese: chineseTarget,
                                        accent: accent)
                    }
                }
                if textFile != nil || markdownFile != nil {
                    TranscriptExportMenu(textFile: textFile, markdownFile: markdownFile)
                }
            }
        }
    }

    // MARK: - 搜索与导出

    private func refreshSearch(_ segments: [TranscribedSegment], locateFirst: Bool = false) {
        searchResult = TranscriptSearch.find(segments: segments, query: trimmedQuery)
        if locateFirst {
            cursor = 0
            scrollTarget = searchResult.hits.first?.index
        } else {
            cursor = min(cursor, max(0, searchResult.hits.count - 1))
        }
    }

    private func step(_ delta: Int) {
        guard selection == nil else { return }
        let hits = searchResult.hits
        guard !hits.isEmpty else { return }
        cursor = ((cursor + delta) % hits.count + hits.count) % hits.count
        let hit = hits[cursor]
        scrollTarget = hit.index
        // 上一处 / 下一处是**跳转**:与 Android 一致,点一下就把播放头挪到那句开头
        if hit.index < transcripts.segments.count {
            player.seek(toMs: transcripts.segments[hit.index].startMs)
        }
    }

    private func closeSearch() {
        searching = false
        scrollTarget = nil
        query = ""
        cursor = 0
        searchResult = TranscriptSearch.empty
    }

    /// 两种格式各写一份临时文件交给系统分享面板。稿子每追加一句会调一次 ——
    /// 但只在**流式识别**期间发生,且一集顶多几十 KB,不构成渲染路径负担。
    private func prepareShareFiles(_ segments: [TranscribedSegment]) {
        guard !segments.isEmpty else {
            textFile = nil
            markdownFile = nil
            return
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("reverb-transcripts", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func write(_ format: TranscriptExport.Format) -> URL? {
            let url = dir.appendingPathComponent(TranscriptExport.fileName(episode: episode, format: format))
            let body = TranscriptExport.build(episode: episode, segments: segments, format: format)
            do {
                try body.write(to: url, atomically: true, encoding: .utf8)
                return url
            } catch {
                Log.w("Transcript", "导出文件写失败:\(error.localizedDescription)")
                return nil
            }
        }
        textFile = write(.text)
        markdownFile = write(.markdown)
    }

    @ViewBuilder private var content: some View {
        switch transcripts.state {
        case .idle:
            startPrompt
        case .loadingCache:
            progress("正在读取…")
        case .fetchingOfficial:
            progress("正在获取发布方提供的逐字稿…")
        case .downloadingAudio:
            progress("正在准备音频…")
        case .installingModel:
            progress("正在下载语言模型…")
        case .running, .done:
            // 同一份列表保留滚动位置，识别完成时不重建。
            transcriptList(runningTail: transcripts.state == .running)
        case .failed(let msg):
            retry(msg)
        case .unsupportedLocale:
            hint("magnifyingglass", "该语言暂不支持转录")
        case .needsMacOS26:
            hint("exclamationmark.triangle", "需要 iOS 26")
        }
        Spacer(minLength: 0)
    }

    private var startPrompt: some View {
        let official = !episode.transcriptUrl.isEmpty
        let title: LocalizedStringKey = official ? "这一集发布方提供了逐字稿" : "把这集音频离线转成文字"
        let action: LocalizedStringKey = official ? "查看逐字稿" : "生成转录"
        return VStack(spacing: 14) {
            Spacer()
            Image(systemName: official ? "doc.text" : "text.viewfinder")
                .font(.system(size: 40)).foregroundStyle(.secondary)
            Text(title).font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(action) { startTranscription() }
                .buttonStyle(.borderedProminent)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        VStack(spacing: 12) {
            Spacer()
            ProgressView()
            Text(text).font(.callout).foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func retry(_ msg: String) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "exclamationmark.triangle").font(.system(size: 32)).foregroundStyle(.orange)
            Text(msg).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("重试") { startTranscription() }.buttonStyle(.bordered)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func hint(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: symbol).font(.system(size: 32)).foregroundStyle(.secondary)
            Text(text).font(.callout).foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func row(idx: Int, seg: TranscribedSegment, current: Int?) -> some View {
        let marks = searchResult.rangesByIndex[idx] ?? []
        let clock = Fmt.clock(seg.startMs)
        let isCurrent = idx == current
        HStack(alignment: .top, spacing: 10) {
            Button {
                guard selection == nil else { return }
                player.seek(toMs: seg.startMs)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "play.fill").imageScale(.small)
                    Text(verbatim: clock).monospacedDigit()
                }
                .font(.caption.weight(.medium))
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(minWidth: 54, minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("播放") + Text(verbatim: " " + Fmt.spokenClock(seg.startMs)))
            .accessibilityIdentifier("transcript.seek.\(idx)")
            .disabled(selection != nil)
            .foregroundStyle(isCurrent ? accent : .secondary)

            VStack(alignment: .leading, spacing: 3) {
                KaraokeLine(seg: seg, accent: accent, anchorMs: anchorMs, anchorAt: anchorAt,
                            speed: player.speed, isPlaying: player.isPlaying && active,
                            highlight: isCurrent && follow != .reading, past: idx < (current ?? -1),
                            marks: marks, onSelection: updateSelection)
                    .accessibilityIdentifier("transcript.text.\(idx)")
                    .accessibilityFocused($focusedLine, equals: idx)
                if translator.showsTranslation, let t = translated(idx) {
                    SelectableLine(text: t, secondary: true, style: .callout, onSelection: updateSelection)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 9)
        }
        .id(idx)
    }

    private func transcriptList(runningTail: Bool) -> some View {
        // 当前句整表只算一次:每个可见行各算一遍就是 O(可见行 × 总句数),
        // 长稿每 0.5s 都会重跑(硬规矩 6 / H137 同一条乘法)。
        let current = currentIndex
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: lineGap) {
                    ForEach(Array(transcripts.segments.enumerated()), id: \.offset) { idx, seg in
                        row(idx: idx, seg: seg, current: current)
                            // 段首多留一块(见文件头 paraLines 那条注释);段内只留 lineGap
                            .padding(.top, idx > 0 && idx % paraLines == 0 ? paraGap : 0)
                    }
                    if runningTail {
                        if !transcripts.volatileTail.isEmpty {
                            Text(transcripts.volatileTail)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("正在识别…").font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.top, 4)
                        .id("tail")
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 4)
            }
            // 只记手动阅读位置。跟播与搜索的程序化滚动仍交给 ScrollViewReader。
            .scrollPosition(id: Binding(
                get: { readingLine },
                set: { line in
                    if follow == .reading, let line { readingLine = line }
                }
            ), anchor: .top)
            // 只响应真实手势，scrollTo 和新增尾句引发的布局变化不算手动阅读。
            .simultaneousGesture(DragGesture(minimumDistance: 5).onChanged { _ in readHere() })
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.24).onEnded { _ in readHere() })
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if selection != nil {
                    Button("取消选择", action: clearSelection)
                        .frame(minHeight: 44)
                        .padding(.vertical, 4)
                } else if follow == .reading {
                    Button {
                        closeSearch()
                        follow = .playback
                        readingLine = nil
                        if let index = current ?? transcripts.segments.indices.first {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                proxy.scrollTo(index, anchor: .center)
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform")
                            Text("回到正在听")
                            Text(Fmt.clock(player.positionMs)).monospacedDigit()
                                .accessibilityLabel(Text(verbatim: Fmt.spokenClock(player.positionMs)))
                        }
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(.regularMaterial, in: Capsule())
                    }
                    .padding(.vertical, 4)
                }
            }
            .onChange(of: current, initial: true) { _, new in
                if readingLine == nil, follow != .reading, !runningTail || follow == .playback, let new {
                    withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(new, anchor: .center) }
                }
            }
            // 搜索跳到某一处:列表滚过去。置回 nil 是为了同一句连点两次也能再滚一次。
            .onChange(of: scrollTarget) { _, target in
                if let target {
                    withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(target, anchor: .center) }
                    scrollTarget = nil
                }
            }
            .onChange(of: transcripts.segments.count) { _, _ in
                if runningTail, follow == .automatic { withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo("tail", anchor: .bottom) } }
            }
            .onChange(of: transcripts.volatileTail) { _, _ in
                if runningTail, follow == .automatic { proxy.scrollTo("tail", anchor: .bottom) }
            }
        }
    }

    private func startTranscription() {
        transcripts.start(
            episode: episode,
            audioURL: episode.audioUrl,
            localURL: env.downloads.localURL(episode.id),
            localeId: localeId)
    }
}

/// 当前句逐字高亮:进度只有 0.5s 一跳,这里逐帧外推,按预铺的字符时间线点亮。
/// 一句只用一个原生文本视图。长按、拖选和复制期间不替换文字，选区不会被播放时钟重置。
private struct SelectableLine: UIViewRepresentable {
    let text: String
    let secondary: Bool
    var style: UIFont.TextStyle = .body
    var marks: [Range<Int>] = []
    var accent: Color = .primary
    var spoken = 0
    let onSelection: (UITextView, Bool) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    final class Coordinator: NSObject, UITextViewDelegate {
        var onSelection: (UITextView, Bool) -> Void
        init(_ onSelection: @escaping (UITextView, Bool) -> Void) { self.onSelection = onSelection }
        func textViewDidChangeSelection(_ view: UITextView) {
            onSelection(view, view.selectedRange.length > 0)
        }
        func textViewDidEndEditing(_ view: UITextView) { onSelection(view, false) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onSelection) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.delegate = context.coordinator
        return view
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        return uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.onSelection = onSelection
        if view.selectedRange.length > 0 && view.text == text { return }
        let font = UIFont.preferredFont(forTextStyle: style, compatibleWith: view.traitCollection)
        let output = NSMutableAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: secondary ? UIColor.secondaryLabel : UIColor.label
        ])
        // 搜索按字符编号，UITextView 按 UTF-16 计数。
        for range in marks {
            let start = max(0, min(range.lowerBound, text.count))
            let end = min(range.upperBound, text.count)
            guard end > start else { continue }
            let lo = text.index(text.startIndex, offsetBy: start)
            let hi = text.index(text.startIndex, offsetBy: end)
            output.addAttribute(.backgroundColor, value: UIColor.label.withAlphaComponent(0.20),
                                range: NSRange(lo..<hi, in: text))
        }
        if spoken > 0 {
            output.addAttribute(.foregroundColor, value: UIColor(accent),
                                range: NSRange(location: 0, length: text.prefix(spoken).utf16.count))
        }
        if !view.attributedText.isEqual(to: output) { view.attributedText = output }
    }
}

private struct KaraokeLine: View {
    let accent: Color
    let anchorMs: Int
    let anchorAt: Date
    let speed: Double
    let isPlaying: Bool
    let highlight: Bool
    let past: Bool
    let marks: [Range<Int>]
    let onSelection: (UITextView, Bool) -> Void
    private let fullText: String
    private let charEndMs: [Int]
    private let segEndMs: Int

    init(seg: TranscribedSegment, accent: Color, anchorMs: Int, anchorAt: Date, speed: Double,
         isPlaying: Bool, highlight: Bool, past: Bool, marks: [Range<Int>],
         onSelection: @escaping (UITextView, Bool) -> Void) {
        self.accent = accent
        self.anchorMs = anchorMs
        self.anchorAt = anchorAt
        self.speed = max(0.1, speed)
        self.isPlaying = isPlaying
        self.highlight = highlight
        self.past = past
        self.marks = marks
        self.onSelection = onSelection
        (fullText, charEndMs) = highlight ? Self.timeline(seg) : (seg.text, [])
        segEndMs = max(seg.endMs, seg.startMs)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !highlight || !isPlaying)) { ctx in
            let extra = isPlaying ? Int(max(0, ctx.date.timeIntervalSince(anchorAt)) * 1000 * speed) : 0
            let ms = min(anchorMs + extra, segEndMs)
            SelectableLine(text: fullText, secondary: past, marks: marks, accent: accent,
                           spoken: charEndMs.prefix { $0 <= ms }.count, onSelection: onSelection)
        }
    }

    static func timeline(_ seg: TranscribedSegment) -> (String, [Int]) {
        if let words = seg.words, !words.isEmpty {
            var text = ""
            var times: [Int] = []
            for w in words {
                let cs = Array(w.text)
                guard !cs.isEmpty else { continue }
                let span = max(0, w.endMs - w.startMs)
                for i in 0..<cs.count {
                    text.append(cs[i])
                    let frac = Double(i + 1) / Double(cs.count)
                    times.append(w.startMs + Int(Double(span) * frac))
                }
            }
            if !times.isEmpty { return (text, times) }
        }
        let cs = Array(seg.text)
        let span = max(0, seg.endMs - seg.startMs)
        var times: [Int] = []
        times.reserveCapacity(cs.count)
        for i in 0..<cs.count {
            let frac = Double(i + 1) / Double(cs.count)
            times.append(seg.startMs + Int(Double(span) * frac))
        }
        return (seg.text, times)
    }
}
/// 头部的「翻译」入口。
///
/// 单独一个视图,是为了把 `.translationTask` 连同 `TranslationSession.Configuration`
/// 一起关进 iOS 18 的可用性门里:`TranscriptPage` 本身从 iOS 17 起就要能用
/// (发布方官方稿那条路既不需要 26 也不需要 18)。
@available(iOS 18, *)
private struct TranslateButton: View {
    @EnvironmentObject var translator: TranscriptTranslator

    let episode: Episode
    let segments: [TranscribedSegment]
    let chinese: Locale.Language
    let accent: Color

    /// 非 nil 时 `.translationTask` 才会去要会话。**必须可重设**:
    /// 同一对语言第二次点(上次失败/被取消)要能重新起一次任务。
    @State private var configuration: TranslationSession.Configuration?

    private var busy: Bool {
        switch translator.state {
        case .preparing, .translating: return true
        default: return false
        }
    }

    var body: some View {
        Button(action: tap) {
            if busy {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "translate")
                    .foregroundStyle(translator.showsTranslation ? accent : Color.primary)
            }
        }
        .disabled(busy)
        .accessibilityLabel(Text(labelText))
        .translationTask(configuration) { session in
            await translator.run(session: session)
        }
    }

    private var labelText: LocalizedStringKey {
        if translator.showsTranslation { return "隐藏译文" }
        switch translator.state {
        case .done: return "显示译文"
        case .unsupported: return "这一集的稿子不是中文或英文，暂不支持翻译"
        default:
            guard let source = translator.sourceLanguage else { return "翻译逐字稿" }
            return TranscriptTranslation.isChinese(source) ? "译成英文" : "译成中文"
        }
    }

    private func tap() {
        if translator.showsTranslation { translator.toggleVisible(); return }
        if translator.state == .done { translator.showsTranslation = true; return }
        Task {
            guard await translator.begin(episode: episode, segments: segments, chinese: chinese) else { return }
            var config = TranslationSession.Configuration(source: translator.sourceLanguage,
                                                          target: translator.targetLanguage)
            // 重试同一对语言时配置在 `==` 上没变,`.translationTask` 不会重跑。
            config.invalidate()
            configuration = config
        }
    }
}
