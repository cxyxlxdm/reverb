package com.yuyin.reverb.ui.screens

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import com.yuyin.reverb.data.model.TranscribedSegment
import com.yuyin.reverb.data.model.TranscribedWord
import org.junit.Assert.*
import org.junit.Test

class TranscriptHighlightTest {
    @Test fun goldSearchTextKeepsContrastAndUnderlineInBothModes() {
        for (dark in listOf(true, false)) {
            val style = searchHighlight(dark)
            val ink = style.color.luminance()
            val paper = style.background.luminance()
            assertTrue((maxOf(ink, paper) + .05) / (minOf(ink, paper) + .05) >= 4.5)
            assertEquals(TextDecoration.Underline, style.textDecoration)
            assertNull(style.fontWeight)
        }
    }

    @Test fun matchSpanningTwoWordsPreservesPlaybackEmphasisAndOriginalText() {
        val seg = TranscribedSegment("one two", 0, 2000,
            listOf(TranscribedWord("one ", 0, 1000), TranscribedWord("two", 1000, 2000)))
        for (words in listOf(true, false)) {
            val line = karaokeLine(seg, true, 1200, Color.Red, Color.Gray, words, listOf(2..5), searchHighlight(false))
            assertEquals(seg.text, line.text)
            val spans = line.spanStyles
            assertTrue(spans.any { it.item.fontWeight == if (words) FontWeight.Bold else FontWeight.SemiBold })
            assertTrue(spans.any { it.start == 2 && it.end == 6 && it.item.textDecoration == TextDecoration.Underline })
        }
    }
}
