package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.model.Episode
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.TimeUnit

data class OnlineSong(val id: String, val title: String, val artist: String, val seconds: Int)

object OnlineMusic {
    private val client by lazy {
        OkHttpClient.Builder().followRedirects(false).callTimeout(15, TimeUnit.SECONDS).build()
    }
    private val track = Regex("[a-zA-Z0-9]{1,32}")
    private val net = Regex("""https?://(?:y\.)?music\.163\.com/(?:#/|m/)?(song|playlist)\?([^\s#]+)""")
    private val numeric = Regex("[1-9][0-9]{0,18}")

    // 仅从完整分享链接提取编号，浏览器永远不加载输入的 URL。
    fun netEaseURL(input: String): String? {
        val m = net.matchEntire(input.trim()) ?: return null
        val id = m.groupValues[2].split('&').singleOrNull { it.startsWith("id=") }?.drop(3) ?: return null
        if (!numeric.matches(id)) return null
        val song = m.groupValues[1] == "song"
        return "https://music.163.com/m/outchain/player?type=" + (if (song) "2" else "0") +
            "&id=" + id + "&auto=0&height=" + (if (song) "66" else "380")
    }

    fun playerURL(id: String): String {
        require(track.matches(id))
        return "https://api.audius.co/v1/tracks/$id/stream"
    }

    fun episode(song: OnlineSong) = Episode(
        id = "audius-track:" + song.id, title = song.title, description = "",
        audioUrl = playerURL(song.id), artworkUrl = "", podcastTitle = song.artist,
        durationSec = song.seconds.toLong()
    )

    fun parse(body: String): List<OnlineSong> {
        val data = JSONObject(body).getJSONArray("data")
        val songs = linkedMapOf<String, OnlineSong>()
        for (i in 0 until data.length()) {
            val row = data.optJSONObject(i) ?: continue
            val id = row.opt("id") as? String ?: continue
            val title = (row.opt("title") as? String)?.trim() ?: continue
            if (!track.matches(id) || title.isEmpty() || row.opt("is_available") != true ||
                row.opt("is_unlisted") != false || row.opt("is_streamable") != true ||
                row.opt("is_stream_gated") != false ||
                (row.optJSONArray("access_authorities")?.length() ?: 0) > 0 ||
                (row.optJSONArray("allowed_api_keys")?.length() ?: 0) > 0 || row.optJSONObject("access")?.opt("stream") != true) continue
            songs[id] = OnlineSong(id, title, row.optJSONObject("user")?.optString("name").orEmpty(),
                row.optInt("duration").coerceAtLeast(0))
        }
        return songs.values.toList()
    }

    fun search(term: String): List<OnlineSong> = try {
        request(term, 20)
    } catch (_: java.net.ProtocolException) {
        request(term, 8)
    } catch (_: java.io.EOFException) {
        request(term, 8)
    }

    private fun request(term: String, limit: Int): List<OnlineSong> {
        val url = "https://api.audius.co/v1/tracks/search".toHttpUrl().newBuilder()
            .addQueryParameter("query", term).addQueryParameter("limit", limit.toString()).build()
        return client.newCall(Request.Builder().url(url).build()).execute().use {
            check(it.isSuccessful)
            val source = checkNotNull(it.body).source()
            check(!source.request(4L * 1024 * 1024 + 1))
            parse(source.readUtf8())
        }
    }
}
