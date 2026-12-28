package com.yuyin.reverb.ui.share

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.assertEquals
import org.junit.Test

class MomentTest {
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
