package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Podcast
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * `PodcastJson` 是订阅 / 缓存 / 备份共用的编解码。
 * 新增字段 altFeeds(H311)两个方向都要验:写进去读得回;老数据缺键时按空列表读,
 * 否则老用户冷启动解析订阅失败。H314 起小宇宙彻底停用,夹具改用公开源地址。
 */
class PodcastJsonTest {

    @Test
    fun `altFeeds 往返一致`() {
        val p = Podcast(
            id = "1493503146", title = "忽左忽右", author = "JustPod", artworkUrl = "",
            feedUrl = "https://www.ximalaya.com/album/12817863.xml",
            altFeeds = listOf("https://www.ximalaya.com/album/12817863.xml")
        )
        val json = PodcastJson.toJson(p)
        assertEquals(1, json.getJSONArray("altFeeds").length())
        assertEquals("https://www.ximalaya.com/album/12817863.xml",
            json.getJSONArray("altFeeds").getString(0))
        assertEquals(p, PodcastJson.fromJson(json))
    }

    @Test
    fun `老数据缺 altFeeds 解成空列表`() {
        val json = JSONObject("""
            {"id":"1493503146","title":"忽左忽右","author":"JustPod","artworkUrl":"",
             "feedUrl":"https://www.ximalaya.com/album/12817863.xml","description":"","genre":"",
             "isPaid":false,"fundingUrl":"","fundingLabel":""}
        """.trimIndent())
        assertTrue(PodcastJson.fromJson(json).altFeeds.isEmpty())
    }
}
