package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.data.model.Podcast
import org.json.JSONObject

/**
 * 随包内置的精选清单（`assets/seed_podcasts.json`，由 `shared/seed/gen-seed.py` 生成）。
 *
 * 解决的问题：首次安装、清过缓存、或全程无网时，「发现」页各分类都是空白 —— 只能干等
 * 或看到"暂无内容"。有了这份清单，磁盘缓存为空时先拿它顶上，首屏立刻有东西可看可点。
 *
 * 它**只是兜底**：一旦 [PopularCacheStore] 有真实榜单（联网刷新成功过一次），就再也不用它；
 * 也**从不写入**缓存，否则真假数据混在一起，之后无法区分"这是快照"还是"这是今天的榜"。
 *
 * 首次访问时才解析，且只解析一次；文件缺失/损坏一律退化为空（等同没有这个功能）。
 */
class SeedCatalog(private val context: Context) {

    private val lock = Any()
    private var lists: Map<String, List<Podcast>>? = null

    /** 该地区+分类的内置清单；没有则空。genreId 为 null 表示综合推荐。 */
    fun get(genreId: Int?, region: String): List<Podcast> =
        load()["${seedRegion(region)}:${genreId ?: 0}"] ?: emptyList()

    /** 清单生成日期（yyyy-MM-dd），用于「内置精选」提示；缺失返回空串。 */
    fun generatedAt(): String {
        load()
        return generated
    }

    /**
     * 按地址反查该节目的**可请求**备用源（H311 / H318）。
     *
     * 榜单/搜索解析出的 Podcast 不带 altFeeds，换源时统一从这份内置清单查。两种命中方式：
     * 主 feedUrl 直接相等；或传入的是该节目的历史别名（小宇宙原始地址），此时返回清单里的
     * 替换源。小宇宙地址本身一律不出现在返回值里 —— 它对非白名单 IP 只返回拦截页，
     * 当候选请求纯属白等一次超时。
     */
    fun altFeeds(forFeed: String): List<String> {
        for (list in load().values) {
            for (p in list) {
                if (p.feedUrl == forFeed) return p.altFeeds.filter { !isLowPriority(it) }
            }
        }
        val canonical = aliasIndex[forFeed]
        return if (canonical != null && canonical != forFeed) listOf(canonical) else emptyList()
    }

    private var generated: String = ""

    /** 别名地址 → 清单里该节目的替换源（H318）。Apple 榜单 / iTunes 搜索返回的 feedUrl
     *  仍是 `feed.xyzfm.space/...`，而清单里同一节目的 feedUrl 早已换成转接源；两边地址
     *  不同，没有这张表就关联不起来，从榜单点进去只能报「数据源暂不可用」。 */
    private val aliasIndex = HashMap<String, String>()

    /**
     * 种子只打包了 cn / us 两份榜单。只有用户明确选择中国内地才落到 cn,
     * 香港 / 台湾 / 澳门及其它地区一律落到 us,不再把繁体地区自动当中文内容。
     */
    internal fun seedRegion(region: String): String =
        if (region.lowercase() == "cn") "cn" else "us"

    private fun load(): Map<String, List<Podcast>> {
        lists?.let { return it }
        synchronized(lock) {
            lists?.let { return it }
            val parsed = parse()
            lists = parsed
            return parsed
        }
    }

    private fun parse(): Map<String, List<Podcast>> {
        return try {
            val text = context.assets.open(ASSET).bufferedReader().use { it.readText() }
            val root = JSONObject(text)
            generated = root.optString("generatedAt")
            val listsObj = root.optJSONObject("lists") ?: return emptyMap()
            val out = HashMap<String, List<Podcast>>()
            val keys = listsObj.keys()
            while (keys.hasNext()) {
                val k = keys.next()
                val arr = listsObj.optJSONArray(k) ?: continue
                val items = ArrayList<Podcast>(arr.length())
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val feed = o.optString("feedUrl")
                    if (feed.isBlank()) continue
                    // 别名只用来反查，不进 Podcast —— 它不是候选源，UI 也不该看到
                    o.optJSONArray("aliases")?.let { arr ->
                        for (j in 0 until arr.length()) {
                            val alias = arr.optString(j)
                            if (alias.isNotBlank()) aliasIndex[alias] = feed
                        }
                    }
                    items.add(
                        Podcast(
                            id = o.optString("id").ifBlank { feed },
                            title = o.optString("title"),
                            author = o.optString("author"),
                            artworkUrl = o.optString("artworkUrl"),
                            feedUrl = feed,
                            genre = o.optString("genre"),
                            // 同节目备用源（可达优先），主源被拦时按顺序重试
                            altFeeds = o.optJSONArray("altFeeds")?.let { arr ->
                                (0 until arr.length()).mapNotNull { arr.optString(it).takeIf { s -> s.isNotBlank() } }
                            } ?: emptyList()
                            // 生成脚本已排除付费节目（点开播不了比空白更糟），故无需 isPaid
                        )
                    )
                }
                if (items.isNotEmpty()) out[k] = items
            }
            com.yuyin.reverb.util.Logger.i(TAG, "seed loaded lists=${out.size} generatedAt=$generated")
            out
        } catch (e: Exception) {
            // 资源缺失/格式变化不该让发现页崩，退化成"没有内置清单"即可
            com.yuyin.reverb.util.Logger.w(TAG, "seed load failed: ${e.message}")
            emptyMap()
        }
    }

    private companion object {
        const val ASSET = "seed_podcasts.json"
        const val TAG = "Seed"

        /** 小宇宙主源：有 IP ACL，不在白名单的网络拿到的是 HTML 拦截页（见 H314/H317）。 */
        fun isLowPriority(raw: String): Boolean =
            runCatching { java.net.URI(raw).host?.lowercase() }.getOrNull() == "feed.xyzfm.space"
    }
}
