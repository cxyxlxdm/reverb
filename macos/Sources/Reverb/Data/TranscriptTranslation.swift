import Foundation
import NaturalLanguage
import CryptoKit
import Translation

/// 逐字稿翻译的**口径**:语言判定、方向、缓存键。
///
/// 与 `TranscriptFormat` 同一类位置 —— 纯函数写在类外,单测可以直接调用,
/// 不需要构造 `@MainActor` 的 store,也不需要真的起一次翻译会话。
///
/// **为什么只做中英**:1.1.2 的需求是「英文播客的稿子译成中文」加上反向。
/// 判定不出中/英的稿子一律落到 `unsupported`,不硬塞进模型 —— 把法语稿按英语译
/// 会得到一段读起来像样、实际全错的文字,那比明确说"暂不支持"更糟。
enum TranscriptTranslation {

    /// 缓存格式版本。**翻译结果与断句强相关**(一段一段译),尺子或引擎换了、
    /// 句子切法变了,旧译文就对不上号 —— 那时把它当无效缓存丢掉重译。
    /// 判定方式不是只比这个号,还要比正文摘要(见 `digest(_:target:)`)。
    static let cacheVersion = 1

    /// 从正文判定源语言。只看开头一小段:一集 1.5 小时的稿子 1700 句,
    /// 整篇喂给识别器是白花时间 —— 判语种几十个字符就够,而且开头就是正文,
    /// 不是片头音乐那种没人声的空段(那种段落本机识别根本不会产出)。
    static func sourceLanguage(of segments: [TranscribedSegment]) -> Locale.Language? {
        var sample = ""
        for s in segments {
            sample += s.text
            sample += "\n"
            if sample.count >= 1200 { break }
        }
        let trimmed = sample.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        guard let raw = recognizer.dominantLanguage?.rawValue.lowercased() else { return nil }
        if raw.hasPrefix("zh") {
            // 简繁分开:翻译框架把它们当两种语言,传错了会走一次没必要的语言包下载。
            return Locale.Language(identifier: raw.contains("hant") ? "zh-Hant" : "zh-Hans")
        }
        if raw.hasPrefix("en") { return Locale.Language(identifier: "en") }
        return nil
    }

    /// 语言的标准标签:**只认 zh-Hans / zh-Hant / en**。
    ///
    /// 不能用 `minimalIdentifier`:它把 `zh-Hans` 折成 `zh`、`zh-Hant` 折成 `zh-TW` ——
    /// 简繁被折成两种形状,缓存文件名与"是不是中文"的判断都会跟着漂。
    /// 也不用 `maximalIdentifier`(会带上地区,`zh-Hans-CN`),换个地区就换了缓存键。
    static func tag(_ language: Locale.Language) -> String {
        guard let code = language.languageCode?.identifier.lowercased() else { return "und" }
        if code == "zh" {
            return language.script?.identifier.lowercased() == "hant" ? "zh-Hant" : "zh-Hans"
        }
        return code
    }

    /// 译到哪去:**中→英、英→中**,其余不支持。
    /// - Parameter chinese: 目标为中文时用哪种字形,跟随界面语言(见调用方)。
    static func target(for source: Locale.Language, chinese: Locale.Language) -> Locale.Language? {
        let id = tag(source)
        if id.hasPrefix("zh") { return Locale.Language(identifier: "en") }
        if id.hasPrefix("en") { return chinese }
        return nil
    }

    /// 源语言是不是中文(界面据此说"译成英文"还是"译成中文")。
    static func isChinese(_ language: Locale.Language) -> Bool {
        tag(language).hasPrefix("zh")
    }

    /// 正文摘要 + 目标语言。译文缓存的**归属键**:
    /// 同一集重转之后句子切法变了,摘要随之变,旧译文自然失效。
    /// 用 SHA-256 而不是 `hashValue` —— 后者每次进程启动的种子不同,跨启动必然对不上。
    static func digest(_ segments: [TranscribedSegment], target: Locale.Language) -> String {
        var hasher = SHA256()
        hasher.update(data: Data("v\(cacheVersion)|\(tag(target))|".utf8))
        for s in segments {
            hasher.update(data: Data(s.text.utf8))
            hasher.update(data: Data([0x0A]))
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// 缓存文件名。与逐字稿缓存同目录(`Transcripts/`),这样设置页的
    /// 「清除缓存」与 `TranscriptStore.clearAll()` 会连译文一起清掉 ——
    /// 译文脱离原文没有意义,单独留一份只会让用户以为没清干净。
    static func cacheFileName(episodeId: String, source: Locale.Language, target: Locale.Language) -> String {
        let allowed = CharacterSet.alphanumerics
        let safe = String(episodeId.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }).prefix(120)
        return "\(safe).\(tag(source)).\(tag(target)).translation.json"
    }
}

/// 一集逐字稿的译文缓存。`digest` 对不上就当没缓存(见上)。
struct CachedTranslation: Codable {
    let version: Int
    let episodeId: String
    let source: String
    let target: String
    let digest: String
    let lines: [String]
}

/// 逐字稿翻译的状态机与缓存。
///
/// **为什么单独一个 store,而不是塞进 `TranscriptStore`**:取字与译文是两条独立的
/// 生命周期 —— 换目标语言、重译、只显示原文都不该动到逐字稿本身;而且翻译会话
/// 只能由 SwiftUI 的 `.translationTask` 提供(见 `UI/TranscriptPage.swift` 里的
/// `TranslateButton`),把会话句柄塞进共享的取字 store 会把 UI 框架绑进数据层。
@MainActor
final class TranscriptTranslator: ObservableObject {

