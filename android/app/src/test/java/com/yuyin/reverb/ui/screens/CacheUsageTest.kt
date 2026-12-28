package com.yuyin.reverb.ui.screens

import org.junit.Assert.*
import org.junit.Test

class CacheUsageTest {
    private val usage = CacheUsage(mapOf(CacheKind.IMAGES to 38L, CacheKind.AUDIO to 648L,
        CacheKind.FEEDS to 0L, CacheKind.TRANSCRIPTS to 40L))

    @Test fun generatedTextIsNotSelectedByDefault() {
        assertEquals(setOf(CacheKind.IMAGES, CacheKind.AUDIO), usage.defaults)
        assertEquals(686L, usage.estimate(usage.defaults))
    }

    @Test fun estimateUsesOnlySelectedCategories() {
        assertEquals(0L, usage.estimate(emptySet()))
        assertEquals(38L, usage.estimate(setOf(CacheKind.IMAGES)))
        assertEquals(78L, usage.estimate(setOf(CacheKind.IMAGES, CacheKind.TRANSCRIPTS)))
    }
}
