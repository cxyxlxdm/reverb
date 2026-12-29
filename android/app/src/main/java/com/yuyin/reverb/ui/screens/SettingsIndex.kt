package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.BuildConfig
import com.yuyin.reverb.R
import com.yuyin.reverb.playback.asr.AsrFactory

/** 搜索直接复用页面中的行。每个功能只有一个标识，即使可以从多个分组进入。 */
internal enum class Preference(val title: Int, val alias: Int? = null) {
    HOME(R.string.settings), FIND(R.string.pref_find),
    PLAYER(R.string.pref_player), TEXT(R.string.pref_text), NOTIFY(R.string.set_updates),
    APPEARANCE(R.string.pref_look), CONTENT(R.string.pref_content, R.string.set_features),
    STORAGE(R.string.pref_storage), BACKUP(R.string.pref_backup), LAN(R.string.set_lan_sync),
    LOG(R.string.pref_log), ABOUT(R.string.set_about),
    SPEED(R.string.set_default_speed, R.string.pref_speed_alias),
    REWIND(R.string.set_skip_back), FORWARD(R.string.set_skip_fwd),
    CAST(R.string.a11y_cast), SPECTRUM(R.string.set_spectrum),
    TRANSCRIBE(R.string.pref_transcribe), SPEECH_LANGUAGE(R.string.pref_asr_language),
    ORIGINAL(R.string.pref_original), HIGHLIGHT(R.string.set_word_highlight),
    MODELS(R.string.pref_models, R.string.pref_model_alias),
    ASR(R.string.model_row_title), EN_ZH(R.string.translate_model_row_en_zh),
    ZH_EN(R.string.translate_model_row_zh_en),
    THEME(R.string.set_theme), COLOR(R.string.set_accent), FONT(R.string.set_font),
    LANGUAGE(R.string.set_language), THIRD_PARTY(R.string.third_party_content_title),
    REGION(R.string.set_region), MIX(R.string.set_radio_mode, R.string.pref_mode_alias),
    MUSIC_MODULE(R.string.mod_music), BILI_MODULE(R.string.mod_bilibili),
    RADIO(R.string.nav_radio, R.string.pref_radio_alias),
    WIFI(R.string.set_wifi_only), FILES(R.string.pref_offline, R.string.set_clear_downloads), CACHE(R.string.set_clear_cache),
    CLEAR_FILES(R.string.set_clear_downloads), HISTORY(R.string.set_clear_history),
    MOVE(R.string.pref_move), EXCHANGE(R.string.pref_opml),
    EXPORT(R.string.set_full_backup), RESTORE(R.string.set_restore),
    IMPORT_OPML(R.string.set_import_opml), EXPORT_OPML(R.string.set_export_opml),
    ENABLE_LAN(R.string.set_lan_sync), PAIR(R.string.pref_pair),
    PREVIEW(R.string.pref_review), CLEAR_LOG(R.string.set_clear_log),
    SHARE(R.string.set_share_log), MAIL(R.string.set_mail_log), SAVE(R.string.log_export),
    ABOUT_INFO(R.string.set_about), GUIDE(R.string.guide_title), PRIVACY(R.string.set_privacy), LICENSES(R.string.set_licenses),
    VERSION(R.string.set_version), UPDATE(com.yuyin.reverb.update.updateSettingTitle);

    val available: Boolean get() = when (this) {
        REGION, MIX -> BuildConfig.CATALOG
        TRANSCRIBE, SPEECH_LANGUAGE, ASR -> AsrFactory.HAS_ENGINE
        SPECTRUM -> BuildConfig.SPECTRUM
        UPDATE -> title != 0
        else -> true
    }
}

internal fun findPreferences(query: String, label: (Int) -> String): List<Preference> {
    val term = query.trim()
    if (term.isEmpty()) return emptyList()
    return Preference.entries.filter { item ->
        item != Preference.HOME && item != Preference.FIND && item != Preference.ABOUT_INFO &&
            item != Preference.ENABLE_LAN && item != Preference.CLEAR_FILES &&
            item.available && (label(item.title).contains(term, ignoreCase = true) ||
            item.alias?.let { label(it).contains(term, ignoreCase = true) } == true)
    }.map { item ->
        when (item) {
            Preference.EXPORT, Preference.RESTORE -> Preference.MOVE
            Preference.IMPORT_OPML, Preference.EXPORT_OPML -> Preference.EXCHANGE
            else -> item
        }
    }.distinct()
}
