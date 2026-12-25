package com.yuyin.reverb.data.local

import org.junit.Assert.*
import org.junit.Test

class LocalMusicTest {
    @Test fun privateNames() {
        assertFalse(LocalMusic.audio("../test.mp3"))
        assertFalse(LocalMusic.audio(".temp.m4a"))
        assertFalse(LocalMusic.audio("note.txt"))
        assertTrue(LocalMusic.audio("歌手 - Title.MP3"))
        val ep = LocalMusic.episode("歌手 - Title - 2.mp3", "Music")
        assertEquals("歌手", ep.podcastTitle)
        assertEquals("Title - 2", ep.title)
        assertEquals("歌手 - Title.lrc", LocalMusic.lyrics("歌手 - Title.MP3"))
    }

    @Test fun timedLyrics() {
        val lines = LocalMusic.parse("[01:00][00:03.25]A\n[00:60]X\n[ar:test]\n[00:00.50]B")
        assertEquals(listOf(500L to "B", 3250L to "A", 60000L to "A"), lines)
    }
}
