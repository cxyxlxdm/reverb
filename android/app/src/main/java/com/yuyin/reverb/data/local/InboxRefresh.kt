package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode

data class InboxRefresh(
    val successful: Int = 0,
    val failed: Set<String> = emptySet(),
    val lastSuccess: Long = 0L,
    val running: Boolean = false
) {
    internal fun targets(subscribed: Set<String>, retryOnly: Boolean): Set<String> =
        if (retryOnly) subscribed.intersect(failed) else subscribed

    internal fun finish(subscribed: Set<String>, results: Map<String, List<Episode>?>, now: Long): InboxRefresh {
        val failedNow = subscribed.filterTo(linkedSetOf()) {
            if (it in results) results[it] == null else it in failed
        }
        return InboxRefresh(
            successful = subscribed.size - failedNow.size,
            failed = failedNow,
            lastSuccess = if (results.values.any { it != null }) now else lastSuccess
        )
    }
}

/** null 表示失败，缺键表示本次未请求。这两种都保留原单集，只有有效的空源能清空该档。 */
internal fun mergeInbox(
    cached: List<Episode>,
    subscribed: Set<String>,
    results: Map<String, List<Episode>?>
): Collection<Episode> {
    val merged = LinkedHashMap<String, Episode>()
    for (ep in cached) {
        if (ep.feedUrl in subscribed && results[ep.feedUrl] == null) merged[ep.id] = ep
    }
    for (url in subscribed) {
        for (ep in results[url].orEmpty()) {
            // 备用源解析出的地址可能不同。此处按订阅地址归档，下一次失败才能找到它。
            merged[ep.id] = if (ep.feedUrl == url) ep else ep.copy(feedUrl = url)
        }
    }
    return merged.values
}
