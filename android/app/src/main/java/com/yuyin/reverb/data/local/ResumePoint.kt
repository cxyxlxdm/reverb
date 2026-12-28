package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.HistoryEntry
import org.json.JSONObject

/** 已从播放历史移除的进度。与 Apple 端共享毫秒口径和 ShortHash.hex16 键。 */
data class ResumePoint(val positionMs: Long, val durationMs: Long, val updatedAtMs: Long) {
    val valid: Boolean get() = positionMs > 0 && (durationMs <= 0 || positionMs < durationMs)

    companion object {
        private val validKey = Regex("[a-f0-9]{16}")

        fun decode(obj: JSONObject?): Map<String, ResumePoint> = buildMap {
            if (obj == null) return@buildMap
            for (key in obj.keys()) {
                if (!validKey.matches(key)) continue
                val row = obj.optJSONObject(key) ?: continue
                val point = ResumePoint(row.optLong("positionMs"), row.optLong("durationMs"), row.optLong("updatedAtMs"))
                if (point.valid) put(key, point)
            }
        }

        fun encode(points: Map<String, ResumePoint>) = JSONObject().apply {
            for ((key, point) in points) put(key, JSONObject()
                .put("positionMs", point.positionMs)
                .put("durationMs", point.durationMs)
                .put("updatedAtMs", point.updatedAtMs))
        }
    }
}

val HistoryEntry.hasResumePoint: Boolean
    get() = !played && positionMs > 0 && (durationMs <= 0 || positionMs < durationMs)
