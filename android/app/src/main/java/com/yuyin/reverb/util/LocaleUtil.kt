package com.yuyin.reverb.util

import android.content.Context
import android.content.res.Configuration
import java.util.Locale

object LocaleUtil {
    // 语言名用母语写，用户即使不懂当前界面也能找回自己的语言。
    val appLanguages = mapOf(
        "zh-CN" to "简体中文", "zh-TW" to "繁體中文",
        "en" to "English", "fr" to "Français", "es" to "Español"
    )

    fun languageTag(locale: Locale): String = when (locale.language) {
        "zh" -> if (locale.script == "Hant" ||
            (locale.script.isEmpty() && locale.country in setOf("TW", "HK", "MO"))
        ) "zh-TW" else "zh-CN"
        "en", "fr", "es" -> locale.language
        else -> "en" // Android 的无限定资源是简中，未支持的系统语言应显式回退到英文。
    }

    val consentLanguages = appLanguages + ("ko" to "한국어")

    fun consentTag(system: Locale, selection: String): String =
        selection.takeIf { it in consentLanguages }
            ?: if (system.language == "ko") "ko" else languageTag(system)

    // 自动模式继续跟随系统。手选韩语时只在同意页使用韩语，应用界面用英文。
    fun appSelection(selection: String): String = when (selection) {
        "ko" -> "en"
        in appLanguages -> selection
        else -> ""
    }

    fun localized(base: Context, locale: Locale): Context {
        // 只覆盖语言，避免把横竖屏、夜间模式和字体缩放一起固定在创建时的值。
        return base.createConfigurationContext(Configuration().apply { setLocale(locale) })
    }

    fun wrap(base: Context): Context {
        val tag = base.getSharedPreferences("reverb_settings", Context.MODE_PRIVATE)
            .getString("language", "").orEmpty()
        if (tag in appLanguages) {
            val locale = Locale.forLanguageTag(tag)
            Locale.setDefault(locale)
            return localized(base, locale)
        }
        val system = base.resources.configuration.locales[0]
        // 保留设备地区和语音识别的系统语言。只覆盖界面资源，不改全局 Locale。
        if (system.language in listOf("en", "es", "fr")) return base
        val ui = if (system.language == "zh") Locale.forLanguageTag(languageTag(system))
            else Locale("en", system.country)
        return localized(base, ui)
    }
}
