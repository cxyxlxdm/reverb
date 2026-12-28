package com.yuyin.reverb.ui.components

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class NavGeometryTest {
    @Test fun centersAndHitBoundaries() {
        for ((screen, margin) in listOf(300 to 0, 320 to 8, 360 to 12, 430 to 12)) {
            assertEquals(margin, navMargin(screen))
            val width = screen - 2f * margin
            val slot = (width - 44f) / 3
            assertTrue(slot >= 48)
            for (index in 0..2) {
                val center = 22f + (index + 0.5f) * slot
                for (offset in listOf(-slot / 2 + 1, 0f, slot / 2 - 1)) {
                    assertEquals(index, navIndex(center + offset, width, 22f, 3))
                }
            }
            assertEquals(0, navIndex(-1f, width, 22f, 3))
            assertEquals(2, navIndex(width + 1, width, 22f, 3))
        }
    }
}
