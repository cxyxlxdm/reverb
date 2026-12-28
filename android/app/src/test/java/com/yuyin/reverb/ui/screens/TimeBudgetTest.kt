package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.*
import org.junit.Test

class TimeBudgetTest {
    @Test fun compareBeforeRounding() {
        val ep = Episode("a", "a", "", "x", "", "")
        fun result(end: Long, rate: Float = 1.25f, played: Boolean = false) = timeNeeded(ep, end, 50000, played, rate, 18)
        assertEquals(18, result(1400000)?.minutes)
        assertNull(result(1401000))
        assertNull(result(1400001))
        assertNull(result(1400000, 1f))
        assertEquals(1, result(50001)?.minutes)
        assertNull(result(0))
        assertNull(result(60000, played = true))
        assertNull(timeNeeded(ep.copy(isLive = true), 5000, 0, false, 1f, 18))
    }
}
