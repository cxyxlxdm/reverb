package com.yuyin.reverb.playback

import org.junit.Assert.assertEquals
import org.junit.Test

class SleepDeadlineTest {
    @Test fun elapsedTimeExtensionAndExpiry() {
        val timer = SleepDeadline()
        timer.start(100, 900000)
        assertEquals(777000L, timer.remaining(123100))
        assertEquals(1077000L, timer.extend(123199))
        assertEquals(1000L, timer.remaining(1200099))
        assertEquals(0L, timer.extend(1200100))
        timer.start(1300000, 15000)
        timer.cancel()
        assertEquals(0L, timer.extend(1301000))
    }
}
