package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.model.MusicArtist
import com.yuyin.reverb.data.local.NeteaseAuthStore
import com.yuyin.reverb.data.model.Episode
import kotlinx.coroutines.ensureActive
import okhttp3.FormBody
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject

/** 网易云曲目（搜索、歌单与歌曲详情都归成这一种）。 */
data class NeteaseSong(
    val id: String,
    val title: String,
    val artist: String,
    val seconds: Int,
    val artwork: String,
    val fee: Int,
    val artists: List<MusicArtist> = emptyList()
)

/**
 * 网易云的非公开只读接口。
 *
 * 搜索、曲目详情和歌单读取走网页端也在用的 `/api/` 明文接口；取播放地址必须走
 * EAPI（见 [NeteaseCrypto]）。匿名时服务端只给免费曲目整曲，付费/会员曲目会回
 * `freeTrialInfo`（试听片段）。余音不把试听当整曲播放，也不会拿它冒充完整时长；
 * 用户扫码登录后，账号本来有权播放的曲目才会拿到整曲地址。余音不保存账号密码，
 * 也不调用写接口（收藏、歌单修改、播放上报都不做）。
 *
 * 伪地址 `netease://track/<id>` 在 [Episode] 里只表示「这一首」，起播前才换取签名
 * 直链。直链有效期短，不能随历史或播放态快照落盘。
 */
