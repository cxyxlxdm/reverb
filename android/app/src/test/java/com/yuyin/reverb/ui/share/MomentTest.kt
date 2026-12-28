package com.yuyin.reverb.ui.share

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.assertEquals
import org.junit.Test

class MomentTest {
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
