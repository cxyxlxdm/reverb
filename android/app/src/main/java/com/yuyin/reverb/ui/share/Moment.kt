package com.yuyin.reverb.ui.share

import com.yuyin.reverb.data.model.Episode

/** 只保留出图需要的字段。封面地址只用于加载图片，不参与排版或命名。 */
internal class Moment(episode: Episode, val positionMs: Long) {
    val artworkUrl = episode.artworkUrl
    val title = caption(episode.title)
    val podcastTitle = caption(episode.podcastTitle)

    private fun caption(text: String) = address.replace(text, "").trim()

    private companion object {
        // 私有源的标题有时直接回退到带令牌的 RSS / 音频地址。
        val address = Regex("""(?i)(?:[a-z][a-z0-9+.-]*://|www\.)\S+""")
    }
}
