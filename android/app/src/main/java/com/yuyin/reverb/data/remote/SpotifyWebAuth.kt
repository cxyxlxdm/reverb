package com.yuyin.reverb.data.remote

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec
import kotlin.math.floor

/**
 * Spotify 网页版会话(非官方接口)的令牌换取与 GraphQL 操作常量。
 *
 * 网页登录后应用内 WebView 里会有 Spotify 的 `sp_dc` Cookie,拿它向
 * `open.spotify.com/api/token` 换一个网页版 access token。该接口 2026 起要求带
 * 一个 TOTP 动态口令:密钥(Base32)与版本号由社区维护的 GitHub Gist 公开提供
 * (Spotify 偶尔轮换,所以不写死在包里),时间用 Spotify 自己的 `/api/server-time`
 * 校准。流程与 Spotube / Spotui 等开源客户端的实现一致。
 *
 * 网页版令牌**不能**调公开的 `api.spotify.com/v1`(一律回 429 API rate limit exceeded),
 * 只能调网页播放器自己的 GraphQL 接口 `api-partner.spotify.com/pathfinder/v2/query`。
 * 下面这些操作名与持久化查询哈希取自 open.spotify.com 的网页播放器脚本,Spotify
 * 更新网页版时哈希会轮换,届时需要重新从脚本里取。
 *
 * ⚠️ 这是 Spotify 网页版的内部接口,不是公开 API:没有文档、随时可能变,也违反
 * Spotify 的服务条款。面板里把它作为「网页登录」单独一档,由用户自己选。
 */
object SpotifyWebAuth {
    const val TOKEN_URL = "https://open.spotify.com/api/token"
    const val SERVER_TIME_URL = "https://open.spotify.com/api/server-time"
    const val GQL_URL = "https://api-partner.spotify.com/pathfinder/v2/query"
    const val NUANCE_URL =
        "https://gist.githubusercontent.com/raw/22ed9c6ba463899e933427f7de1f0eef/nuances.json"
    const val LOGIN_URL =
        "https://accounts.spotify.com/login?continue=https%3A%2F%2Fopen.spotify.com%2F"
    const val BROWSER_UA =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    /** 一个网页播放器的 GraphQL 持久化查询:操作名 + sha256 哈希。 */
    data class GqlOp(val name: String, val hash: String)

    val GQL_PROFILE = GqlOp("profileAttributes", "08ffb4730af3746e04a8301396f20875dbbce10c75243803091a9274eacc8ac0")
    val GQL_LIBRARY = GqlOp("libraryV3", "83c39c86ce0bd2f045ba068154ef1bf7a75483951fa1c7f1bf28a77b9540f38c")
    val GQL_SHOW_EPISODES = GqlOp("queryPodcastEpisodes", "3539d746cf882f3909660de40b4ef472b3f5893a0761d617c282541de5d412c5")
    val GQL_SEARCH = GqlOp("searchDesktop", "4801118d4a100f756e833d33984436a3899cff359c532f8fd3aaf174b60b3b49")

    data class WebToken(val accessToken: String, val expiresAtMs: Long)

    /** 会话无效 / 过期(应清掉本机登录态,让用户重新网页登录)。 */
    class Unauthorized(message: String) : Exception(message)

    private const val NUANCE_TTL_MS = 6 * 60 * 60 * 1000L

    @Volatile private var nuanceSecret: String? = null
    @Volatile private var nuanceVersion: Int = 0
    @Volatile private var nuanceAtMs: Long = 0L

    /** 从 Cookie 头里取 `sp_dc`;找不到返回 null。 */
    fun parseSpDc(cookieHeader: String): String? {
        for (part in cookieHeader.split(';')) {
            val p = part.trim()
            if (p.startsWith("sp_dc=")) {
                val v = p.substringAfter('=').trim()
                if (v.isNotEmpty()) return v
            }
        }
        return null
    }

