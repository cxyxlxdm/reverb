package com.yuyin.reverb.util

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.TranscribedSegment
import org.junit.Assert.*
import org.junit.Test

class ResumeContextTest {
    @Test fun usesCompleteSentencesBeforePause() {
        val lines = listOf(TranscribedSegment("清晨。船到", 0, 1200),
            TranscribedSegment("岸了。未完", 1300, 2200), TranscribedSegment("的话。", 2300, 3000))
        assertNull(ResumeContext.sentence(lines, 1100))
        assertEquals("船到岸了。", ResumeContext.sentence(lines, 2400))
        assertNull(ResumeContext.sentence(lines, 65000))
    }

    @Test fun filtersPrivateAndChangedAudio() {
        val ep = Episode("id", "t", "", "https://audio.example/a", "", "p", feedUrl = "https://feed.example/rss")
        assertTrue(ResumeContext.permits(ep) { false })
        assertFalse(ResumeContext.permits(ep) { it == ep.feedUrl })
        assertFalse(ResumeContext.permits(ep.copy(feedUrl = ep.feedUrl + "?token=foo")) { false })
        assertNotEquals(ResumeContext.version(ep), ResumeContext.version(ep.copy(audioUrl = ep.audioUrl + "2")))
    }
}
