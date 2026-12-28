package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.R
import org.junit.Assert.assertEquals
import org.junit.Test

class SettingsIndexTest {
    private fun search(query: String) = findPreferences(query) { id ->
        when (id) {
            R.string.nav_radio -> "直播电台"
            R.string.pref_radio_alias -> "广播 电台目录"
            R.string.set_radio_mode -> "随心听模式"
            R.string.pref_mode_alias -> "随机 情境 连播"
            R.string.pref_models -> "离线模型"
            R.string.pref_model_alias -> "语音识别 转写"
            R.string.set_restore -> "恢复备份"
            R.string.set_export_opml -> "导出订阅（OPML）"
            R.string.set_import_opml -> "导入订阅（OPML）"
            R.string.pref_opml -> "交换订阅 · OPML"
            R.string.set_wifi_only -> "Wi-Fi"
            else -> ""
        }
    }

    @Test fun broadcastsAndPodcastMixAreIndependent() {
        for (q in listOf("电台", " 广播 ", "直播电台")) assertEquals(listOf(Preference.RADIO), search(q))
        for (q in listOf("随心听", "情境", "随机")) assertEquals(listOf(Preference.MIX), search(q))
    }

    @Test fun searchUsesAliasesAndTrimsWhitespace() {
        for (q in listOf("模型", " 转写 ")) assertEquals(listOf(Preference.MODELS), search(q))
        assertEquals(listOf(Preference.WIFI), search("wi-fi"))
        assertEquals(emptyList<Preference>(), search("  "))
    }

    @Test fun searchShowsThePurposeBeforeOpeningAnyFilePicker() {
        assertEquals(listOf(Preference.EXCHANGE), search("opml"))
        assertEquals(listOf(Preference.MOVE), search("恢复"))
    }

    @Test fun storageIncludesEachCategoryOnce() {
        assertEquals(0L, StorageSummary(0, 0, 0).total)
        assertEquals(6_000_000_000L, StorageSummary(1_000_000_000, 2_000_000_000, 3_000_000_000).total)
    }
}
