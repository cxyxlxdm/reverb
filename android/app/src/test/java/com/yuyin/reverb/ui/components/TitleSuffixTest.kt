package com.yuyin.reverb.ui.components

import org.junit.Assert.assertEquals
import org.junit.Test

class TitleSuffixTest {
    @Test fun keepPartLabelsIntact() {
        val title = "海岸线上的最后一班渡轮".repeat(4)
        for (suffix in listOf("（上）", "（中）", "(下)", "【下集】", " (Part 2)")) {
            assertEquals(suffix.trim(), episodePartLabel(title + suffix))
        }
        assertEquals("", episodePartLabel("闲谈（新春特辑）"))
        assertEquals("", episodePartLabel("上车之前（上）再听"))
    }
}
