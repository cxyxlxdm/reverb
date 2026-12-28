package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.model.MusicArtist
import com.yuyin.reverb.data.model.Episode
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.TimeUnit

data class OnlineSong(val id: String, val title: String, val artist: String, val seconds: Int, val userId: String = "")

object OnlineMusic {
    private val client by lazy {
        OkHttpClient.Builder().followRedirects(false).callTimeout(15, TimeUnit.SECONDS).build()
    }
    private val track = Regex("[a-zA-Z0-9]{1,32}")
    private val net = Regex("""https?://(?:y\.)?music\.163\.com/(?:#/|m/)?(song|playlist)\?([^\s#]+)""")
    private val numeric = Regex("[1-9][0-9]{0,18}")

    data class NetEaseLink(val song: Boolean, val id: String, val title: String?) {
        val publicURL: String get() = "https://music.163.com/" + (if (song) "song" else "playlist") + "?id=" + id
        val playerURL: String get() = "https://music.163.com/m/outchain/player?type=" + (if (song) "2" else "0") +
            "&id=" + id + "&auto=0&height=" + (if (song) "66" else "380")
    }

    // 只解析独立的完整链接。标题仅供本次展示，转发时重新生成不带分享者信息的地址。
    private val sharedLink = Regex("""(?:^|[\s：])((?:https?://)[^\s]+)""")
    private val sharedTitle = Regex("""《([^《》\r\n]{1,96})》""")

    fun netEaseLinks(input: String): List<NetEaseLink> {
        if (input.length > 8192) return emptyList()
        val result = linkedMapOf<String, NetEaseLink>()
        var start = 0
        for (match in sharedLink.findAll(input)) {
            val prefix = input.substring(start, match.range.first)
            start = match.range.last + 1
            val m = net.matchEntire(match.groupValues[1]) ?: continue
            val id = m.groupValues[2].split('&').singleOrNull { it.startsWith("id=") }?.drop(3) ?: continue
            if (!numeric.matches(id)) continue
            val title = sharedTitle.findAll(prefix).lastOrNull()?.groupValues?.get(1)
            val entry = NetEaseLink(m.groupValues[1] == "song", id, title)
            result.putIfAbsent(entry.publicURL, entry)
        }
        return result.values.toList()
    }

    fun netEaseURL(input: String): String? = netEaseLinks(input).singleOrNull()?.playerURL

    fun playerURL(id: String): String {
        require(track.matches(id))
        return "https://api.audius.co/v1/tracks/$id/stream"
    }

    fun episode(song: OnlineSong) = Episode(
        id = "audius-track:" + song.id, title = song.title, description = "",
        audioUrl = playerURL(song.id), artworkUrl = "", podcastTitle = song.artist,
        durationSec = song.seconds.toLong(), artists = listOfNotNull(MusicArtist.parse("audius:" + song.userId, song.artist))
    )

    val genres = listOf("Electronic", "Hip-Hop/Rap", "Jazz", "Pop", "R&B/Soul", "Rock", "Classical", "Lo-Fi", "Ambient", "Folk", "Reggae", "Alternative", "Latin", "Blues", "World", "Country", "Metal", "Punk", "Soundtrack", "House", "Techno", "Deep House", "Trap", "Dubstep")

    fun parse(body: String, genre: String? = null): List<OnlineSong> {
        val data = JSONObject(body).getJSONArray("data")
        val songs = linkedMapOf<String, OnlineSong>()
        for (i in 0 until data.length()) {
            val row = data.optJSONObject(i) ?: continue
            if (genre != null && row.optString("genre") != genre) continue
            val id = row.opt("id") as? String ?: continue
            val title = (row.opt("title") as? String)?.trim() ?: continue
            if (!track.matches(id) || title.isEmpty() || row.opt("is_available") != true ||
                row.opt("is_unlisted") != false || row.opt("is_streamable") != true ||
                row.opt("is_stream_gated") != false ||
                (row.optJSONArray("access_authorities")?.length() ?: 0) > 0 ||
                (row.optJSONArray("allowed_api_keys")?.length() ?: 0) > 0 || row.optJSONObject("access")?.opt("stream") != true) continue
            songs[id] = OnlineSong(id, title, row.optJSONObject("user")?.optString("name").orEmpty(),
                row.optInt("duration").coerceAtLeast(0), row.optJSONObject("user")?.optString("id").orEmpty())
        }
        return songs.values.toList()
    }

    fun search(term: String) = request(term, null)

    fun trending(genre: String?): List<OnlineSong> {
        require(genre == null || genre in genres)
        return request(null, genre)
    }

    private fun request(term: String?, genre: String?): List<OnlineSong> = try {
        request(term, genre, 20)
    } catch (_: java.net.ProtocolException) {
        request(term, genre, 8)
    } catch (_: java.io.EOFException) {
        request(term, genre, 8)
    }

    private fun request(term: String?, genre: String?, limit: Int): List<OnlineSong> {
        val url = "https://api.audius.co/v1/tracks/".toHttpUrl().newBuilder()
            .addPathSegment(if (term == null) "trending" else "search")
            .apply {
                if (term == null) addQueryParameter("time", "week") else addQueryParameter("query", term)
                if (genre != null) addQueryParameter("genre", genre)
            }.addQueryParameter("limit", limit.toString()).build()
        return client.newCall(Request.Builder().url(url).build()).execute().use {
            check(it.isSuccessful)
            val source = checkNotNull(it.body).source()
            check(!source.request(4L * 1024 * 1024 + 1))
            parse(source.readUtf8(), genre)
        }
    }
}
