package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.data.local.EpisodeNote
import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.*
import org.junit.Test

class ReplayPlanTest {
    @Test fun boundaries() {
        assertEquals(0L until 21000L, ReplayPlan.window(1000, 25))
        assertEquals(12000L until 25000L, ReplayPlan.window(22000, 25))
        assertEquals(11000L until 41000L, ReplayPlan.window(21000, 0))
        assertNull(ReplayPlan.window(26000, 25))
        assertNull(ReplayPlan.window(-1, 25))
    }

    @Test fun orderSurvivesMissingNote() {
        val notes = listOf("a", "b", "c").map { id ->
            EpisodeNote(id, Episode(id, id, "", "file:///test", "", id), 5000, id, 0)
        }
        assertEquals(listOf(notes[2], notes[0]), ReplayPlan.ordered(listOf("c","gone","a"), notes))
        assertTrue(ReplayPlan.ordered(emptyList(), notes).isEmpty())
    }
}
