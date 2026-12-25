package com.yuyin.reverb.data.local

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import com.yuyin.reverb.data.model.Episode
import java.io.File

object LocalMusic {
    private val formats = setOf("mp3", "m4a", "aac", "wav", "flac", "ogg", "opus")
    fun folder(context: Context) = File(context.filesDir, "PrivateMusic")
    private fun valid(name: String) = !name.startsWith('.') && '/' !in name && '\\' !in name && '\u0000' !in name
    fun audio(name: String) = valid(name) && name.substringAfterLast('.', "").lowercase() in formats
    fun lyrics(name: String) = name.substringBeforeLast('.') + ".lrc"
    fun scan(context: Context) = folder(context).listFiles().orEmpty()
        .filter { it.isFile && audio(it.name) }.map { it.name }.sorted()
    fun episode(name: String, fallback: String): Episode {
        val stem = name.substringBeforeLast('.')
        val id = "local-music:" + name
        return Episode(id, stem.substringAfter(" - "), "", id, "", stem.substringBefore(" - ", fallback))
    }

    @Synchronized
    fun copy(context: Context, uri: Uri): Boolean = runCatching {
        require(uri.scheme == "content")
        val resolver = context.contentResolver
        val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        } ?: return false
        val lyric = name.endsWith(".lrc", true)
        require(valid(name) && (audio(name) || lyric))
        val dir = folder(context).apply { mkdirs() }
        val target = File(dir, if (lyric) lyrics(name) else name)
        require(!target.exists())
        val tmp = File.createTempFile(".import", null, dir)
        try {
            requireNotNull(resolver.openInputStream(uri)).use { input ->
                tmp.outputStream().use { out ->
                    val bytes = ByteArray(65536)
                    var total = 0L
                    while (true) {
                        val count = input.read(bytes)
                        if (count < 0) break
                        total += count
                        require(!lyric || total <= 1048576)
                        out.write(bytes, 0, count)
                    }
                    require(total > 0)
                }
            }
            tmp.renameTo(target)
        } finally { tmp.delete() }
    }.getOrDefault(false)

    fun parse(text: String): List<Pair<Long, String>> = text.lineSequence().flatMap { line ->
        val parts = line.split(']')
        parts.dropLast(1).mapNotNull { tag ->
            if (!tag.startsWith('[')) return@mapNotNull null
            val min = tag.drop(1).substringBefore(':').toLongOrNull() ?: return@mapNotNull null
            val sec = tag.substringAfter(':', "").toDoubleOrNull() ?: return@mapNotNull null
            if (min in 0..999 && sec >= 0 && sec < 60)
                (min * 60000 + Math.round(sec * 1000)) to parts.last() else null
        }
    }.sortedBy { it.first }.toList()
}
