package com.yuyin.reverb.ui.share

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.util.ResumeContext

/** 只保留出图需要的字段。封面地址只用于加载图片，不参与排版或命名。 */
internal class Moment(
    episode: Episode,
    val positionMs: Long,
    subscriptions: List<Podcast> = emptyList(),
    val notes: List<String> = emptyList(),
    hasAuth: (String) -> Boolean = { true }
) {
    private val channel = subscriptions.firstOrNull { episode.feedUrl.isNotBlank() && it.feedUrl == episode.feedUrl }
    val link = channel
        ?.takeIf { !it.isPaid && it.id.matches(Regex("[1-9][0-9]{0,14}")) && ResumeContext.permits(episode, hasAuth) }
        ?.let { "https://podcasts.apple.com/podcast/id${it.id}" }
    val artworkUrl = episode.artworkUrl
    val channelArtworkUrl = channel?.artworkUrl.orEmpty().takeUnless { it == artworkUrl }.orEmpty()
    val title = caption(episode.title)
    val podcastTitle = caption(episode.podcastTitle)

    fun caption(text: String) = clean(text)

    companion object {
        fun clean(text: String) = address.replace(text, "").trim().replace(Regex("""\s+"""), " ")
        // 私有源的标题有时直接回退到带令牌的 RSS / 音频地址。
        private val address = Regex("""(?i)(?:[a-z][a-z0-9+.-]*://|www\.)\S+""")
    }
}
