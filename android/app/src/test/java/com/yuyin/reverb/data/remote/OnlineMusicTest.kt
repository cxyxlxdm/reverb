package com.yuyin.reverb.data.remote

import org.junit.Assert.*
import org.junit.Test

class OnlineMusicTest {
    @Test fun shareLinks() {
        assertEquals("https://music.163.com/m/outchain/player?type=2&id=123&auto=0&height=66",
            OnlineMusic.netEaseURL("https://music.163.com/#/song?id=123&userid=9"))
        assertEquals("https://music.163.com/m/outchain/player?type=0&id=123&auto=0&height=380",
            OnlineMusic.netEaseURL("https://y.music.163.com/m/playlist?x=1&id=123"))
        for (bad in listOf("https://music.163.com.example/song?id=123",
            "https://music.163.com/song?id=1&id=2", "https://music.163.com/song?id=1%26auto=1",
            "https://music.163.com/artist?id=123", "file:///song?id=1")) assertNull(OnlineMusic.netEaseURL(bad))
        assertThrows(IllegalArgumentException::class.java) { OnlineMusic.playerURL("../other") }
    }

    @Test fun sharedCollection() {
        val input = "分享《春》：https://music.163.com/song?id=123&userid=9 (来自网易云音乐)\nhttps://y.music.163.com/m/playlist?id=123&token=secret https://music.163.com/#/song?id=123"
        val entries = OnlineMusic.netEaseLinks(input)
        assertEquals(listOf("https://music.163.com/song?id=123", "https://music.163.com/playlist?id=123"),
            entries.map { it.publicURL })
        assertEquals("春", entries.first().title)
        assertNull(entries.last().title)
        assertNull(OnlineMusic.netEaseURL(input))
        assertTrue(OnlineMusic.netEaseLinks("https://evil.test/?to=https://music.163.com/song?id=123").isEmpty())
        assertTrue(OnlineMusic.netEaseLinks("x".repeat(8192) + input).isEmpty())
    }

    @Test fun nativeTrack() {
        val ep = OnlineMusic.episode(OnlineSong("Xy123", "江上", "测试", 23))
        assertTrue(ep.isMusic && ep.isOnlineMusic)
        assertFalse(ep.isLive)
        assertEquals("https://api.audius.co/v1/tracks/Xy123/stream", ep.audioUrl)
        assertEquals(23L, ep.durationSec)
    }

    @Test fun filterAccess() {
        val song = """{"id":"a123","title":"测试","duration":12,"is_available":true,"is_unlisted":false,"is_streamable":true,"is_stream_gated":false,"access":{"stream":true}}"""
        val rows = listOf(song, song, song.replace("a123", "x/y"),
            song.replace("a123", "b").replace("false", "true"),
            song.replace("a123", "c").replace("stream\":true", "stream\":false"),
            song.replace("a123", "e").replace("{\"id\"", "{\"allowed_api_keys\":[\"private\"],\"id\""),
            song.replace("a123", "f").replace("{\"id\"", "{\"access_authorities\":[\"private\"],\"id\""),
            song.replace("a123", "d").replace("is_stream_gated", "unknown"))
        assertEquals(listOf("a123"), OnlineMusic.parse("""{"data":[""" + rows.joinToString() + "]}").map { it.id })
        assertThrows(org.json.JSONException::class.java) { OnlineMusic.parse("{") }
    }
}
