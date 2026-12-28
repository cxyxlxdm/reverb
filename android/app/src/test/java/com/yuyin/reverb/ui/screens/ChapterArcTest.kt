package com.yuyin.reverb.ui.screens

import org.junit.Assert.*
import org.junit.Test

class ChapterArcTest {
    @Test fun currentSectionBoundsAndUnreliableTimes() {
        val starts = listOf(0, 600000, 1200000, 1800000, 2100000, 2400000, 2700000, 3000000)
        val progress = requireNotNull(chapterProgress(1560000, 3400000, starts))
        assertEquals(2, progress.index)
        assertEquals(0.6f, progress.fraction, 0.0001f)
        assertEquals(240000L, progress.remaining)
        assertNull(chapterProgress(3100000, 0, starts))
        for (invalid in listOf(emptyList(), listOf(0,0), listOf(-1,10), listOf(20,1), listOf(0,120)))
            assertNull(chapterProgress(50, 100, invalid))
    }
}
