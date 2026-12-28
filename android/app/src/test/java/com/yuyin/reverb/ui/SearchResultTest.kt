package com.yuyin.reverb.ui

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.remote.PodcastRepository.SearchOutcome
import com.yuyin.reverb.data.remote.isSearchAddress
import org.junit.Assert.*
import org.junit.Test

class SearchResultTest {
    private val failed = SearchOutcome(emptyList(), "", failed = true)
    private val empty = SearchOutcome(emptyList(), "")

    @Test fun noResponseAllowsRetry() {
        assertEquals(DiscoverState.Unavailable, searchResult("小径", failed, null))
    }

    @Test fun validEmptyResponseIsDistinctFromOutage() {
        assertEquals(DiscoverState.Empty, searchResult("小径", empty, null))
        assertEquals(DiscoverState.Empty, searchResult("小径", failed, emptyList()))
    }

    @Test fun failedDirectInputStaysOutOfKeywordSearch() {
        listOf("http://", "https:/broken", "HTTPS://example.invalid/feed", "www.example.invalid",
            "BV1234567890", "ftp://example.invalid").forEach {
            assertTrue(it, isSearchAddress(it))
            assertEquals(DiscoverState.InvalidAddress, searchResult(it, failed, null))
        }
        assertFalse(isSearchAddress("HTTP 发展史"))
    }

    @Test fun episodesRemainAvailableWhenShowSearchFailed() {
        val episode = Episode("e", "小径", "", "https://example.invalid/1", "", "山间")
        assertEquals(DiscoverState.Success(emptyList(), listOf(episode), ""),
            searchResult("小径", failed, listOf(episode)))
    }
}
