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
}
