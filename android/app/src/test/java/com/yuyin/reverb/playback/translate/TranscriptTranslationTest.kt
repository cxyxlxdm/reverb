package com.yuyin.reverb.playback.translate

import com.yuyin.reverb.data.assets.ModelCatalog
import com.yuyin.reverb.data.model.TranscribedSegment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * 逐字稿翻译的口径（语言判定 / 方向 / 缓存键）。
 *
 * 这些判据与 Apple 端 `TranscriptTranslation.swift`、鸿蒙端 `TranscriptTranslation.ets` 是同一套语义；
 * 这里覆盖最容易判错的几类稿子：日文（汉字 + 假名）、韩文、法语、西语 —— 它们都不能被当成英文或中文。
 */
class TranscriptTranslationTest {

    private fun seg(text: String, start: Int = 0) = TranscribedSegment(text, start, start + 1000)

    private fun segs(vararg texts: String) = texts.mapIndexed { i, t -> seg(t, i * 1000) }

    @Test
    fun `英文稿判成 en`() {
        val text = "Hello and welcome to the podcast. Today we are going to talk about " +
            "technology and the future of work, and why it matters to all of us."
        assertEquals(TranscriptTranslation.EN, TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `简体中文稿判成 zh-Hans`() {
        val text = "大家好，欢迎收听本期节目。今天我们来聊一聊人工智能对工作的影响，以及我们应该怎么面对这些变化。"
        assertEquals(TranscriptTranslation.ZH_HANS, TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `繁体中文稿判成 zh-Hant`() {
        val text = "大家好，歡迎收聽本期節目。今天我們來聊一聊人工智慧對工作的影響，以及我們應該怎麼面對這些變化。"
        assertEquals(TranscriptTranslation.ZH_HANT, TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `法语稿不当中英处理`() {
        val text = "Bonjour à tous et bienvenue dans ce podcast. Aujourd'hui nous parlons de " +
            "l'avenir du travail et des outils numériques. Vous pouvez nous écrire pour donner votre avis."
        assertNull(TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `西语稿不当中英处理`() {
        val text = "Hola a todos y bienvenidos a este podcast. Hoy hablamos sobre el futuro del trabajo " +
            "y de las herramientas digitales. Puedes escribirnos para darnos tu opinión sobre este tema."
        assertNull(TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `日文稿不因含汉字被判成中文`() {
        val text = "こんにちは、ポッドキャストへようこそ。今日はテクノロジーと仕事の未来について話します。"
        assertNull(TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `韩文稿不当中英处理`() {
        val text = "안녕하세요, 팟캐스트에 오신 것을 환영합니다. 오늘은 기술과 일의 미래에 대해 이야기합니다."
        assertNull(TranscriptTranslation.sourceLanguage(segs(text)))
    }

    @Test
    fun `空稿与纯符号稿判不出来`() {
        assertNull(TranscriptTranslation.sourceLanguage(emptyList()))
        assertNull(TranscriptTranslation.sourceLanguage(segs("   ", "12345 !!!")))
    }

    @Test
    fun `方向固定为中英互译`() {
        assertEquals(TranscriptTranslation.EN, TranscriptTranslation.targetFor(TranscriptTranslation.ZH_HANS))
        assertEquals(TranscriptTranslation.EN, TranscriptTranslation.targetFor(TranscriptTranslation.ZH_HANT))
        assertEquals(TranscriptTranslation.ZH_HANS, TranscriptTranslation.targetFor(TranscriptTranslation.EN))
        assertNull(TranscriptTranslation.targetFor("fr"))
        assertTrue(TranscriptTranslation.isChinese(TranscriptTranslation.ZH_HANS))
        assertTrue(TranscriptTranslation.isChinese(TranscriptTranslation.ZH_HANT))
    }

    @Test
    fun `摘要随目标语言与正文变化`() {
        val a = segs("Hello world.", "This is a test.")
        val b = segs("Hello world.", "This is a test!")
        val d1 = TranscriptTranslation.digest(a, TranscriptTranslation.ZH_HANS)
        val d2 = TranscriptTranslation.digest(a, TranscriptTranslation.ZH_HANS)
        val d3 = TranscriptTranslation.digest(b, TranscriptTranslation.ZH_HANS)
        val d4 = TranscriptTranslation.digest(a, TranscriptTranslation.EN)
        assertEquals(d1, d2)
        assertNotEquals(d1, d3)
        assertNotEquals(d1, d4)
        assertEquals(64, d1.length)
    }

    @Test
    fun `缓存文件名保留归属并清洗非法字符`() {
        val name = TranscriptTranslation.cacheFileName("abc:def/123", "en", "zh-Hans")
        assertEquals("abc_def_123.en.zh-Hans.translation.json", name)
        val long = TranscriptTranslation.cacheFileName("x".repeat(200), "zh-Hans", "en")
        assertTrue(long.endsWith(".zh-Hans.en.translation.json"))
        assertTrue(long.substringBefore('.').length <= 120)
    }

    @Test
    fun `两个方向与模型清单逐项对得上`() {
        assertEquals(">>cmn_Hans<<", TranslationDirection.EN_ZH.prefix)
        assertEquals("", TranslationDirection.ZH_EN.prefix)
        for (dir in TranslationDirection.values()) {
            val names = dir.model.files.map { it.name }.toSet()
            assertTrue(OpusMtEngine.encoderFile(dir) in names)
            assertTrue(OpusMtEngine.decoderFile(dir) in names)
            assertTrue(OpusMtEngine.tokenizerFile(dir) in names)
        }
        assertEquals(ModelCatalog.translationModels, listOf(ModelCatalog.translateEnZh, ModelCatalog.translateZhEn))
        assertEquals(
            TranslationDirection.EN_ZH,
            TranslationDirection.forLanguages("en", "zh-Hans")
        )
        assertEquals(
            TranslationDirection.ZH_EN,
            TranslationDirection.forLanguages("zh-Hant", "en")
        )
        assertNull(TranslationDirection.forLanguages("fr", "zh-Hans"))
    }
}
