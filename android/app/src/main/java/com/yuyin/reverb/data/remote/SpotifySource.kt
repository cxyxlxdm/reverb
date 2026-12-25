package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.local.SpotifyAuthStore
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext
import okhttp3.FormBody
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64

/**
 * Spotify Web API 客户端(1.1.9)。
 *
 * 与 B 站那条路同一条底线:**零后端、设备直连**。登录方式由用户在面板里选
 * ([SpotifyAuthStore.MODE_OFFICIAL] / [SpotifyAuthStore.MODE_COOKIE]):
 *  - 官方:OAuth 2.0 授权码 + PKCE(公开客户端,不需要 client secret),用户在面板里
 *    按引导填自己的 Client ID,回调走 `reverb-spotify://callback`。Spotify 自 2026 年
 *    2 月起要求开发者主账号为 Premium,所以不是所有人都能走通。
 *  - 网页登录:应用内 WebView 登录 Spotify 网页版,取本机会话 Cookie `sp_dc`,经
 *    [SpotifyWebAuth] 换网页版访问令牌(非官方内部接口,不需要 Premium)。网页版令牌
 *    调公开 Web API 会被限流(429),所以网页登录这条路的资料 / 收藏 / 单集 / 搜索都走
 *    网页播放器的 GraphQL 接口 `api-partner.spotify.com/pathfinder/v2/query`。
 * token 只存在本机 `spotify_auth.json`(网页登录的 `sp_dc` 存在 `spotify_cookie.json`),
 * 只发给 Spotify 自己的接口域(`open.spotify.com` / `api.spotify.com` /
 * `api-partner.spotify.com`;官方方式另含 `accounts.spotify.com`),以及网页登录换令牌时
 * 读一次公开的 TOTP 密钥 Gist。
 *
 * ⚠️ 两件必须说清的限制:
 *  1. 官方方式要求每个应用有自己的 Client ID(公开标识),仓库里不能凭空变出一个,
 *     所以 [SpotifyAuthStore.DEFAULT_CLIENT_ID] 留空,由用户在面板里按引导填写自己的
 *     Client ID;构建时也可以把默认值改成正式值。网页登录不需要它。
 *  2. Spotify Web API **不提供完整单集的音频流**(只有 30 秒预览),本项目也不接它的
 *     播放 SDK。所以面板里的单集/节目点击后交给系统在 Spotify 里打开,不在本应用内播放。
 *     这是平台边界,不是没做完。
 */