class NeteaseSource(
    private val client: OkHttpClient,
    private val auth: NeteaseAuthStore
) {
    // 登录状态会随扫码变化，不能把首次请求时的 Cookie 缓存在对象里。
    private fun cookie(): String = auth.cookieHeader()

    data class Collection(val id: String, val name: String, val liked: Boolean, val subscribed: Boolean)

    /** 仅在用户主动打开账号歌单时读取。旧二维码响应可能缺少 userId，先向当前会话核实身份。 */
    fun collections(): List<Collection> {
        val session = checkNotNull(auth.auth.value)
        val headers = cookie()
        fun request(path: String, params: Map<String, String>): JSONObject {
            check(auth.auth.value == session)
            val response = JSONObject(form("https://music.163.com/api/$path", params, headers))
            check(auth.auth.value == session && response.optInt("code") == 200)
            return response
        }
        val profile = request("nuser/account/get", emptyMap())
        val uid = profile.optJSONObject("account")?.optString("id")?.takeIf(TRACK_ID::matches)
            ?: profile.optJSONObject("profile")?.optString("userId").orEmpty()
        check(TRACK_ID.matches(uid))
        val result = LinkedHashMap<String, Collection>()
        var offset = 0
        do {
            val response = request("user/playlist", mapOf("uid" to uid, "limit" to "200", "offset" to offset.toString()))
            val rows = response.getJSONArray("playlist")
            val count = result.size
            for (i in 0 until rows.length()) {
                val row = rows.optJSONObject(i) ?: continue
                val item = collection(row, uid) ?: continue
                result.putIfAbsent(item.id, item)
            }
            offset += rows.length()
        } while (response.optBoolean("more") && count < result.size && offset < 10000)
        return result.values.sortedByDescending { it.liked }
    }

    /** 仅在用户打开推荐或分类时查询。分类是平台歌单标签，不能当作曲名搜索。 */
    private fun discover(path: String, fields: Map<String, String> = emptyMap()): JSONObject {
        val session = auth.auth.value
        val root = JSONObject(form("https://music.163.com/api/" + path, fields, cookie()))
        check(auth.auth.value == session && root.optInt("code") == 200)
        return root
    }

    fun daily(): List<NeteaseSong> = songs(discover("v3/discovery/recommend/songs")
        .getJSONObject("data").getJSONArray("dailySongs"))

    /** 打开歌词页才按歌曲编号读取原文，不附带账号 Cookie。 */
    fun lyrics(ep: Episode): String {
        val id = trackId(ep.audioUrl)?.takeIf { ep.id == "netease-track:" + it } ?: return ""
        val root = JSONObject(form("https://music.163.com/api/song/lyric",
            mapOf("id" to id, "lv" to "-1", "kv" to "1", "tv" to "1")))
        check(root.optInt("code") == 200)
        return lyricText(root)
    }

    fun categories(): Map<String, List<String>> {
        val root = JSONObject(form("https://music.163.com/api/playlist/catalogue", emptyMap()))
        check(root.optInt("code") == 200)
        return parseCategories(root)
    }

    fun selections(category: String?): List<Selection> {
        val root = if (category == null) discover("personalized/playlist", mapOf("limit" to "30", "total" to "true", "n" to "1000"))
        else discover("playlist/list", mapOf("cat" to category, "limit" to "30", "order" to "hot", "offset" to "0", "total" to "true"))
        return parseSelections(root, category)
    }

    data class Selection(val id: String, val title: String, val cover: String, val count: Int)

    fun search(term: String, limit: Int = 30): List<NeteaseSong> {
        val body = form("https://music.163.com/api/cloudsearch/pc", linkedMapOf(
            "s" to term, "type" to "1", "limit" to limit.coerceIn(1, 100).toString(), "offset" to "0"
        ), cookie())
        val result = JSONObject(body).optJSONObject("result") ?: return emptyList()
        return songs(result.optJSONArray("songs"))
    }

    fun song(id: String): NeteaseSong? {
        if (!TRACK_ID.matches(id)) return null
        return details(listOf(id)).singleOrNull()
    }

    /** 读取歌单顺序里的前 500 首；歌单本身含大量曲目时只取前 500。 */
    fun playlist(id: String, limit: Int = MAX_PLAYLIST): List<NeteaseSong> {
        val bound = limit.coerceIn(1, MAX_PLAYLIST)
        if (!TRACK_ID.matches(id)) return emptyList()
        val body = form("https://music.163.com/api/v6/playlist/detail", linkedMapOf("id" to id, "n" to "0"), cookie())
        val playlist = JSONObject(body).optJSONObject("playlist") ?: return emptyList()
        val ids = ArrayList<String>()
        val trackIds = playlist.optJSONArray("trackIds")
        if (trackIds != null) for (i in 0 until trackIds.length()) {
            val row = trackIds.optJSONObject(i) ?: continue
            val trackId = row.opt("id")?.toString() ?: continue
            if (TRACK_ID.matches(trackId)) ids.add(trackId)
            if (ids.size >= bound) break
        }
        if (ids.isEmpty()) return songs(playlist.optJSONArray("tracks")).take(bound)
        return details(ids)
    }

    /**
     * 取某一首的整曲直链。所有音质档都拿不到整曲时返回 null（无版权、需会员或地区限制），
     * 由播放层提示「播不了」并保持上一首，不把 30 秒试听插进队列当成完整播放。
     */
    fun resolvePlayback(audioUrl: String): StreamResolution? {
        val id = trackId(audioUrl) ?: return null
        for (level in listOf("exhigh", "standard")) {
            val resolve = try {
                resolveLevel(id, level)
            } catch (_: Exception) {
                null
            }
            if (resolve != null) return resolve
        }
        return null
    }

    private fun resolveLevel(id: String, level: String): StreamResolution? {
        val header = JSONObject()
            .put("os", "pc")
            .put("appver", "3.0.6")
            .put("osver", "10.0.19045")
            .put("deviceId", auth.deviceId)
            .put("requestId", (20_000_000..30_000_000).random().toString())
        val payload = JSONObject()
            .put("ids", JSONArray().put(id.toLong()))
            .put("level", level)
            .put("encodeType", if (level == "standard") "mp3" else "flac")
            .put("header", header.toString())
        val path = "/api/song/enhance/player/url/v1"
        val params = NeteaseCrypto.encryptParams(path, payload.toString())
        val body = post("https://interface.music.163.com/eapi/song/enhance/player/url/v1",
            linkedMapOf("params" to params), cookie())
        val data = JSONObject(body).optJSONArray("data") ?: return null
        val row = data.optJSONObject(0) ?: return null
        if (row.optInt("code", 200) != 200) return null
        // 字段可能是 JSON null；不同 org.json 实现对 null 的 optString 行为不一致。
        if (row.isNull("url")) return null
        val url = row.optString("url").trim()
        if (url.isEmpty() || url == "null") return null
        // freeTrialInfo 非空 = 只下发试听片段。没有登录时很多付费曲目走这条路。
        if (!row.isNull("freeTrialInfo")) return null
        return StreamResolution(url)
    }

    // ---------------------------------------------------------------- 账号

    fun qrKey(): String? {
        val body = form("https://music.163.com/api/login/qrcode/unikey", linkedMapOf("type" to "3"), auth.identityCookie())
        return JSONObject(body).optString("unikey").takeIf { it.isNotBlank() }
    }

    data class QrState(val code: Int, val nickname: String, val avatar: String)

    /**
     * 轮询扫码状态。800 过期 / 801 等待 / 802 已扫码 / 803 成功。
     * 803 时把服务端下发的 `MUSIC_U` 与 `__csrf` 交给账号账本，之后取流才带会员态。
     */
    suspend fun qrCheck(key: String): QrState {
        val request = Request.Builder()
            .url("https://music.163.com/api/login/qrcode/client/login")
            .post(FormBody.Builder().add("key", key).add("type", "3").build())
            .header("User-Agent", UA)
            .header("Referer", "https://music.163.com/")
            .header("Cookie", auth.identityCookie())
            .build()
        client.newCall(request).execute().use { response ->
            val body = response.body?.string().orEmpty()
            val root = runCatching { JSONObject(body) }.getOrNull() ?: return QrState(-1, "", "")
            val code = root.optInt("code", -1)
            if (code == 803) {
                val pairs = LinkedHashMap<String, String>()
                // 服务端可能在 JSON 的 cookie 字段里给整串，也可能通过 Set-Cookie 下发。
                parseCookiePairs(root.optString("cookie"), pairs)
                for (value in response.headers("Set-Cookie")) {
                    val pair = value.substringBefore(';').trim()
                    if (pair.substringBefore('=').isNotBlank()) pairs[pair.substringBefore('=').trim()] = pair.substringAfter('=').trim()
                }
                val kept = pairs.filterKeys { it in SESSION_NAMES }
                check(!kept["MUSIC_U"].isNullOrEmpty())
                kotlin.coroutines.coroutineContext.ensureActive()
                if (auth.auth.value == null) {
                    auth.save(kept.entries.joinToString("; ") { "${it.key}=${it.value}" },
                        root.opt("userId")?.toString().orEmpty(), root.optString("nickname"))
                }
            }
            return QrState(code, root.optString("nickname"),
                root.optString("avatarUrl").ifBlank { root.optString("avatar") })
        }
    }

    // ---------------------------------------------------------------- 解析

    fun episode(song: NeteaseSong): Episode = Episode(
        id = "netease-track:" + song.id,
        title = song.title,
        description = "",
        audioUrl = pseudo(song.id),
        artworkUrl = song.artwork,
        podcastTitle = song.artist,
        durationSec = song.seconds.toLong(), artists = song.artists
    )

    private fun details(ids: List<String>): List<NeteaseSong> {
        val result = LinkedHashMap<String, NeteaseSong>()
        for (chunk in ids.chunked(200)) {
            val c = JSONArray()
            for (id in chunk) c.put(JSONObject().put("id", id.toLong()))
            val body = form("https://music.163.com/api/v3/song/detail", linkedMapOf("c" to c.toString()), cookie())
            for (song in songs(JSONObject(body).optJSONArray("songs"))) {
                if (song.id in chunk) result[song.id] = song
            }
        }
        return ids.mapNotNull { result[it] }
    }

    private fun songs(rows: JSONArray?): List<NeteaseSong> {
        if (rows == null) return emptyList()
        val songs = LinkedHashMap<String, NeteaseSong>()
        for (i in 0 until rows.length()) {
            val row = rows.optJSONObject(i) ?: continue
            val id = row.opt("id")?.toString() ?: continue
            if (!TRACK_ID.matches(id)) continue
            val title = row.optString("name").trim()
            if (title.isEmpty()) continue
            val artists = row.optJSONArray("ar") ?: row.optJSONArray("artists")
            val artist = ArrayList<String>()
            val credits = linkedMapOf<String, MusicArtist>()
            if (artists != null) for (j in 0 until artists.length()) {
                val person = artists.optJSONObject(j) ?: continue
                val label = person.optString("name").trim()
                if (label.isNotEmpty()) artist.add(label)
                MusicArtist.parse("netease:" + person.optString("id"), label)?.let { credits[it.id] = it }
            }
            val album = row.optJSONObject("al") ?: row.optJSONObject("album")
            val milliseconds = row.optLong("dt", row.optLong("duration", 0L))
            songs[id] = NeteaseSong(
                id = id,
                title = title,
                artist = artist.joinToString(" / "),
                seconds = (milliseconds / 1000).toInt().coerceAtLeast(0),
                artwork = album?.optString("picUrl").orEmpty(),
                fee = row.optInt("fee", 0), artists = credits.values.toList()
            )
        }
        return songs.values.toList()
    }

    // ---------------------------------------------------------------- HTTP

    private fun form(url: String, fields: Map<String, String>, cookie: String? = null): String {
        val body = FormBody.Builder()
        for ((key, value) in fields) body.add(key, value)
        val request = Request.Builder().url(url).post(body.build())
            .header("User-Agent", UA)
            .header("Referer", "https://music.163.com/")
            .apply { if (cookie != null) header("Cookie", cookie) }
            .build()
        return client.newCall(request).execute().use { response ->
            check(response.isSuccessful) { "HTTP ${response.code}" }
            val source = checkNotNull(response.body).source()
            check(!source.request(MAX_RESPONSE + 1)) { "response too large" }
            source.readUtf8()
        }
    }

    private fun post(url: String, fields: Map<String, String>, cookie: String): String {
        val body = FormBody.Builder()
        for ((key, value) in fields) body.add(key, value)
        val request = Request.Builder().url(url).post(body.build())
            .header("User-Agent", UA)
            .header("Referer", "https://music.163.com/")
            .header("Cookie", cookie)
            .build()
        return client.newCall(request).execute().use { response ->
            check(response.isSuccessful) { "HTTP ${response.code}" }
            val source = checkNotNull(response.body).source()
            check(!source.request(MAX_RESPONSE + 1)) { "response too large" }
            source.readUtf8()
        }
    }

    private fun parseCookiePairs(raw: String, out: MutableMap<String, String>) {
        for (part in raw.split(';')) {
            val key = part.substringBefore('=', "").trim()
            val value = part.substringAfter('=', "").trim()
            if (key.isNotEmpty() && value.isNotEmpty()) out[key] = value
        }
    }

    companion object {
        internal fun lyricText(root: JSONObject): String {
            if (root.optBoolean("uncollected") || root.optBoolean("nolyric")) return ""
            val text = root.optJSONObject("lrc")?.opt("lyric") as? String ?: return ""
            return text.takeIf { it.toByteArray().size <= 1048576 }.orEmpty()
        }

        internal fun parseCategories(root: JSONObject): Map<String, List<String>> {
            val groups = root.getJSONObject("categories")
            val rows = root.getJSONArray("sub")
            val result = sortedMapOf<Int, MutableSet<String>>()
            for (i in 0 until rows.length()) {
                val row = rows.optJSONObject(i) ?: continue
                val group = row.optInt("category", -1)
                val tag = (row.opt("name") as? String)?.trim() ?: continue
                if (tag.length in 1..64 && groups.has(group.toString())) result.getOrPut(group) { linkedSetOf() }.add(tag)
            }
            return result.entries.associate { groups.getString(it.key.toString()) to it.value.toList() }
        }

        internal fun parseSelections(root: JSONObject, category: String?): List<Selection> {
            if (category != null) check(root.optString("cat") == category)
            val rows = root.getJSONArray(if (category == null) "result" else "playlists")
            val seen = mutableSetOf<String>()
            return buildList {
                for (i in 0 until rows.length()) {
                    val row = rows.optJSONObject(i) ?: continue
                    val id = row.optString("id")
                    val name = (row.opt("name") as? String)?.trim() ?: continue
                    if (name.isEmpty() || !TRACK_ID.matches(id) || !seen.add(id)) continue
                    val url = row.optString("coverImgUrl", row.optString("picUrl")).substringBefore('?')
                    val cover = url.replaceFirst("http://", "https://").takeIf {
                        it.matches(Regex("""https://p[0-9]+\.music\.126\.net/[^?#\s]+"""))
                    }?.plus("?param=200y200").orEmpty()
                    add(Selection(id, name, cover, row.optInt("trackCount").coerceAtLeast(0)))
                }
            }
        }

        private val SESSION_NAMES = setOf("MUSIC_U", "__csrf", "NMTID")
        const val UA = "Mozilla/5.0 (Windows NT 10.0; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) " +
            "Safari/537.36 Chrome/91.0.4472.164 NeteaseMusicDesktop/3.0.6"
        internal fun collection(row: JSONObject, uid: String): Collection? {
            val id = row.optString("id")
            val title = if (row.isNull("name")) "" else row.optString("name").trim()
            if (!TRACK_ID.matches(id) || title.isEmpty()) return null
            val owner = row.optString("userId").ifBlank { row.optJSONObject("creator")?.optString("userId").orEmpty() }
            val saved = row.optBoolean("subscribed") || (owner.isNotEmpty() && owner != uid)
            return Collection(id, title, !saved && row.optInt("specialType") == 5, saved)
        }

        private const val SCHEME = "netease"
        private const val MAX_PLAYLIST = 500
        private const val MAX_RESPONSE = 4L * 1024 * 1024
        private const val PREFIX = "$SCHEME://track/"
        private val TRACK_ID = Regex("[1-9][0-9]{0,18}")

        fun pseudo(id: String): String {
            require(TRACK_ID.matches(id)) { "invalid track id" }
            return PREFIX + id
        }

        fun isPseudo(url: String): Boolean = url.startsWith(PREFIX)

        fun trackId(url: String): String? = url.takeIf { it.startsWith(PREFIX) }
            ?.substring(PREFIX.length)?.takeIf { TRACK_ID.matches(it) }
    }
}
