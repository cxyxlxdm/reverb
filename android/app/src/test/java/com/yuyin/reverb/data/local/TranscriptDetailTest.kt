package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.TranscribedSegment
import com.yuyin.reverb.data.model.TranscribedWord
import org.junit.Assert.assertEquals
import org.junit.Test

class TranscriptDetailTest {
    private val line = TranscribedSegment("渡口", 0, 900)
    private fun words(at: Int) = line.copy(words = listOf(
        TranscribedWord("渡", 0, at), TranscribedWord("口", at, 900)
    ))

    @Test fun onlyOfferWordTimingWhenThereIsMoreThanOneStart() {
        assertEquals(TranscriptTiming.LINES, transcriptTiming(listOf(line)))
        assertEquals(TranscriptTiming.LINES, transcriptTiming(listOf(words(0))))
        assertEquals(TranscriptTiming.WORDS, transcriptTiming(listOf(words(400))))
        assertEquals(TranscriptTiming.MIXED, transcriptTiming(listOf(line, words(400))))
    }
}