    enum State: Equatable {
        case idle
        /// 正在准备语言包(首次要下载,系统会弹一次确认)。
        case preparing
        case translating(done: Int, total: Int)
        case done
        case failed(String)
        /// 这一集的稿子既不是中文也不是英文(或判定不出来)。
        case unsupported
    }

    @Published private(set) var state: State = .idle
    /// 与 `TranscriptStore.segments` **逐条对齐**;空串表示这一句没有译文(原文为空)。
    @Published private(set) var lines: [String] = []
    @Published private(set) var sourceLanguage: Locale.Language?
    @Published private(set) var targetLanguage: Locale.Language?
    /// 双语显示开关。译完自动打开;用户可以随时收起来只看原文。
    @Published var showsTranslation = false

    private var generation = 0
    private var episodeId = ""
    private var digest = ""
    private var pending: [TranscribedSegment] = []

    /// 一批送多少句。官方文档没有给上限;40 句(约 1~2 KB 文本)在真机上
    /// 一两次往返就回来了,进度条也能以肉眼可见的粒度前进。整篇一次送进去
    /// 会让「正在翻译 0/1700」停很久,看起来像卡死。
    private static let batchSize = 40

    nonisolated private static let subdir: URL = {
        let d = AppSupport.dir.appendingPathComponent("Transcripts", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    /// 本机是否具备翻译能力(系统 Translation 框架:macOS 15 / iOS 18)。
    /// 与 `TranscriptStore.localASRAvailable` 同一种写法 —— 共享层被两个 target 编译,
    /// 平台门槛必须分开写。
    static var isAvailable: Bool {
        #if os(macOS)
        if #available(macOS 15, *) { return true }
        #else
        if #available(iOS 18, *) { return true }
        #endif
        return false
    }

    /// 切集/重转时调用:作废在途任务与当前译文,但**不删磁盘缓存**。
    func reset() {
        generation += 1
        state = .idle
        lines = []
        sourceLanguage = nil
        targetLanguage = nil
        showsTranslation = false
        episodeId = ""
        digest = ""
        pending = []
    }

    /// 用户点「翻译」:判定语言 → 命中缓存就秒显 → 否则准备会话。
    ///
    /// 返回 `true` 表示需要真正起一次 `TranslationSession`(调用方据此设置
    /// `.translationTask` 的 configuration);`false` 表示已经有结果或没法译。
    func begin(episode: Episode, segments: [TranscribedSegment], chinese: Locale.Language) async -> Bool {
        guard !segments.isEmpty else { return false }
        let gen = generation
        pending = segments
        episodeId = episode.id
        lines = []
        showsTranslation = false

        guard let source = TranscriptTranslation.sourceLanguage(of: segments),
              let target = TranscriptTranslation.target(for: source, chinese: chinese) else {
            sourceLanguage = nil
            targetLanguage = nil
            state = .unsupported
            Log.i("Translate", "源语言不在中英范围内,不提供翻译 id=\(episode.id)")
            return false
        }
        sourceLanguage = source
        targetLanguage = target
        let d = TranscriptTranslation.digest(segments, target: target)
        digest = d

        if let cached = await loadCache(episodeId: episode.id, digest: d) {
            guard gen == generation else { return false }
            lines = cached
            state = .done
            showsTranslation = true
            Log.i("Translate", "命中译文缓存 \(cached.count) 句 id=\(episode.id)")
            return false
        }
        guard gen == generation else { return false }
        state = .preparing
        Log.i("Translate", "开始翻译 \(segments.count) 句 \(TranscriptTranslation.tag(source))→\(TranscriptTranslation.tag(target)) id=\(episode.id)")
        return true
    }

    /// 收起/展开译文。没有译文时是空操作。
    func toggleVisible() {
        guard !lines.isEmpty else { return }
        showsTranslation.toggle()
    }

    /// 真正跑翻译。会话由 `.translationTask` 提供 —— 只有它能弹语言包下载确认。
    @available(macOS 15.0, iOS 18.0, *)
    func run(session: TranslationSession) async {
        let gen = generation
        let segments = pending
        guard !segments.isEmpty, let source = sourceLanguage, let target = targetLanguage else { return }

        // 语言对本身不支持(不是"没下载",是模型根本没有)就别弹下载框了。
        let status = await LanguageAvailability().status(from: source, to: target)
        if gen != generation { return }
        if status == .unsupported {
            state = .unsupported
            Log.w("Translate", "系统不支持 \(TranscriptTranslation.tag(source))→\(TranscriptTranslation.tag(target))")
            return
        }

        state = .preparing
        do {
            // 首次会弹系统的语言包下载确认;已安装时立即返回。
            try await session.prepareTranslation()
        } catch is CancellationError {
            return
        } catch {
            guard gen == generation else { return }
            state = .failed(String(localized: "需要先下载语言包，请重试"))
            Log.w("Translate", "语言包准备失败:\(error.localizedDescription)")
            return
        }
        if gen != generation { return }

        let total = segments.count
        var out = [String](repeating: "", count: total)
        var i = 0
        state = .translating(done: 0, total: total)
        while i < total {
            if Task.isCancelled || gen != generation { return }
            let end = min(i + Self.batchSize, total)
            // 空句不发请求:引擎对空字符串会报错,而一条空句不该让整批失败。
            // 它们在 `out` 里保持空串,渲染侧 `translated(_:)` 会把空串当"没有译文"跳过。
            let pendingIdx = (i..<end).filter {
                !segments[$0].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            guard !pendingIdx.isEmpty else {
                lines = out
                state = .translating(done: end, total: total)
                i = end
                continue
            }
            let requests = pendingIdx.map { idx in
                TranslationSession.Request(sourceText: segments[idx].text,
                                          clientIdentifier: String(idx))
            }
            do {
                let responses = try await session.translations(from: requests)
                // 返回顺序不保证与请求一致,一律按 clientIdentifier 归位。
                for r in responses {
                    guard let key = r.clientIdentifier, let idx = Int(key), out.indices.contains(idx) else { continue }
                    out[idx] = r.targetText
                }
            } catch is CancellationError {
                return
            } catch {
                guard gen == generation else { return }
                state = .failed(String(localized: "翻译失败，点按重试"))
                Log.w("Translate", "第 \(i)~\(end) 句翻译失败:\(error.localizedDescription)")
                return
            }
            if gen != generation { return }
            lines = out
            state = .translating(done: end, total: total)
            i = end
        }

        state = .done
        showsTranslation = true
        saveCache(lines: out)
        Log.i("Translate", "翻译完成 \(out.count) 句 id=\(episodeId)")
    }

    // MARK: - 缓存

    private func cacheURL(episodeId: String, source: Locale.Language, target: Locale.Language) -> URL {
        Self.subdir.appendingPathComponent(
            TranscriptTranslation.cacheFileName(episodeId: episodeId, source: source, target: target))
    }

    private func loadCache(episodeId: String, digest: String) async -> [String]? {
        guard let source = sourceLanguage, let target = targetLanguage else { return nil }
        let url = cacheURL(episodeId: episodeId, source: source, target: target)
        return await Task.detached(priority: .userInitiated) { () -> [String]? in
            guard let data = try? Data(contentsOf: url),
                  let cached = try? JSONDecoder().decode(CachedTranslation.self, from: data) else { return nil }
            // 版本、归属、正文摘要三样都要对得上;任何一项不符都当没缓存(见 `digest`)。
            guard cached.version == TranscriptTranslation.cacheVersion,
                  cached.episodeId == episodeId,
                  cached.digest == digest,
                  cached.source == TranscriptTranslation.tag(source),
                  cached.target == TranscriptTranslation.tag(target) else { return nil }
            return cached.lines
        }.value
    }

    private func saveCache(lines: [String]) {
        guard let source = sourceLanguage, let target = targetLanguage, !episodeId.isEmpty else { return }
        let url = cacheURL(episodeId: episodeId, source: source, target: target)
        let payload = CachedTranslation(version: TranscriptTranslation.cacheVersion,
                                        episodeId: episodeId,
                                        source: TranscriptTranslation.tag(source),
                                        target: TranscriptTranslation.tag(target),
                                        digest: digest,
                                        lines: lines)
        Task.detached(priority: .utility) {
            if let data = try? JSONEncoder().encode(payload) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}
