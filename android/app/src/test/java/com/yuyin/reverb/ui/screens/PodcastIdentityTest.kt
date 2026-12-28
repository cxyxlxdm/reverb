package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.data.model.Podcast
import org.junit.Assert.*
import org.junit.Test

class PodcastIdentityTest {
    @Test fun previewOnlyFillsMissingDisplayFields() {
        val preview = Podcast("a", "旧标题", "作者", "cached", "feed", "简介")
        val loaded = Podcast("b", "新标题", " ", "", "canonical")
        val display = loaded.withMissingDetails(preview)
        assertEquals(loaded.copy(author = "作者", artworkUrl = "cached"), display)
        assertEquals("", loaded.artworkUrl)
        assertEquals(preview, preview.withMissingDetails(loaded))
    }
}
