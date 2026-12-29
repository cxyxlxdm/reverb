package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class NeteaseMusicTest {
    @Test fun lyricsIgnoreProviderPlaceholders() {
        val text = "[00:04.20]B\n[00:01]A"
        val response = org.json.JSONObject().put("lrc", org.json.JSONObject().put("lyric", text))
        assertEquals(text, NeteaseSource.lyricText(response))
        assertEquals("", NeteaseSource.lyricText(response.put("nolyric", true)))
        assertEquals("", NeteaseSource.lyricText(response.put("nolyric", false).put("uncollected", true)))
        assertEquals("", NeteaseSource.lyricText(org.json.JSONObject()))
    }

    @Test fun collectionsUseOwnershipAndSpecialType() {
        val row = org.json.JSONObject("""{"id":13,"name":" set ","userId":7,"specialType":5}""")
        assertEquals(NeteaseSource.Collection("13", "set", true, false), NeteaseSource.collection(row, "7"))
        assertEquals(NeteaseSource.Collection("13", "set", false, true), NeteaseSource.collection(row, "9"))
        assertFalse(NeteaseSource.collection(row.put("specialType", 0), "7")!!.liked)
        assertNull(NeteaseSource.collection(row.put("id", "0"), "7"))
        assertNull(NeteaseSource.collection(row.put("id", "13").put("name", "  "), "7"))
    }

    @Test fun eapiVector() {
        // 固定向量：路径 / 参数 / 结果都写死，密钥或拼接顺序一变就会失败。
        assertEquals(
            "fa90b329e9614f79e79598f37dc2edb487f00d1bc4c9b24cd57e6c318b907356" +
                "9338432cd7d98d1a3626e997a2c5312198710b14da6f387c905e9dd9ea9480603" +
                "17f2b9e9ed1864f44d1d6a14668c07838ee098e8bb4f101108c01343010965ec" +
                "2dec2a02b1a11c17d831729f0d7e9e13c350e268b2c9418b62a6aa03b6deca8",
            NeteaseCrypto.encryptParams(
                "/api/song/enhance/player/url/v1",
                """{"ids":[123],"level":"standard"}"""
            )
        )
        assertThrows(IllegalArgumentException::class.java) {
            NeteaseCrypto.encryptParams("/weapi/song", "{}")
        }
    }

    @Test fun pseudoCoordinates() {
        assertEquals("netease://track/123", NeteaseSource.pseudo("123"))
        assertEquals("123", NeteaseSource.trackId("netease://track/123"))
        assertTrue(NeteaseSource.isPseudo("netease://track/123"))
        assertNull(NeteaseSource.trackId("https://music.163.com/song?id=123"))
        assertNull(NeteaseSource.trackId("netease://track/0"))
        assertFalse(NeteaseSource.isPseudo("netease://album/123"))
        assertThrows(IllegalArgumentException::class.java) { NeteaseSource.pseudo("../123") }
    }

    @Test fun onlineFlags() {
        val ep = Episode(
            id = "netease-track:123", title = "t", description = "", audioUrl = "netease://track/123",
            artworkUrl = "", podcastTitle = "a"
        )
        assertTrue(ep.isOnlineMusic)
        assertTrue(ep.isNeteaseMusic)
        assertTrue(ep.isMusic)
        assertFalse(ep.isLive)
    }
}
