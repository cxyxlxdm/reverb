package com.yuyin.reverb.ui.screens

import org.junit.Assert.assertEquals
import org.junit.Test

class TranscriptJumpTest {
    @Test fun threeSeeksPreserveFirstPositionAndRenewWindow() {
        val first = TranscriptJump.record(null, 33333, 4000, 0)
        val second = TranscriptJump.record(first, 5200, 15000, 5000)
        val third = TranscriptJump.record(second, 17000, 3000, 10000)
        assertEquals(33333L, third.originMs)
        assertEquals(3000L, third.targetMs)
        assertEquals(16000L, third.expiresAt)
    }

    @Test fun duplicateTimesHighlightOnlyTheLastTappedRowAndFadeBeforeUndoExpires() {
        val a = TranscriptJump.record(null, 2000, 7000, 500, 8)
        val b = TranscriptJump.record(a, 7000, 7000, 1000, 9)
        assertEquals(9, b.line)
        assertEquals(2000L, b.originMs)
        assertEquals(1200L, b.remainingHighlight(1000))
        assertEquals(0L, b.remainingHighlight(2200))
        assertEquals(7000L, b.expiresAt)
    }

    @Test fun expiredJumpDoesNotContaminateNextOrigin() {
        val first = TranscriptJump.record(null, 0, 32000, 12)
        val second = TranscriptJump.record(first, 38000, 2000, first.expiresAt)
        assertEquals(38000L, second.originMs)
    }
}
