package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.util.ShortHash
import org.junit.Assert.assertEquals
import org.junit.Test

class InboxReadingTest {
    private fun ep(id: String, feed: String) = Episode(id, id, "", id, "", feed, feedUrl = feed)
    private val head = ep("head", "A")
    private val update = ep("new", "A")
    private val archive = ep("old", "B")
    private val before = InboxReading(listOf(head), emptyMap())
    private val episodes = listOf(archive, update, head)

    @Test fun newSubscriptionsAndMissingHeadsAreNotNewEpisodes() {
        val now = InboxReading(episodes, before.heads)
        assertEquals(setOf("new"), now.added)
        assertEquals(emptySet<String>(), InboxReading(episodes, now.heads).added)
        assertEquals(emptySet<String>(), InboxReading(listOf(update), before.heads).added)
    }

    @Test fun filtersPreserveOrderAndReturnToAll() {
        val now = InboxReading(episodes, before.heads)
        assertEquals(listOf(head), now.filter(episodes, "A", setOf("new"), emptySet()))
        assertEquals(listOf(archive), now.filter(episodes, "", setOf("head"), setOf(ShortHash.hex16("new"))))
        assertEquals(listOf(update, archive, head), now.filter(episodes, "", emptySet(), emptySet()))
    }

    @Test fun onlyNewPrefixCountsAndReadingPositionIsStable() {
        val cache = (1..100).map { ep(it.toString(), "A") }
        val full = (-9..130).map { ep(it.toString(), "A") }
        val added = inboxPrefixCount(cache, full)
        assertEquals(10, added)
        assertEquals(cache[79].id, full.drop(added)[79].id)
        assertEquals(0, inboxPrefixCount(cache, full.drop(10)))
        assertEquals(0, inboxPrefixCount(cache, listOf(update)))
        assertEquals(0, inboxPrefixCount(emptyList(), full))
    }
}
