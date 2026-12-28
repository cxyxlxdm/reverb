package com.yuyin.reverb.data.local

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PopularChartTest {
    @Test fun fallbackSourceTakesPrecedenceOverRequestedRegion() {
        assertEquals("us", PopularChart.sourceOf("jp:default", "us"))
        assertEquals("fyyd", PopularChart.sourceOf("jp:default", "fyyd"))
    }

    @Test fun onlyGenreIsKnownForLegacyCaches() {
        assertNull(PopularChart.sourceOf("jp:default", null))
        assertEquals("jp", PopularChart.sourceOf("jp:1489", null))
    }
}
