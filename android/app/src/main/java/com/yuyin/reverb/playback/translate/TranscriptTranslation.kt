package com.yuyin.reverb.playback.translate

import com.yuyin.reverb.data.model.TranscribedSegment
import java.security.MessageDigest

/**
 * 逐字稿翻译的**口径**:语言判定、方向、缓存键。与 Apple 端
 * `TranscriptTranslation.swift` 同一套语义（`docs/TRANSCRIPT.md` 第六节）。
 *
 * **为什么只做中英**：现有模型只有 en→zh 与 zh→en 两个方向；判定不出中/英的稿子
 * 一律落到 `unsupported`，不硬塞进模型 —— 把法语稿按英语译会得到一段读起来像样、
 * 实际全错的文字，比明确说「暂不支持」更糟。
 */
object TranscriptTranslation {

    /** 缓存格式版本。断句/引擎换了就 +1；同时还要比正文摘要。 */
    const val CACHE_VERSION = 1

    const val ZH_HANS = "zh-Hans"
    const val ZH_HANT = "zh-Hant"
    const val EN = "en"

    /**
     * 从正文判定源语言。只看开头约 1200 个字符 —— 判语种几十个字符就够，
     * 整篇喂进来是白花时间。
     *
     * 为什么不用 `java.util.Locale`/系统识别：Android 没有稳定的语种识别 API；
     * 中英两类的判据本身很清楚（汉字 vs 拉丁字母），按计数判定可单测、跨端一致。
     */
    fun sourceLanguage(segments: List<TranscribedSegment>): String? {
        val sample = buildString {
            for (s in segments) {
                append(s.text)
                append('\n')
                if (length >= 1200) break
            }
        }.trim()
        if (sample.isEmpty()) return null
        var han = 0
        var latin = 0
        var other = 0
        for (c in sample) {
            when {
                isHan(c) -> han++
                c.isLetter() && c.code < 0x250 -> latin++
                c.isLetter() -> other++   // 假名 / 谚文 / 西里尔 / 阿拉伯……都不是中英
            }
        }
        // 日文（汉字 + 假名）、韩文等混排：只要"其它文字"占到一定比例就不当中英处理。
        // 不这么做的话，日文稿里的汉字会被判成中文，然后被硬塞进中→英模型。
        if (other > 0 && other * 8 > han + latin + other) return null
        if (han == 0 && latin == 0) return null
        if (han > 0 && han * 2 >= latin) {
            return if (containsTraditional(sample)) ZH_HANT else ZH_HANS
        }
        if (latin > han) return if (looksEnglish(sample)) EN else null
        return null
    }

    /**
     * 拉丁字母不只有英文。西语/法语/德语稿也是拉丁字母，光数字母会被当成英文，
     * 再被硬译成中文（结果读起来像样、实际全错）。这里用高频功能词打分：
     * 英语功能词命中多 → 英文；其它语言的功能词或带重音的字母多 → 不是英文（null）。
     * 判错只会落到「暂不支持」，比乱译安全。
     */
    private fun looksEnglish(sample: String): Boolean {
        var en = 0
        var other = 0
        val word = StringBuilder()
        fun flush() {
            if (word.isEmpty()) return
            val w = word.toString().lowercase()
            if (w in EN_WORDS) en++
            if (w in OTHER_WORDS) other++
            word.setLength(0)
        }
        for (c in sample) {
            if (c.isLetter()) {
                if (c.code > 0x7F) other += 2   // é / ñ / ü / ß …
                word.append(c)
            } else {
                flush()
            }
        }
        flush()
        return en > other || (en == other && other == 0)
    }

    /** 译到哪去：中→英、英→中（目标中文统一用简体：模型输出就是简体）。 */
    fun targetFor(source: String): String? = when {
        source.startsWith("zh") -> EN
        source == EN -> ZH_HANS
        else -> null
    }

    fun isChinese(tag: String): Boolean = tag.startsWith("zh")

    /**
     * 正文摘要 + 目标语言。译文缓存的**归属键**：同一集重转后句子切法变了，
     * 摘要随之变，旧译文自然失效。用 SHA-256 而不是 hashCode —— 后者跨进程不稳定。
     */
    fun digest(segments: List<TranscribedSegment>, target: String): String {
        val md = MessageDigest.getInstance("SHA-256")
        md.update("v$CACHE_VERSION|$target|".toByteArray(Charsets.UTF_8))
        for (s in segments) {
            md.update(s.text.toByteArray(Charsets.UTF_8))
            md.update(byteArrayOf(0x0A))
        }
        return md.digest().joinToString("") { "%02x".format(it.toInt() and 0xFF) }
    }

    /** 缓存文件名，与逐字稿同目录（`transcripts/`），清缓存会连译文一起清。 */
    fun cacheFileName(episodeId: String, source: String, target: String): String {
        val safe = sanitize(episodeId).take(120)
        return "$safe.$source.$target.translation.json"
    }

    fun sanitize(s: String): String =
        s.map { if (it.isLetterOrDigit()) it else '_' }.joinToString("")

    private fun isHan(c: Char): Boolean =
        c in '\u4E00'..'\u9FFF' || c in '\u3400'..'\u4DBF' || c in '\uF900'..'\uFAFF'

    /**
     * 繁体判据：常见繁体专用字（简体不会出现的字形）。不求完备 —— 判错的后果只是
     * 缓存文件名写 zh-Hant 还是 zh-Hans，翻译方向与模型完全相同。
     */
    private val TRADITIONAL = "們這說國會為來時對開關後裡點種麼樣學電話聽歡愛書車門問間題經歷現實現發萬與無為從業個東兩為樂習讓應該錢買賣讀寫畫說話語誰認識記億記憶體網絡連結"

    /** 英语高频功能词（只收不会与其它语言撞车的拼写）。 */
    private val EN_WORDS = setOf(
        "the", "and", "of", "to", "in", "is", "that", "it", "you", "for", "on", "with",
        "this", "are", "was", "be", "as", "at", "by", "or", "from", "but", "not", "have",
        "has", "had", "we", "they", "i", "a", "an", "what", "when", "which", "there",
        "their", "can", "will", "would", "about", "if", "so", "do", "does", "did", "he",
        "she", "his", "her", "them", "our", "your", "my", "been", "were", "just", "like",
        "know", "think", "really", "one", "all", "more", "some", "how", "why", "who",
        "then", "than", "into", "over", "after", "before", "because", "also", "very",
        "well", "going", "got", "get", "make", "say", "said", "says", "us", "out", "up"
    )

    /** 西/法/德等拉丁字母语言的高频功能词（避开英文里也常见的词）。 */
    private val OTHER_WORDS = setOf(
        "le", "la", "les", "des", "du", "et", "est", "une", "pour", "que", "qui", "dans",
        "pas", "vous", "nous", "je", "il", "elle", "ce", "sont", "avec", "sur", "au", "aux",
        "el", "los", "las", "del", "y", "en", "por", "para", "con", "se", "lo", "como",
        "pero", "sus", "ya", "este", "esta", "es", "al", "der", "die", "das", "und", "ist",
        "nicht", "ein", "eine", "mit", "von", "zu", "den", "dem", "ich", "sie", "wir", "auf",
        "für", "sich", "auch", "de", "het", "een", "van", "niet", "zijn", "che", "non", "per",
        "sono", "una", "gli", "delle", "nel"
    )

    private fun containsTraditional(s: String): Boolean {
        for (c in s) if (TRADITIONAL.indexOf(c) >= 0) return true
        return false
    }
}
