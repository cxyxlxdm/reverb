package com.yuyin.reverb.data.local

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class StampChangeTest {
    private val saved = Stamp("a", "暖", "A", "P", 40)
    private val previous = saved.copy(seal = "思", createdAt = 10)
    private val other = saved.copy(episodeId = "b", createdAt = 20)
    private val change = StampChange(saved, previous, 1)

    @Test fun restoreTimeAndPositionOrUndoFirstStamp() {
        assertEquals(listOf(other, previous), change.restore(listOf(saved, other)))
        assertEquals(listOf(other), StampChange(saved, null, -1).restore(listOf(saved, other)))
    }

    @Test fun laterChangesTakePrecedence() {
        assertNull(change.restore(listOf(other)))
        assertNull(change.restore(listOf(saved.copy(createdAt = 50))))
    }
}
