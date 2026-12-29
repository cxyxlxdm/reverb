package com.yuyin.reverb.ui.share

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.assertEquals
import org.junit.Test

class MomentTest {
    @Test fun selectedLyricsPreserveOrderWithoutHiddenAddresses() {
        val ep = Episode("local-music:private.wav", "Demo", "", "", "", "QA")
        val song = MusicShare(ep, listOf("A", "file:///private/x", "B", "A"))
        assertEquals("A\nB\nA", song.lyrics)
        assertEquals("A\nB\nA\nDemo — QA", song.caption)
    }

    @Test fun shareMusicWithoutExposingStreamFileOrPrivateFields() {
        val song = Episode("netease-track:18", "夜航 https://private.invalid/key", "private", "netease://track/18", "", "山海")
        assertEquals("夜航 — 山海\nhttps://music.163.com/song?id=18", MusicShare(song).caption)
        val local = song.copy(id = "local-music:secret.mp3", audioUrl = "file:///private/song.mp3")
        assertEquals("夜航 — 山海", MusicShare(local).caption)
        assertEquals("夜航 — 山海", MusicShare(song.copy(id = "netease-track:19")).caption)
        val audius = song.copy(id = "audius-track:X42", audioUrl = "https://api.audius.co/v1/tracks/X42/stream")
        assertEquals("夜航 — 山海\nhttps://audius.co/embed/track/X42", MusicShare(audius).caption)
        assertEquals("夜航 — 山海", MusicShare(audius.copy(id = "audius-track:X42?key=x")).caption)
    }

    @Test fun artworkOnlyFallsBackToADistinctMatchingSubscription() {
        val ep = Episode("e", "title", "", "", "episode", "show", feedUrl = "rss")
        val show = com.yuyin.reverb.data.model.Podcast("1", "show", "", "channel", "rss")
        assertEquals("channel", Moment(ep, 0, listOf(show)).channelArtworkUrl)
        assertEquals("", Moment(ep, 0, listOf(show.copy(artworkUrl = "episode"))).channelArtworkUrl)
        assertEquals("", Moment(ep, 0, listOf(show.copy(feedUrl = "other"))).channelArtworkUrl)
        assertEquals("", Moment(ep.copy(feedUrl = ""), 0, listOf(show.copy(feedUrl = ""))).channelArtworkUrl)
    }

    @Test fun creditIsOptionalAndOnlyContainsTheWebsite() {
        val name = Moment.clean("夜航船 https://example.org/rss?token=test")
        assertEquals("夜航船", ShareCards.shareText(name, "来自余音 · Reverb", false))
        assertEquals("夜航船\n\n来自余音 · Reverb\nhttps://cxyxl.cn/reverb/",
            ShareCards.shareText(name, "来自余音 · Reverb", true))
    }

    @Test fun publicShowRequiresCatalogAndNonPrivateSource() {
        val ep = Episode("e", "a", "", "https://example.org/a", "", "b", feedUrl = "https://example.org/rss")
        val podcast = com.yuyin.reverb.data.model.Podcast("123", "b", "", "", ep.feedUrl)
        assertEquals("https://podcasts.apple.com/podcast/id123", Moment(ep, 0, listOf(podcast)) { false }.link)
        assertEquals(null, Moment(ep, 0, listOf(podcast)) { true }.link)
        assertEquals(null, Moment(ep, 0, listOf(podcast.copy(id = ep.feedUrl))) { false }.link)
        assertEquals(null, Moment(ep, 0, listOf(podcast.copy(isPaid = true))) { false }.link)
    }

    @Test fun privateFeedAndAudioFallbacksAreNotPrinted() {
        val feed = "https://guest:secret@example.com/feed?token=private"
        val audio = "HTTPS://example.com/audio?sign=private"
        val episode = Episode(audio, "雨声 $audio", "私密简介", audio, "", feed, feedUrl = feed)
        val moment = Moment(episode, 12345)
        assertEquals("雨声", moment.title)
        assertEquals("", moment.podcastTitle)
        assertEquals(12345L, moment.positionMs)
    }

    @Test fun normalTitlesRemainIntact() {
        val moment = Moment(Episode("1", "S1/E2 · 00:30", "", "", "", "山海来信"), 0)
        assertEquals("S1/E2 · 00:30", moment.title)
        assertEquals("山海来信", moment.podcastTitle)
    }
}
