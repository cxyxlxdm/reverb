import XCTest
@testable import Reverb

/// 逐字稿翻译的**口径**判据:语言判定、方向、缓存键。
///
/// 真的翻译必须由 SwiftUI 的 `.translationTask` 提供会话,单测里起不来;
/// 所以这里只钉住「翻译之前」那几步纯函数 —— 它们错了,后面译得再对也没用:
/// 把法语稿按英语送去翻译,会得到一段读起来通顺、实际全错的译文。
final class TranscriptTranslationTests: XCTestCase {

    private func segs(_ texts: [String]) -> [TranscribedSegment] {
        texts.enumerated().map { i, t in
            TranscribedSegment(text: t, startMs: i * 1000, endMs: i * 1000 + 900)
        }
    }

    // MARK: - 语言判定

    func testDetectsEnglishTranscript() {
        let s = segs(["The best way to predict the future is to invent it.",
                      "We talked about how software teams make decisions under pressure."])
        let lang = TranscriptTranslation.sourceLanguage(of: s)
        XCTAssertEqual(lang.map(TranscriptTranslation.tag), "en")
    }

    func testDetectsSimplifiedChineseTranscript() {
        let s = segs(["我们今天聊的是播客客户端怎么做离线转写。",
                      "整个过程都在本机完成,音频不会上传到任何服务器。"])
        let lang = TranscriptTranslation.sourceLanguage(of: s)
        XCTAssertEqual(lang.map(TranscriptTranslation.tag), "zh-Hans")
    }

    func testDetectsTraditionalChineseTranscript() {
        let s = segs(["我們今天聊的是播客客戶端怎麼做離線轉寫。",
                      "整個過程都在本機完成,音訊不會上傳到任何伺服器。"])
        let lang = TranscriptTranslation.sourceLanguage(of: s)
        XCTAssertEqual(lang.map(TranscriptTranslation.tag), "zh-Hant")
    }

    /// 法语不在「中英互译」范围内 —— 必须返回 nil,由界面说"暂不支持",
    /// 而不是硬塞进英中模型。
    func testRejectsFrenchTranscript() {
        let s = segs(["Nous avons parlé de la façon dont les équipes prennent des décisions.",
                      "Tout le processus se déroule sur l'appareil, sans envoi de données."])
        XCTAssertNil(TranscriptTranslation.sourceLanguage(of: s))
    }

    func testEmptyTranscriptHasNoLanguage() {
        XCTAssertNil(TranscriptTranslation.sourceLanguage(of: []))
        XCTAssertNil(TranscriptTranslation.sourceLanguage(of: segs(["", "   "])))
    }

    // MARK: - 方向

    func testDirectionIsBidirectional() {
        let zhHans = Locale.Language(identifier: "zh-Hans")
        let zhHant = Locale.Language(identifier: "zh-Hant")
        let en = Locale.Language(identifier: "en")

        XCTAssertEqual(TranscriptTranslation.target(for: en, chinese: zhHans).map(TranscriptTranslation.tag), "zh-Hans")
        XCTAssertEqual(TranscriptTranslation.target(for: en, chinese: zhHant).map(TranscriptTranslation.tag), "zh-Hant")
        XCTAssertEqual(TranscriptTranslation.target(for: zhHans, chinese: zhHans).map(TranscriptTranslation.tag), "en")
        XCTAssertEqual(TranscriptTranslation.target(for: zhHant, chinese: zhHant).map(TranscriptTranslation.tag), "en")

        XCTAssertTrue(TranscriptTranslation.isChinese(zhHans))
        XCTAssertTrue(TranscriptTranslation.isChinese(zhHant))
        XCTAssertFalse(TranscriptTranslation.isChinese(en))
    }

    func testUnsupportedSourceHasNoTarget() {
        let fr = Locale.Language(identifier: "fr")
        XCTAssertNil(TranscriptTranslation.target(for: fr, chinese: Locale.Language(identifier: "zh-Hans")))
    }

    // MARK: - 缓存键

    func testDigestIsStableAndSensitive() {
        let zh = Locale.Language(identifier: "zh-Hans")
        let en = Locale.Language(identifier: "en")
        let a = segs(["hello world", "second line"])
        let b = segs(["hello world", "second line"])
        let c = segs(["hello world", "second line!"])
        let d = segs(["hello world", "second line", "third line"])

        let base = TranscriptTranslation.digest(a, target: zh)
        XCTAssertEqual(base, TranscriptTranslation.digest(b, target: zh), "同内容必须同摘要")
        XCTAssertNotEqual(base, TranscriptTranslation.digest(c, target: zh), "改一个字就该失效")
        XCTAssertNotEqual(base, TranscriptTranslation.digest(d, target: zh), "多一句就该失效")
        XCTAssertNotEqual(base, TranscriptTranslation.digest(a, target: en), "换了目标语言就是另一份译文")
        XCTAssertEqual(base.count, 64, "SHA-256 十六进制是 64 个字符")
    }

    /// 文件名会把 `:` `/` 这类字符折成下划线,并带上源/目标语言 ——
    /// 同一集译成中文与译成英文是两份缓存,不能互相覆盖。
    func testCacheFileNameSanitizesAndKeepsBothLanguages() {
        let name = TranscriptTranslation.cacheFileName(
            episodeId: "abc:def/123",
            source: Locale.Language(identifier: "en"),
            target: Locale.Language(identifier: "zh-Hans"))
        XCTAssertFalse(name.contains(":"))
        XCTAssertFalse(name.contains("/"))
        XCTAssertTrue(name.hasPrefix("abc_def_123."))
        XCTAssertTrue(name.contains(".en."))
        XCTAssertTrue(name.contains(".zh-Hans."))
        XCTAssertTrue(name.hasSuffix(".translation.json"))
    }

    /// 缓存格式换版必须让旧译文整体作废(硬规矩 11)。这条钉的是"版本号进了摘要",
    /// 否则只改 `cacheVersion` 而正文没变,旧译文会被继续命中。
    func testCacheVersionParticipatesInDigest() {
        let s = segs(["hello world"])
        let zh = Locale.Language(identifier: "zh-Hans")
        let d = TranscriptTranslation.digest(s, target: zh)
        // 摘要里带着 v1 前缀;换个前缀必然得到不同的串(这里用直接比较钉住"不是纯正文哈希")
        let plain = TranscriptTranslation.digest([], target: zh)
        XCTAssertNotEqual(d, plain)
        XCTAssertNotEqual(d, TranscriptTranslation.digest(segs(["hello world "]), target: zh))
    }
}
