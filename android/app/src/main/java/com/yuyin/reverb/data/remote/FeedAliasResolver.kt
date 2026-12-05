package com.yuyin.reverb.data.remote

import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

/**
 * 小宇宙源自动换址(H320)。
 *
 * 榜单与搜索拿到的 `feed.xyzfm.space/<短码>` 对非白名单 IP 返回 HTML 拦截页;
 * 逐档往种子里补 `aliases` 只能覆盖内置精选,覆盖不了榜单/搜索进来的任意节目。
 * 这里把换源做成**通类能力**:只对小宇宙地址调用公开的
 * `cgi.getpodcast.xyz/cgi/parse?url=...` 换出 `rssgen.podwise.ai` 的公开 RSS。
 *
 * 解析接口对 UA / Referer 敏感(默认客户端 UA 会被 Cloudflare 挡掉),必须带浏览器头。
 * 它只收到一个**公开 feed 地址**,不带账号、标识符或收听内容(见隐私政策)。
 * 返回值必须落在白名单 host 与路径前缀内,避免把任意地址塞进 feed 抓取链。
 */
class FeedAliasResolver(
    private val client: OkHttpClient,
    private val timeoutMs: Long = 12_000L
) {
    companion object {
        const val ENDPOINT = "https://cgi.getpodcast.xyz/cgi/parse"
        const val BROWSER_UA = "Mozilla/5.0 (Linux; Android 14) " +
            "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36"
        private const val XYZ_HOST = "feed.xyzfm.space"
        private const val TARGET_HOST = "rssgen.podwise.ai"
        private const val TARGET_PREFIX = "/rss/xyz/"

        /** 只认 `feed.xyzfm.space/<短码>`,其它源一律不碰。 */
        fun isXyzFeed(raw: String): Boolean {
            val u = raw.trim().toHttpUrlOrNull() ?: return false
            if (!u.host.equals(XYZ_HOST, ignoreCase = true)) return false
            return u.pathSegments.isNotEmpty() && u.pathSegments.any { it.isNotEmpty() }
        }

        /** 只允许 podwise 的 xyz 转接路径;接口若哪天返回别的 host,宁可放弃也不跟随。 */
        fun isAllowedTarget(raw: String): Boolean {
            val u = raw.trim().toHttpUrlOrNull() ?: return false
            if (u.scheme.lowercase() != "https") return false
            if (!u.host.equals(TARGET_HOST, ignoreCase = true)) return false
            return u.encodedPath.startsWith(TARGET_PREFIX) && u.encodedPath.length > TARGET_PREFIX.length
        }
    }

    private val cache = ConcurrentHashMap<String, String>()

    /** 换址失败返回 null,调用方把它当作"没有这个候选",不影响主源/种子备用源的原有链路。 */
    suspend fun resolve(feedUrl: String): String? {
        if (!isXyzFeed(feedUrl)) return null
        cache[feedUrl]?.let { return it }

        val endpoint = ENDPOINT.toHttpUrlOrNull()!!.newBuilder()
            .addQueryParameter("url", feedUrl)
            .build()
        val req = Request.Builder()
            .url(endpoint)
            .header("User-Agent", BROWSER_UA)
            .header("Referer", "https://getpodcast.xyz/")
            .header("Accept", "application/json,text/plain,*/*")
            .build()

        val body = withContext(Dispatchers.IO) {
            try {
                client.newBuilder().callTimeout(timeoutMs, TimeUnit.MILLISECONDS).build()
                    .newCall(req).execute().use { resp ->
                        if (!resp.isSuccessful) null else resp.body?.string()
                    }
            } catch (e: Exception) {
                Logger.w("Alias", "xyz 换址失败 url=${Logger.endpoint(feedUrl)}: ${e.message}")
                null
            }
        } ?: return null

        val rss = try {
            val obj = JSONObject(body)
            if (obj.optInt("code", -1) != 0) return null
            obj.optString("rss")
        } catch (e: Exception) {
            Logger.w("Alias", "xyz 换址响应解析失败 url=${Logger.endpoint(feedUrl)}: ${e.message}")
            return null
        }
        if (!isAllowedTarget(rss)) return null

        cache[feedUrl] = rss
        Logger.i("Alias", "xyz feed 自动换址 ${Logger.endpoint(feedUrl)} → ${Logger.endpoint(rss)}")
        return rss
    }
}
