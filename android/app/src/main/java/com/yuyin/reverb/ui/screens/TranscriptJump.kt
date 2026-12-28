package com.yuyin.reverb.ui.screens

/** 连续定位按最后一次操作重新计时，返回点仍是第一次操作前的位置。 */
internal data class TranscriptJump(val originMs: Long, val targetMs: Long, val expiresAt: Long, val line: Int) {
    fun remainingHighlight(now: Long): Long =
        (expiresAt - WINDOW_MS + HIGHLIGHT_MS - now).coerceIn(0L, HIGHLIGHT_MS)

    companion object {
        const val HIGHLIGHT_MS = 1_200L
        const val WINDOW_MS = 6_000L

        fun record(previous: TranscriptJump?, positionMs: Long, targetMs: Long, now: Long, line: Int = -1): TranscriptJump {
            val origin = previous?.takeIf { now < it.expiresAt }?.originMs ?: positionMs
            return TranscriptJump(origin, targetMs, now + WINDOW_MS, line)
        }
    }
}
