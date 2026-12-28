package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.util.ShortHash

/** 输入按发布时间倒序。每档只记一个锚点，新订阅和找不到锚点的截断列表均不推断新增。 */
internal class InboxReading(episodes: List<Episode>, previous: Map<String, String>) {
    val heads = mutableMapOf<String, String>()
    val added = mutableSetOf<String>()

    init {
        for ((url, group) in episodes.groupBy { it.feedUrl }) {
            val key = ShortHash.hex16(url)
            heads[key] = ShortHash.hex16(group.first().id)
            val head = previous[key] ?: continue
            val end = group.indexOfFirst { ShortHash.hex16(it.id) == head }
            for (index in 0 until end) added.add(group[index].id)
        }
    }

    fun filter(
        episodes: List<Episode>, feed: String, heard: Set<String>, savedKeys: Set<String>
    ): List<Episode> {
        val visible = episodes.filter {
            (feed.isEmpty() || it.feedUrl == feed) && it.id !in heard &&
                (savedKeys.isEmpty() || ShortHash.hex16(it.id) !in savedKeys)
        }
        if (added.isEmpty()) return visible
        val (recent, older) = visible.partition { it.id in added }
        return recent + older
    }
}

/** 缓存恢复后，尾部补齐的往期节目不计入顶部更新。没有交集时不能推断新增数量。 */
internal fun inboxPrefixCount(before: List<Episode>, after: List<Episode>): Int {
    if (before.isEmpty() || after.firstOrNull()?.id == before.first().id) return 0
    val ids = before.mapTo(hashSetOf()) { it.id }
    return after.indexOfFirst { it.id in ids }.coerceAtLeast(0)
}