    /** 从 nuances JSON(数组)里挑版本号最大的一条密钥。 */
    fun parseNuance(json: String): Pair<String, Int>? {
        val arr = runCatching { JSONArray(json) }.getOrNull() ?: return null
        var best: Pair<String, Int>? = null
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val s = o.optString("s")
            val v = o.optInt("v", 0)
            if (s.isNotBlank() && (best == null || v > best.second)) best = s to v
        }
        return best
    }

    /** Base32(RFC 4648,无填充)解码。 */
    fun base32Decode(input: String): ByteArray {
        val alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
        val cleaned = input.uppercase().replace("=", "")
        val out = ArrayList<Byte>(cleaned.length * 5 / 8)
        var buffer = 0
        var bits = 0
        for (c in cleaned) {
            val v = alphabet.indexOf(c)
            if (v < 0) continue
            buffer = (buffer shl 5) or v
            bits += 5
            if (bits >= 8) {
                bits -= 8
                out.add(((buffer shr bits) and 0xFF).toByte())
            }
        }
        return out.toByteArray()
    }

    /** RFC 6238 TOTP:HMAC-SHA1、30 秒步长、6 位数字。 */
    fun totp(secretBase32: String, timeSec: Long): String {
        val key = base32Decode(secretBase32)
        val step = floor(timeSec.toDouble() / 30.0).toLong()
        val msg = ByteArray(8)
        var v = step
        for (i in 7 downTo 0) {
            msg[i] = (v and 0xFF).toByte()
            v = v shr 8
        }
        val mac = Mac.getInstance("HmacSHA1")
        mac.init(SecretKeySpec(key, "HmacSHA1"))
        val hash = mac.doFinal(msg)
        val off = hash[hash.size - 1].toInt() and 0x0F
        val bin = ((hash[off].toInt() and 0x7F) shl 24) or
            ((hash[off + 1].toInt() and 0xFF) shl 16) or
            ((hash[off + 2].toInt() and 0xFF) shl 8) or
            (hash[off + 3].toInt() and 0xFF)
        return (bin % 1_000_000).toString().padStart(6, '0')
    }

    /**
     * 用 `sp_dc` 换网页版 access token。失败时:
     *  - [Unauthorized]:Cookie 无效/过期,或换到的是匿名令牌;
     *  - 其他异常:网络或接口变动,可重试。
     */
    suspend fun fetchAccessToken(client: OkHttpClient, spDc: String): Result<WebToken> =
        withContext(Dispatchers.IO) {
            runCatching {
                val (secret, version) = cachedNuance(client)
                val timeSec = fetchServerTime(client)
                val code = totp(secret, timeSec)
                val url = "$TOKEN_URL?reason=transport&productType=web-player" +
                    "&totp=$code&totpServer=$code&totpVer=$version"
                val req = Request.Builder()
                    .url(url)
                    .header("User-Agent", BROWSER_UA)
                    .header("Accept", "application/json")
                    .header("Cookie", "sp_dc=$spDc;")
                    .build()
                client.newCall(req).execute().use { resp ->
                    val text = resp.body?.string().orEmpty()
                    if (resp.code == 401 || resp.code == 403) throw Unauthorized("http ${resp.code}")
                    if (!resp.isSuccessful || text.isBlank()) {
                        throw IllegalStateException("token http ${resp.code}")
                    }
                    val json = JSONObject(text)
                    val token = json.optString("accessToken")
                    val anonymous = json.optBoolean("isAnonymous", false)
                    if (token.isBlank() || anonymous) throw Unauthorized("anonymous token")
                    val exp = json.optLong("accessTokenExpirationTimestampMs", 0L)
                    WebToken(
                        accessToken = token,
                        expiresAtMs = if (exp > 0L) exp else System.currentTimeMillis() + 3600_000L
                    )
                }
            }.onFailure { nuanceSecret = null } // 密钥可能已轮换,下次重新拉
        }

    private fun cachedNuance(client: OkHttpClient): Pair<String, Int> {
        val now = System.currentTimeMillis()
        val s = nuanceSecret
        if (s != null && now - nuanceAtMs < NUANCE_TTL_MS) return s to nuanceVersion
        val req = Request.Builder().url(NUANCE_URL).header("User-Agent", BROWSER_UA).build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("nuance http ${resp.code}")
            val parsed = parseNuance(resp.body?.string().orEmpty())
                ?: throw IllegalStateException("nuance parse")
            nuanceSecret = parsed.first
            nuanceVersion = parsed.second
            nuanceAtMs = now
            return parsed
        }
    }

    private fun fetchServerTime(client: OkHttpClient): Long {
        val req = Request.Builder().url(SERVER_TIME_URL).header("User-Agent", BROWSER_UA).build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("server-time http ${resp.code}")
            val t = JSONObject(resp.body?.string().orEmpty()).optLong("serverTime", 0L)
            if (t <= 0L) throw IllegalStateException("server-time empty")
            return t
        }
    }
}
