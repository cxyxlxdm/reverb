package com.yuyin.reverb.playback

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.*
import org.junit.Test

class QueueContextTest {
    private fun episode(id: String) = Episode(id, id, "", id, "", "")
    private val source = listOf("A", "B", "C").map(::episode)

    @Test fun manualOrderReturnsToFirstUnreservedEpisode() {
        val context = QueueContext(source, 0)
        val manual = listOf(episode("X"), episode("B"))
        val next = context.following(manual)
        val played = manual.fold(context) { cursor, item -> cursor.inserting(item) }
        assertEquals("C", next?.id)
        assertEquals(next, played.episodes[played.index + 1])
        assertEquals(listOf("A", "X", "B", "C"), played.episodes.map { it.id })
        assertNull(context.following(source))
    }

    @Test fun preservesShuffleWithoutReintroducingPlayedItems() {
        val context = QueueContext(source, 0, listOf(2, 0, 1), 1)
        val played = context.inserting(episode("X"))
        assertEquals(listOf("C", "A", "X", "B"), played.shuffle.map { played.episodes[it].id })
        assertEquals(2, played.cursor)
        assertNull(played.inserting(episode("B")).following(emptyList()))
    }

    @Test fun undoHonorsNextNeighborAndDoesNotDuplicate() {
        val removal = QueueRemoval(episode("B"), 1, "C")
        val changed = listOf(episode("X"), episode("A"), episode("C"))
        val restored = removal.restore(changed)
        assertEquals(listOf("X", "A", "B", "C"), restored.map { it.id })
        assertEquals(restored, removal.restore(restored))
        assertEquals(listOf(episode("B")), removal.restore(emptyList()))
    }
}