class SpotifySource(
    private val client: OkHttpClient,
    private val authStore: SpotifyAuthStore
) {
    private val TAG = "Spotify"

    data class SpotifyShow(
        val id: String,
        val name: String,
        val publisher: String,
        val description: String,
        val imageUrl: String,
        val externalUrl: String
    )

    data class SpotifyEpisode(
        val id: String,
        val showId: String,
        val showName: String,
        val title: String,
        val description: String,
        val releaseDate: String,
        val durationSec: Long,
        val imageUrl: String,
        val externalUrl: String
    )

    data class ShowPage(val shows: List<SpotifyShow>, val total: Int, val hasMore: Boolean, val nextOffset: Int)
    data class EpisodePage(val episodes: List<SpotifyEpisode>, val total: Int, val hasMore: Boolean, val nextOffset: Int)
    data class SearchResult(
        val shows: List<SpotifyShow>,
        val episodes: List<SpotifyEpisode>,
        val hasMore: Boolean,
        val nextOffset: Int
    )

    /** 一次授权请求需要的 PKCE 参数与拼好的授权地址。 */
    data class AuthRequest(val url: String, val verifier: String, val state: String)

    companion object {
        const val API = "https://api.spotify.com/v1"
        const val AUTH = "https://accounts.spotify.com"
        const val REDIRECT_URI = "reverb-spotify://callback"
        const val SCOPES = "user-library-read user-read-private"
        private const val UA = "Reverb/1.1.9"

        private fun enc(s: String): String = URLEncoder.encode(s, "UTF-8")

        /** 生成 PKCE code_verifier:64 位 URL 非保留字符。 */
        fun newVerifier(): String {
            val alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
            val rnd = SecureRandom()
            val out = StringBuilder(64)
            repeat(64) { out.append(alphabet[rnd.nextInt(alphabet.length)]) }
            return out.toString()
        }

        fun newState(): String {
            val rnd = SecureRandom()
            val bytes = ByteArray(16)
            rnd.nextBytes(bytes)
            return bytes.joinToString("") { "%02x".format(it) }
        }

        /** S256: BASE64URL(SHA-256(verifier)) 无填充。 */
        fun challenge(verifier: String): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(verifier.toByteArray(Charsets.UTF_8))
            return Base64.getUrlEncoder().withoutPadding()
                .encodeToString(digest)
        }

        fun buildAuthUrl(clientId: String, redirectUri: String = REDIRECT_URI): AuthRequest {
            val verifier = newVerifier()
            val state = newState()
            val url = "$AUTH/authorize?response_type=code" +
                "&client_id=${enc(clientId)}" +
                "&redirect_uri=${enc(redirectUri)}" +
                "&scope=${enc(SCOPES)}" +
                "&state=${enc(state)}" +
                "&code_challenge_method=S256" +
                "&code_challenge=${enc(challenge(verifier))}"
            return AuthRequest(url, verifier, state)
        }

        /**
         * 粘贴进来的 Client ID 常带换行、空格或不可见字符(从网页复制容易带上):
         * 空白、控制字符、Unicode 格式字符(零宽空格、BOM 等)一律去掉。
         * 这些字符混进 `client_id` 会被 Spotify 当成另一个值,授权页只回一句 invalid client id。
         */
        fun sanitizeClientId(raw: String): String = raw.filterNot { c ->
            c.isWhitespace() || c.isISOControl() || Character.getType(c) == Character.FORMAT.toInt()
        }

        /**
         * Spotify 的 Client ID 是 32 位十六进制。格式不对时授权页必然报 invalid client id,
         * 所以面板在提交前会拦下来,直接告诉用户哪里填错了。
         */
        fun looksLikeClientId(v: String): Boolean =
            v.length == 32 && v.all { it in '0'..'9' || it in 'a'..'f' || it in 'A'..'F' }

        /** 回调地址里取 `code` / `state` / `error`。 */
        fun parseCallback(url: String): Triple<String, String, String> {
            val query = url.substringAfter('?', "")
            var code = ""
            var state = ""
            var error = ""
            for (part in query.split('&')) {
                val k = part.substringBefore('=')
                val v = part.substringAfter('=', "")
                val decoded = runCatching { java.net.URLDecoder.decode(v, "UTF-8") }.getOrDefault(v)
                when (k) {
                    "code" -> code = decoded
                    "state" -> state = decoded
                    "error" -> error = decoded
                }
            }
            return Triple(code, state, error)
        }
    }

    // ---------------------------------------------------------------- OAuth

    fun beginAuth(): AuthRequest? {
        val clientId = authStore.currentClientId()
        if (clientId.isBlank()) return null
        return buildAuthUrl(clientId)
    }

    /**
     * 网页登录:用 WebView 拿到的 `sp_dc` 换网页版令牌并写入本机登录态。
     * 成功返回 true;Cookie 无效或接口失败返回 false(不写登录态)。
     */
    suspend fun cookieLogin(spDc: String): Boolean = withContext(Dispatchers.IO) {
        val tok = SpotifyWebAuth.fetchAccessToken(client, spDc).getOrNull() ?: return@withContext false
        // 先记下 Cookie 与方式,下面取昵称的请求才会带网页版请求头。
        authStore.saveSpDc(spDc)
        authStore.saveMode(SpotifyAuthStore.MODE_COOKIE)
        val profile = fetchProfileWithToken(tok.accessToken)
        val expiresSec = ((tok.expiresAtMs - System.currentTimeMillis()) / 1000L).coerceAtLeast(60L)
        authStore.saveTokens(
            access = tok.accessToken,
            refresh = "",
            expiresInSec = expiresSec,
            userId = profile?.first ?: "",
            displayName = profile?.second ?: "",
            imageUrl = profile?.third ?: ""
        )
        Logger.i(TAG, "cookie login ok userId=${profile?.first ?: ""}")
        true
    }

    /**
     * 用回调里的授权码换 token。成功返回 true 并写入 [authStore]。
     * 失败只打日志(不打印 code / token)。
     */
    suspend fun exchangeCode(code: String, verifier: String): Boolean = withContext(Dispatchers.IO) {
        val clientId = authStore.currentClientId()
        if (clientId.isBlank() || code.isBlank() || verifier.isBlank()) return@withContext false
        val body = FormBody.Builder()
            .add("grant_type", "authorization_code")
            .add("code", code)
            .add("redirect_uri", REDIRECT_URI)
            .add("client_id", clientId)
            .add("code_verifier", verifier)
            .build()
        val json = postToken(body) ?: return@withContext false
        val access = json.optString("access_token")
        val refresh = json.optString("refresh_token")
        val expires = json.optLong("expires_in", 3600L)
        if (access.isBlank() || refresh.isBlank()) return@withContext false
        val profile = fetchProfileWithToken(access)
        authStore.saveTokens(
            access = access,
            refresh = refresh,
            expiresInSec = expires,
            userId = profile?.first ?: "",
            displayName = profile?.second ?: "",
            imageUrl = profile?.third ?: ""
        )
        Logger.i(TAG, "login ok userId=${profile?.first ?: ""}")
        true
    }

    private fun postToken(body: FormBody): JSONObject? = try {
        val req = Request.Builder()
            .url("$AUTH/api/token")
            .header("User-Agent", UA)
            .post(body)
            .build()
        client.newCall(req).execute().use { resp ->
            val text = resp.body?.string()
            if (!resp.isSuccessful || text.isNullOrBlank()) {
                Logger.w(TAG, "token http ${resp.code}")
                null
            } else JSONObject(text)
        }
    } catch (e: Exception) {
        Logger.w(TAG, "token error ${e.javaClass.simpleName}")
        null
    }

    private suspend fun fetchProfileWithToken(access: String): Triple<String, String, String>? = withContext(Dispatchers.IO) {
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) return@withContext fetchProfileGql(access)
        val data = getJsonWithToken("$API/me", access) ?: return@withContext null
        val img = data.optJSONArray("images")?.optJSONObject(0)?.optString("url").orEmpty()
        Triple(data.optString("id"), data.optString("display_name").ifBlank { data.optString("id") }, img)
    }

    /** 网页登录取昵称:网页版令牌调 `api.spotify.com/v1/me` 会被 429,改走 profileAttributes。 */
    private suspend fun fetchProfileGql(access: String): Triple<String, String, String>? = withContext(Dispatchers.IO) {
        val data = gqlRaw(SpotifyWebAuth.GQL_PROFILE, JSONObject(), access)?.second ?: return@withContext null
        val p = data.optJSONObject("me")?.optJSONObject("profile") ?: return@withContext null
        val uri = p.optString("uri")
        val id = p.optString("username").ifBlank {
            if (uri.startsWith("spotify:user:")) uri.removePrefix("spotify:user:") else ""
        }
        val name = p.optString("name").ifBlank { id }
        val img = pickImage(p.optJSONObject("avatar")?.optJSONArray("sources"))
        Triple(id, name, img)
    }

    /** 返回可用 access token;过期/强制刷新时按当前登录方式续期。失败按原因处理登录态。 */
    private suspend fun ensureAccessToken(force: Boolean = false): String? = withContext(Dispatchers.IO) {
        val auth = authStore.auth.value ?: return@withContext null
        val now = System.currentTimeMillis()
        if (!force && auth.accessToken.isNotBlank() && auth.expiresAt - now > 60_000L) {
            return@withContext auth.accessToken
        }
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) {
            // 网页登录没有 refresh token:用存下来的 sp_dc 重新换一个网页版令牌。
            val spDc = authStore.spDc()
            if (spDc == null) {
                authStore.clear()
                return@withContext null
            }
            val result = SpotifyWebAuth.fetchAccessToken(client, spDc)
            val tok = result.getOrNull()
            if (tok == null) {
                if (result.exceptionOrNull() is SpotifyWebAuth.Unauthorized) {
                    Logger.w(TAG, "web token unauthorized, clearing session")
                    authStore.clear()
                } else {
                    Logger.w(TAG, "web token failed ${result.exceptionOrNull()?.javaClass?.simpleName}")
                }
                return@withContext null
            }
            val expiresSec = ((tok.expiresAtMs - now) / 1000L).coerceAtLeast(60L)
            authStore.updateTokens(access = tok.accessToken, refresh = null, expiresInSec = expiresSec)
            return@withContext tok.accessToken
        }
        val clientId = authStore.currentClientId()
        val refresh = authStore.refreshToken()
        if (clientId.isBlank() || refresh == null) return@withContext null
        val body = FormBody.Builder()
            .add("grant_type", "refresh_token")
            .add("refresh_token", refresh)
            .add("client_id", clientId)
            .build()
        val json = postToken(body)
        val access = json?.optString("access_token").orEmpty()
        if (access.isBlank()) {
            Logger.w(TAG, "refresh failed")
            authStore.clear()
            return@withContext null
        }
        authStore.updateTokens(
            access = access,
            refresh = json?.optString("refresh_token"),
            expiresInSec = json?.optLong("expires_in", 3600L) ?: 3600L
        )
        access
    }

    // ---------------------------------------------------------------- 接口

    suspend fun fetchProfile(): Triple<String, String, String>? {
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) {
            val token = ensureAccessToken() ?: return null
            return fetchProfileGql(token)
        }
        val data = getJson("$API/me") ?: return null
        val img = data.optJSONArray("images")?.optJSONObject(0)?.optString("url").orEmpty()
        return Triple(data.optString("id"), data.optString("display_name").ifBlank { data.optString("id") }, img)
    }

    /** 收藏的节目(我的关注)。`limit` 上限 50,`offset` 翻页。 */
    suspend fun fetchSavedShows(offset: Int = 0, limit: Int = 50): ShowPage? {
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) return fetchSavedShowsGql(offset, limit)
        val root = getJson("$API/me/shows?limit=$limit&offset=$offset") ?: return null
        val arr = root.optJSONArray("items") ?: return ShowPage(emptyList(), 0, false, -1)
        val shows = ArrayList<SpotifyShow>(arr.length())
        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            val show = item.optJSONObject("show") ?: continue
            parseShow(show)?.let(shows::add)
        }
        val total = root.optInt("total", shows.size)
        val hasMore = !root.optString("next").isNullOrBlank() && shows.isNotEmpty()
        Logger.i(TAG, "saved shows offset=$offset count=${shows.size} total=$total")
        return ShowPage(shows, total, hasMore, if (hasMore) offset + shows.size else -1)
    }

    /** 某档节目的一页单集(按发布时间倒序)。 */
    suspend fun fetchShowEpisodes(showId: String, showName: String = "", offset: Int = 0, limit: Int = 20): EpisodePage? {
        if (showId.isBlank()) return null
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) {
            return fetchShowEpisodesGql(showId, showName, offset, limit)
        }
        val root = getJson("$API/shows/$showId/episodes?limit=$limit&offset=$offset&market=from_token")
            ?: return null
        val arr = root.optJSONArray("items") ?: return EpisodePage(emptyList(), 0, false, -1)
        val out = ArrayList<SpotifyEpisode>(arr.length())
        val fallbackShow = SpotifyShow(showId, showName, "", "", "", "https://open.spotify.com/show/$showId")
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            parseEpisode(o, fallbackShow)?.let(out::add)
        }
        val total = root.optInt("total", out.size)
        val hasMore = !root.optString("next").isNullOrBlank() && out.isNotEmpty()
        return EpisodePage(out, total, hasMore, if (hasMore) offset + out.size else -1)
    }

    /**
     * 最新动态:收藏节目里最新的单集,按发布日期倒序。
     *
     * Spotify 没有「关注动态流」接口,只能先拉收藏节目、再逐个取它最近两集合并。
     * 最多取 [limitShows] 档节目,并发压到 4,避免一次把接口打爆;单档失败跳过。
     */
    suspend fun fetchLatestFeed(limitShows: Int = 60): List<SpotifyEpisode> = withContext(Dispatchers.IO) {
        val shows = ArrayList<SpotifyShow>()
        var offset = 0
        while (shows.size < limitShows) {
            val page = fetchSavedShows(offset, 50) ?: break
            shows.addAll(page.shows)
            if (!page.hasMore || page.shows.isEmpty()) break
            offset = page.nextOffset
        }
        if (shows.isEmpty()) return@withContext emptyList()
        val picked = shows.take(limitShows)
        val gate = Semaphore(4)
        val lists = coroutineScope {
            picked.map { show ->
                async {
                    gate.withPermit {
                        val p = fetchShowEpisodes(show.id, show.name, 0, 2)
                        p?.episodes?.map { it.copy(showName = it.showName.ifBlank { show.name }) } ?: emptyList()
                    }
                }
            }.awaitAll()
        }
        val seen = HashSet<String>()
        val merged = lists.flatten()
            .sortedByDescending { it.releaseDate }
            .filter { seen.add(it.id) }
        Logger.i(TAG, "latest feed shows=${picked.size} episodes=${merged.size}")
        merged
    }

    /** 搜索节目与单集。`offset` 翻页,每页 20 条。 */
    suspend fun search(query: String, offset: Int = 0): SearchResult? {
        val q = query.trim()
        if (q.isEmpty()) return SearchResult(emptyList(), emptyList(), false, -1)
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) return searchGql(q, offset)
        val root = getJson("$API/search?q=${enc(q)}&type=show,episode&limit=20&offset=$offset") ?: return null
        val showsObj = root.optJSONObject("shows")
        val epsObj = root.optJSONObject("episodes")
        val shows = ArrayList<SpotifyShow>()
        showsObj?.optJSONArray("items")?.let { arr ->
            for (i in 0 until arr.length()) parseShow(arr.optJSONObject(i) ?: continue)?.let(shows::add)
        }
        val episodes = ArrayList<SpotifyEpisode>()
        epsObj?.optJSONArray("items")?.let { arr ->
            for (i in 0 until arr.length()) parseEpisode(arr.optJSONObject(i) ?: continue, null)?.let(episodes::add)
        }
        val hasMore = !showsObj?.optString("next").isNullOrBlank() || !epsObj?.optString("next").isNullOrBlank()
        Logger.i(TAG, "search shows=${shows.size} episodes=${episodes.size} hasMore=$hasMore")
        return SearchResult(shows, episodes, hasMore && (shows.isNotEmpty() || episodes.isNotEmpty()),
            if (hasMore) offset + 20 else -1)
    }

    // ---------------------------------------------------------------- 网页登录(GraphQL)

    /**
     * 网页版令牌调公开 Web API 一律 429,所以收藏节目、单集、搜索都走网页播放器的
     * GraphQL 接口(api-partner.spotify.com/pathfinder/v2/query)。下面的字段路径都按
     * 网页播放器当前返回的结构解析,Spotify 改结构时需要跟着调。
     */

    private suspend fun fetchSavedShowsGql(offset: Int, limit: Int): ShowPage? {
        val lim = limit.coerceIn(1, 50)
        val vars = JSONObject()
            .put("filters", JSONArray().put("Podcasts & Shows"))
            .put("order", JSONObject.NULL)
            .put("textFilter", "")
            .put(
                "features",
                JSONArray().put("LIKED_SONGS").put("YOUR_EPISODES_V2").put("PRERELEASES").put("EVENTS")
            )
            .put("limit", lim)
            .put("offset", offset)
            .put("flatten", true)
            .put("expandedFolders", JSONArray())
            .put("folderUri", JSONObject.NULL)
            .put("includeFoldersWhenFlattening", false)
        val data = gql(SpotifyWebAuth.GQL_LIBRARY, vars) ?: return null
        val lv = data.optJSONObject("me")?.optJSONObject("libraryV3") ?: return null
        val arr = lv.optJSONArray("items") ?: return ShowPage(emptyList(), 0, false, -1)
        val shows = ArrayList<SpotifyShow>()
        for (i in 0 until arr.length()) {
            // 「Podcasts & Shows」筛选下会混进「Your Episodes」等播放列表,只取 Podcast。
            val item = arr.optJSONObject(i)?.optJSONObject("item") ?: continue
            val d = item.optJSONObject("data") ?: continue
            if (d.optString("__typename") != "Podcast") continue
            parseGqlShow(d)?.let(shows::add)
        }
        val raw = arr.length()
        val total = lv.optInt("totalCount", raw)
        val hasMore = raw > 0 && offset + raw < total
        Logger.i(TAG, "saved shows offset=$offset count=${shows.size} total=$total")
        return ShowPage(shows, total, hasMore, if (hasMore) offset + raw else -1)
    }

    private suspend fun fetchShowEpisodesGql(
        showId: String,
        showName: String,
        offset: Int,
        limit: Int
    ): EpisodePage? {
        val vars = JSONObject()
            .put("uri", "spotify:show:$showId")
            .put("offset", offset)
            .put("limit", limit.coerceIn(1, 50))
            .put("includeEpisodeContentRatingsV2", false)
        val data = gql(SpotifyWebAuth.GQL_SHOW_EPISODES, vars) ?: return null
        val ev = data.optJSONObject("podcastUnionV2")?.optJSONObject("episodesV2")
            ?: return EpisodePage(emptyList(), 0, false, -1)
        val arr = ev.optJSONArray("items") ?: return EpisodePage(emptyList(), 0, false, -1)
        val out = ArrayList<SpotifyEpisode>(arr.length())
        val fallbackShow = SpotifyShow(showId, showName, "", "", "", "https://open.spotify.com/show/$showId")
        for (i in 0 until arr.length()) {
            val d = arr.optJSONObject(i)?.optJSONObject("entity")?.optJSONObject("data") ?: continue
            // 地区受限的单集只回 RestrictedContent,没有可展示字段,跳过。
            if (d.optString("__typename") != "Episode") continue
            parseGqlEpisode(d, fallbackShow)?.let(out::add)
        }
        val paging = ev.optJSONObject("pagingInfo")
        val next = if (paging != null && paging.has("nextOffset") && !paging.isNull("nextOffset")) {
            paging.optInt("nextOffset", -1)
        } else -1
        val hasMore = next > 0 && arr.length() > 0
        return EpisodePage(
            out,
            ev.optInt("totalCount", out.size),
            hasMore,
            if (hasMore) next else -1
        )
    }

    private suspend fun searchGql(q: String, offset: Int): SearchResult? {
        val vars = JSONObject()
            .put("searchTerm", q)
            .put("offset", offset)
            .put("limit", 20)
            .put("numberOfTopResults", 5)
            .put("includeAudiobooks", true)
            .put("includeArtistHasConcertsField", false)
            .put("includePreReleases", false)
            .put("includeLocalConcertsField", false)
            .put("includeAuthors", false)
        val data = gql(SpotifyWebAuth.GQL_SEARCH, vars) ?: return null
        val sv = data.optJSONObject("searchV2") ?: return SearchResult(emptyList(), emptyList(), false, -1)
        val shows = ArrayList<SpotifyShow>()
        val podcasts = sv.optJSONObject("podcasts")
        podcasts?.optJSONArray("items")?.let { arr ->
            for (i in 0 until arr.length()) {
                val d = arr.optJSONObject(i)?.optJSONObject("data") ?: continue
                if (d.optString("__typename") != "Podcast") continue
                parseGqlShow(d)?.let(shows::add)
            }
        }
        val episodes = ArrayList<SpotifyEpisode>()
        val eps = sv.optJSONObject("episodes")
        eps?.optJSONArray("items")?.let { arr ->
            for (i in 0 until arr.length()) {
                val d = arr.optJSONObject(i)?.optJSONObject("data") ?: continue
                if (d.optString("__typename") != "Episode") continue
                parseGqlEpisode(d, null)?.let(episodes::add)
            }
        }
        val total = maxOf(podcasts?.optInt("totalCount", 0) ?: 0, eps?.optInt("totalCount", 0) ?: 0)
        val hasMore = offset + 20 < total && (shows.isNotEmpty() || episodes.isNotEmpty())
        Logger.i(TAG, "search shows=${shows.size} episodes=${episodes.size} hasMore=$hasMore")
        return SearchResult(shows, episodes, hasMore, if (hasMore) offset + 20 else -1)
    }

    private fun parseGqlShow(d: JSONObject): SpotifyShow? {
        val uri = d.optString("uri")
        val id = if (uri.startsWith("spotify:show:")) uri.removePrefix("spotify:show:") else d.optString("id")
        if (id.isBlank()) return null
        val img = pickImage(d.optJSONObject("coverArt")?.optJSONArray("sources"))
        val publisher = d.optJSONObject("publisher")?.optString("name").orEmpty()
        return SpotifyShow(
            id = id,
            name = d.optString("name"),
            publisher = publisher,
            description = d.optString("description"),
            imageUrl = img,
            externalUrl = "https://open.spotify.com/show/$id"
        )
    }

    private fun parseGqlEpisode(d: JSONObject, fallbackShow: SpotifyShow?): SpotifyEpisode? {
        val uri = d.optString("uri")
        val id = if (uri.startsWith("spotify:episode:")) uri.removePrefix("spotify:episode:") else d.optString("id")
        if (id.isBlank()) return null
        val podcast = d.optJSONObject("podcastV2")?.optJSONObject("data")
        val showUri = podcast?.optString("uri").orEmpty()
        val showId = if (showUri.startsWith("spotify:show:")) {
            showUri.removePrefix("spotify:show:")
        } else fallbackShow?.id.orEmpty()
        val showName = podcast?.optString("name")?.takeIf { it.isNotBlank() } ?: fallbackShow?.name.orEmpty()
        val img = pickImage(d.optJSONObject("coverArt")?.optJSONArray("sources"))
            .ifBlank { pickImage(podcast?.optJSONObject("coverArt")?.optJSONArray("sources")) }
            .ifBlank { fallbackShow?.imageUrl.orEmpty() }
        val release = d.optJSONObject("releaseDate")?.optString("isoString").orEmpty()
            .substringBefore('T')
            .ifBlank { d.optString("releaseDate") }
        val durationMs = d.optJSONObject("duration")?.optLong("totalMilliseconds", 0L) ?: 0L
        return SpotifyEpisode(
            id = id,
            showId = showId,
            showName = showName,
            title = d.optString("name"),
            description = d.optString("description"),
            releaseDate = release,
            durationSec = durationMs / 1000L,
            imageUrl = img,
            externalUrl = "https://open.spotify.com/episode/$id"
        )
    }

    /** 封面 sources 里挑分辨率最大的一张。 */
    private fun pickImage(sources: JSONArray?): String {
        if (sources == null) return ""
        var best = ""
        var bestH = -1
        for (i in 0 until sources.length()) {
            val o = sources.optJSONObject(i) ?: continue
            val u = o.optString("url")
            if (u.isBlank()) continue
            val h = o.optInt("height", 0)
            if (h > bestH) {
                bestH = h
                best = u
            }
        }
        return best
    }

    // ---------------------------------------------------------------- 解析

    private fun parseShow(o: JSONObject): SpotifyShow? {
        val id = o.optString("id")
        if (id.isBlank()) return null
        val img = o.optJSONArray("images")?.optJSONObject(0)?.optString("url").orEmpty()
        val ext = o.optJSONObject("external_urls")?.optString("spotify").orEmpty()
            .ifBlank { "https://open.spotify.com/show/$id" }
        return SpotifyShow(
            id = id,
            name = o.optString("name"),
            publisher = o.optString("publisher"),
            description = o.optString("description"),
            imageUrl = img,
            externalUrl = ext
        )
    }

    private fun parseEpisode(o: JSONObject, fallbackShow: SpotifyShow?): SpotifyEpisode? {
        val id = o.optString("id")
        if (id.isBlank()) return null
        val show = o.optJSONObject("show")
        val showId = show?.optString("id")?.takeIf { it.isNotBlank() } ?: fallbackShow?.id.orEmpty()
        val showName = show?.optString("name")?.takeIf { it.isNotBlank() } ?: fallbackShow?.name.orEmpty()
        val img = o.optJSONArray("images")?.optJSONObject(0)?.optString("url").orEmpty()
            .ifBlank { show?.optJSONArray("images")?.optJSONObject(0)?.optString("url").orEmpty() }
            .ifBlank { fallbackShow?.imageUrl.orEmpty() }
        val ext = o.optJSONObject("external_urls")?.optString("spotify").orEmpty()
            .ifBlank { "https://open.spotify.com/episode/$id" }
        return SpotifyEpisode(
            id = id,
            showId = showId,
            showName = showName,
            title = o.optString("name"),
            description = o.optString("description"),
            releaseDate = o.optString("release_date"),
            durationSec = (o.optLong("duration_ms", 0L) / 1000L),
            imageUrl = img,
            externalUrl = ext
        )
    }

    // ---------------------------------------------------------------- 底层

    /** 调网页播放器 GraphQL;401 时强制换一次令牌再试。返回 `data` 对象。 */
    private suspend fun gql(op: SpotifyWebAuth.GqlOp, variables: JSONObject): JSONObject? =
        withContext(Dispatchers.IO) {
            for (attempt in 0 until 2) {
                val token = ensureAccessToken(force = attempt > 0) ?: return@withContext null
                val (code, data) = gqlRaw(op, variables, token) ?: return@withContext null
                if (code == 401 && attempt == 0) continue
                if (code !in 200..299 || data == null) {
                    Logger.w(TAG, "gql http $code op=${op.name}")
                    return@withContext null
                }
                return@withContext data
            }
            null
        }

    private fun gqlRaw(
        op: SpotifyWebAuth.GqlOp,
        variables: JSONObject,
        token: String
    ): Pair<Int, JSONObject?>? = try {
        val body = JSONObject()
            .put("variables", variables)
            .put("operationName", op.name)
            .put(
                "extensions",
                JSONObject().put(
                    "persistedQuery",
                    JSONObject().put("version", 1).put("sha256Hash", op.hash)
                )
            )
            .toString()
        val req = Request.Builder()
            .url(SpotifyWebAuth.GQL_URL)
            .header("Authorization", "Bearer $token")
            .header("User-Agent", SpotifyWebAuth.BROWSER_UA)
            .header("app-platform", "WebPlayer")
            .header("Origin", "https://open.spotify.com")
            .header("Referer", "https://open.spotify.com/")
            .header("Accept", "application/json")
            .post(body.toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()
        client.newCall(req).execute().use { resp ->
            val text = resp.body?.string()
            val json = if (!text.isNullOrBlank()) runCatching { JSONObject(text) }.getOrNull() else null
            val data = json?.optJSONObject("data")
            if (json != null && data == null) {
                val msg = json.optJSONArray("errors")?.optJSONObject(0)?.optString("message").orEmpty()
                Logger.w(TAG, "gql error op=${op.name} ${msg.take(80)}")
            }
            resp.code to data
        }
    } catch (e: Exception) {
        Logger.w(TAG, "gql error op=${op.name} ${e.javaClass.simpleName}")
        null
    }

    private suspend fun getJson(url: String): JSONObject? = withContext(Dispatchers.IO) {
        for (attempt in 0 until 2) {
            val token = ensureAccessToken(force = attempt > 0) ?: return@withContext null
            val (code, json) = getJsonRaw(url, token) ?: return@withContext null
            if (code == 401 && attempt == 0) continue
            if (code !in 200..299 || json == null) {
                Logger.w(TAG, "http $code endpoint=${Logger.endpoint(url)}")
                return@withContext null
            }
            return@withContext json
        }
        null
    }

    private fun getJsonWithToken(url: String, token: String): JSONObject? {
        val (code, json) = getJsonRaw(url, token) ?: return null
        return if (code in 200..299) json else null
    }

    private fun getJsonRaw(url: String, token: String): Pair<Int, JSONObject?>? = try {
        val builder = Request.Builder()
            .url(url)
            .header("Authorization", "Bearer $token")
        if (authStore.currentMode() == SpotifyAuthStore.MODE_COOKIE) {
            // 网页版令牌配浏览器身份与 WebPlayer 头才被接口接受(与 Spotui 等实现一致)。
            builder.header("User-Agent", SpotifyWebAuth.BROWSER_UA)
                .header("app-platform", "WebPlayer")
                .header("Origin", "https://open.spotify.com")
                .header("Referer", "https://open.spotify.com/")
                .header("Accept", "application/json")
        } else {
            builder.header("User-Agent", UA)
        }
        client.newCall(builder.build()).execute().use { resp ->
            val body = resp.body?.string()
            val json = if (!body.isNullOrBlank()) runCatching { JSONObject(body) }.getOrNull() else null
            resp.code to json
        }
    } catch (e: Exception) {
        Logger.w(TAG, "http error endpoint=${Logger.endpoint(url)} ${e.javaClass.simpleName}")
        null
    }
}
