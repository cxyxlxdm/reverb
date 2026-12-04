package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.local.RegionStore
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CatalogRegionTest {
    @Test
    fun `目录地区显式覆盖或跟随设备`() {
        assertEquals("cn", PodcastRepository.catalogRegion(true, null, "CN"))
        assertEquals("hk", PodcastRepository.catalogRegion(true, "HK", "US"))
        assertEquals("us", PodcastRepository.catalogRegion(true, "", ""))
    }

    @Test
    fun `港澳台的显式选择也生效`() {
        listOf("hk", "TW", "mo").forEach { selected ->
            assertEquals(selected.lowercase(), PodcastRepository.catalogRegion(true, selected, "CN"))
        }
        // 没有显式选择时跟随设备,不再是强制美国
        assertEquals("cn", PodcastRepository.catalogRegion(true, null, "CN"))
    }

    @Test
    fun `中国内地显式选择或设备地区都生效`() {
        assertEquals("cn", PodcastRepository.catalogRegion(true, "CN", "US"))
        assertEquals("cn", PodcastRepository.catalogRegion(true, null, "CN"))
    }

    @Test
    fun `其它明确选择的非中文地区保留并归一大小写`() {
        assertEquals("jp", PodcastRepository.catalogRegion(true, "JP", "CN"))
        assertEquals("gb", PodcastRepository.catalogRegion(true, "gb", "US"))
    }

    @Test
    fun `备份里的未知地区码回落设备地区`() {
        listOf("zh", "zh-CN", "xx", " unknown ").forEach { selected ->
            assertNull(RegionStore.normalize(selected))
            assertEquals("cn", PodcastRepository.catalogRegion(true, selected, "CN"))
        }
        assertEquals("cn", RegionStore.normalize(" CN "))
    }

    @Test
    fun `enabled 参数不再影响地区结果`() {
        assertEquals(PodcastRepository.catalogRegion(false, null, "CN"),
                     PodcastRepository.catalogRegion(true, null, "CN"))
        assertEquals(PodcastRepository.catalogRegion(false, "HK", "US"),
                     PodcastRepository.catalogRegion(true, "HK", "US"))
    }
}
