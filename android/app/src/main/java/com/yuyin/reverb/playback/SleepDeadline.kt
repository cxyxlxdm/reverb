package com.yuyin.reverb.playback

/** elapsedRealtime includes deep sleep. Extending keeps the original sub-second deadline. */
internal class SleepDeadline {
    private var end = 0L
    fun start(now: Long, duration: Long) { end = now + duration }
    fun cancel() { end = 0L }
    fun remaining(now: Long) = ((end - now).coerceAtLeast(0) + 999) / 1000 * 1000
    fun extend(now: Long): Long {
        if (end > now) end += 300000
        return remaining(now)
    }
}
