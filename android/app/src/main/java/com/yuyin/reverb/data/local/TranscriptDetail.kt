package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.TranscribedSegment

enum class TranscriptOrigin { PUBLISHER, DEVICE, UNKNOWN }

internal enum class TranscriptTiming { LINES, WORDS, MIXED }

/** 单句只有一个起点时，逐词跟读与逐句没有区别。 */
internal fun transcriptTiming(lines: List<TranscribedSegment>): TranscriptTiming {
    var words = false
    var plain = false
    for (line in lines) {
        val timed = line.words
        if (timed.isNullOrEmpty()) plain = true
        else if (timed.any { it.startMs > timed.first().startMs }) words = true
        if (plain && words) return TranscriptTiming.MIXED
    }
    return if (words) TranscriptTiming.WORDS else TranscriptTiming.LINES
}
