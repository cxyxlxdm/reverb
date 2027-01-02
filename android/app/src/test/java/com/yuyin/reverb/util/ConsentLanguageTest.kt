package com.yuyin.reverb.util

import java.io.File
import java.util.Locale
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element

class ConsentLanguageTest {
    @Test fun systemAndExplicitLanguages() {
        val korean = Locale.KOREA
        assertEquals("ko", LocaleUtil.consentTag(korean, ""))
        assertEquals("en", LocaleUtil.languageTag(korean))
        assertEquals("", LocaleUtil.appSelection(""))
        assertEquals("en", LocaleUtil.appSelection("ko"))
        for (tag in LocaleUtil.appLanguages.keys) {
            assertEquals(tag, LocaleUtil.consentTag(korean, tag))
            assertEquals(tag, LocaleUtil.appSelection(tag))
        }
        for ((tag, expected) in mapOf(
            "zh" to "zh-CN", "zh-Hans-HK" to "zh-CN", "zh-Hant" to "zh-TW",
            "zh-HK" to "zh-TW", "zh-MO" to "zh-TW", "zh-TW" to "zh-TW",
            "fr-CA" to "fr", "es-MX" to "es", "en-US" to "en",
            "ja-JP" to "en", "de-DE" to "en", "ar" to "en", "und" to "en"
        )) assertEquals(tag, expected, LocaleUtil.consentTag(Locale.forLanguageTag(tag), ""))
    }

    @Test fun everyConsentLocaleHasAllDisclosuresAndActions() {
        val folders = mapOf("zh-CN" to "values", "zh-TW" to "values-zh-rTW", "en" to "values-en",
            "fr" to "values-fr", "es" to "values-es", "ko" to "values-ko")
        assertEquals(LocaleUtil.consentLanguages.keys, folders.keys)
        val parser = DocumentBuilderFactory.newInstance().newDocumentBuilder()
        fun strings(folder: String): Map<String, String> {
            val nodes = parser.parse(File("src/main/res/$folder/strings.xml")).getElementsByTagName("string")
            return (0 until nodes.length).associate {
                val node = nodes.item(it) as Element
                node.getAttribute("name") to node.textContent
            }
        }
        val base = strings("values")
        val required = base.keys.filter { it.startsWith("privacy_consent_") } +
            listOf("lib_music_privacy", "online_music_privacy", "privacy_accept", "privacy_decline",
                "privacy_read_full", "consent_app_language", "set_language", "lang_system", "action_cancel")
        val hosts = Regex("""[a-z0-9]+(?:[.][a-z0-9]+)+[.](?:ai|net|com|xyz|space)""")
        for ((tag, folder) in folders) {
            val translated = strings(folder)
            for (id in required) {
                assertTrue("$tag missing $id", !translated[id].isNullOrBlank())
                for (host in hosts.findAll(base.getValue(id))) {
                    assertTrue("$tag missing ${host.value} in $id", host.value in translated.getValue(id))
                }
            }
        }
    }
}
