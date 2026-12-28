package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.assertEquals
import org.junit.Test

class InboxRefreshTest {
    private fun episode(id: String, url: String) = Episode(id, id, "", id, "", url, feedUrl = url)
    private val cached = listOf(episode("1", "slow"), episode("2", "new"), episode("3", "removed"))
    private val subs = setOf("slow", "new")

    @Test fun failureKeepsCacheAndRealEmptyClearsOnlyThatFeed() {
        val results = mapOf("slow" to null, "new" to emptyList<Episode>())
        assertEquals(listOf(cached.first()), mergeInbox(cached, subs, results).toList())
        val state = InboxRefresh().finish(subs, results, 10)
        assertEquals(InboxRefresh(1, setOf("slow"), 10), state)
        assertEquals(setOf("slow"), state.targets(subs, true))
        assertEquals(subs, state.targets(subs, false))
    }

    @Test fun retryKeepsOtherEpisodesAndUsesSubscriptionForAlias() {
        val results = mapOf("slow" to listOf(episode("4", "alias")))
        val merged = mergeInbox(cached, subs, results)
        assertEquals(listOf("2", "4"), merged.map { it.id })
        assertEquals("slow", merged.last().feedUrl)
        val status = InboxRefresh(1, setOf("slow"), 10)
        assertEquals(InboxRefresh(2, emptySet(), 20), status.finish(subs, results, 20))
    }

    @Test fun offlinePreservesTimestampAndIgnoresUnsubscribed() {
        val results = subs.associateWith { null }
        val state = InboxRefresh(lastSuccess = 8).finish(subs, results, 10)
        assertEquals(InboxRefresh(0, subs, 8), state)
        assertEquals(cached.take(2), mergeInbox(cached, subs, results).toList())
        assertEquals(setOf("new"), state.targets(setOf("new"), true))
    }
}
