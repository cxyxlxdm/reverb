package com.yuyin.reverb.ui.screens

import org.junit.Assert.assertEquals
import org.junit.Test

class AudioMarkTest {
    @Test fun zoomSeparatesAdjacentNotes() {
        val notes = (0..2).map { AudioMark(3600000 + it * 2000L, "note", true) }
        val groups = markGroups(notes, 7200000, 280f)
        assertEquals(1, groups.size)
        assertEquals(notes, markHit(groups, 3600000, 7200000, 280f))
        val fine = markGroups(notes, 60000, 560f)
        for (note in notes) assertEquals(listOf(note), markHit(fine, note.ms, 60000, 560f))
    }
}
