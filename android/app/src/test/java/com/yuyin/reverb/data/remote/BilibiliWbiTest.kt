package com.yuyin.reverb.data.remote

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * WBI 签名的判据。向量由 Python 按同一算法独立算出(`wts=1700000000` 固定),
 * 用来钉住「排序 + 过滤 + percent 编码 + MD5」整条链路。
 */
class BilibiliWbiTest {

    private val imgKey = "7cd084941338484aae1ad9425b84077c"
    private val subKey = "4932caff0ff746eab6f01bf08b70ac45"

    @Test
    fun `从 wbi_img 地址取文件名`() {
        assertEquals(imgKey, BilibiliWbi.keyOf("https://i0.hdslb.com/bfs/wbi/$imgKey.png"))
        assertEquals(subKey, BilibiliWbi.keyOf("https://i0.hdslb.com/bfs/wbi/$subKey.png"))
    }

    @Test
    fun `mixinKey 按固定重排表取前 32 位`() {
        assertEquals("ea1db124af3c7062474693fa704f4ff8", BilibiliWbi.mixinKey(imgKey, subKey))
    }

    @Test
    fun `签名输出与独立算出的向量一致`() {
        val params = mapOf(
            "mid" to "946974", "pn" to "1", "ps" to "30",
            "order" to "pubdate", "platform" to "web", "web_location" to "1550101"
        )
        val mixin = BilibiliWbi.mixinKey(imgKey, subKey)
        val query = BilibiliWbi.sign(params, mixin, wts = 1700000000L)
        assertEquals(
            "mid=946974&order=pubdate&platform=web&pn=1&ps=30&web_location=1550101&wts=1700000000" +
                "&w_rid=6f90d19fd77ae80541c6e37b332bab1f",
            query
        )
    }

    @Test
    fun `value 里的特殊字符按口径过滤且空格编成百分号二十`() {
        assertEquals("abcdef", BilibiliWbi.sanitize("a!b'c(d)e*f"))
        assertEquals("a%20b", BilibiliWbi.percentEncode("a b"))
        assertEquals("%E4%B8%AD%E6%96%87", BilibiliWbi.percentEncode("中文"))
    }
}
