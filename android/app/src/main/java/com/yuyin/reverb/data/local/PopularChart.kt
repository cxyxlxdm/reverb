package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Podcast

/** 来源和节目原子替换。source 为实际国家码、fyyd，或旧综合榜无法判断时的 null。 */
data class PopularChart(val podcasts: List<Podcast>, val source: String?, val bundled: Boolean = false) {
    companion object {
        const val FYYD = "fyyd"
        fun sourceOf(key: String, saved: String?): String? {
            if (saved == FYYD || (saved?.length == 2 && saved.all { it in 'a'..'z' })) return saved
            // 旧分类榜只请求指定地区，旧综合榜可能来自美国榜或 fyyd。
            return key.substringBefore(':').takeIf { key.substringAfter(':').toIntOrNull() != null }
        }
    }
}
