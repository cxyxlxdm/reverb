package com.yuyin.reverb.util

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.TranscribedSegment
import java.net.URI
import java.security.MessageDigest

object ResumeContext {
    fun version(ep: Episode): String {
        val parts = listOf(ep.id, ep.audioUrl, ep.pubDate, ep.durationSec.toString())
        return MessageDigest.getInstance("SHA-256").digest(parts.joinToString("\n").toByteArray())
            .joinToString("") { "%02x".format(it.toInt() and 255) }
    }

    fun permits(ep: Episode, hasAuth: (String) -> Boolean): Boolean {
        if (ep.isLive || ep.feedUrl.isBlank() || ep.audioUrl.isBlank()) return false
        return listOf(ep.feedUrl, ep.audioUrl, ep.transcriptUrl, ep.chaptersUrl).filter(String::isNotEmpty).all { raw ->
            val url = runCatching { URI(raw) }.getOrNull() ?: return@all false
            url.scheme in setOf("https", "http") && !url.host.isNullOrEmpty() && url.userInfo == null &&
                !raw.contains("private", ignoreCase = true) && !hasAuth(raw) &&
                !Regex("(?i)(key|auth|token|signature|password|secret)").containsMatchIn(url.query.orEmpty())
        }
    }

    fun sentence(lines: List<TranscribedSegment>, at: Long): String? {
        val marks = "。！？.!?"
        var buffer = ""
        var last: String? = null
        var previous = 0
        for (line in lines) {
            if (line.startMs < previous || line.endMs <= line.startMs) return null
            previous = line.startMs
            if (line.endMs > at) break
            if (at - line.endMs > 60_000) continue
            val text = line.text.trim()
            if (buffer.isNotEmpty() && (text.firstOrNull()?.code ?: 128) < 128) buffer += " "
            buffer += text
            val cut = buffer.indexOfLast { it in marks }
            if (cut >= 0) {
                val start = buffer.take(cut).indexOfLast { it in marks } + 1
                val result = buffer.substring(start, cut + 1).trim()
                if (result.length > 1) last = result.takeIf { it.length <= 160 }
                buffer = buffer.drop(cut + 1)
            } else if (buffer.length > 160) buffer = ""
        }
        return last
    }
}
