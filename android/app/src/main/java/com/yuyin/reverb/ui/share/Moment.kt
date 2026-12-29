package com.yuyin.reverb.ui.share

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.util.ResumeContext
import com.yuyin.reverb.data.remote.NeteaseSource
import com.yuyin.reverb.data.remote.OnlineMusic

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

/** 打开预览时冻结曲目信息。只从通过校验的歌曲编号重建公开页面。 */
internal class MusicShare(ep: Episode, excerpt: List<String> = emptyList()) {
    val lyrics = excerpt.map(Moment::clean).filter(String::isNotEmpty).joinToString("\n")
    val title = Moment.clean(ep.title)
    val artist = Moment.clean(ep.podcastTitle)
    val artwork = if (ep.isOnlineMusic) ep.artworkUrl else ""
    private val page = when {
        ep.isNeteaseMusic -> NeteaseSource.trackId(ep.audioUrl)
            ?.takeIf { ep.id == "netease-track:" + it }
            ?.let { OnlineMusic.NetEaseLink(true, it, null).publicURL }
        ep.id.startsWith("audius-track:") -> ep.id.removePrefix("audius-track:")
            .takeIf { it.matches(Regex("[a-zA-Z0-9]{1,32}")) && ep.audioUrl == OnlineMusic.playerURL(it) }
            ?.let { "https://audius.co/embed/track/" + it }
        else -> null
    }
    val caption = listOfNotNull(lyrics, listOf(title, artist).filter { it.isNotEmpty() }.joinToString(" — "), page)
        .filter { it.isNotEmpty() }.joinToString("\n")
}
