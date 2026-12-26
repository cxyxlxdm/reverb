package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import org.junit.Assert.*
import org.junit.Test

class MusicCollectionTest {
    private fun track(i: Int) = Episode("netease-track:$i", "title", "", "private-url", "private-art", "artist")
    @Test fun migrateAndMixSources() {
        val local = LocalMusic.episode("A.mp3", "music")
        val music = MusicCollection.migrate(mapOf("A.mp3" to setOf("*", "Walk")))
            .toggle(track(1), "Walk").record(track(1)).record(local)
        assertEquals(listOf(local.id, track(1).id), music.lists["Walk"])
        assertEquals(listOf(local.id), music.favorites)
        assertFalse(music.encode().contains("private-"))
        val restored = MusicCollection.decode(music.encode())
        assertEquals(music.recent, restored.recent)
        assertEquals("netease://track/1", restored.online[track(1).id]?.audioUrl)
        assertTrue(restored.remove(local.id).favorites.isEmpty())
        assertEquals(listOf(track(1).id), restored.remove(local.id).recent)
    }
    @Test fun recentIsUniqueBoundedAndIndependentOfPlaylists() {
        val saved = (1..201).fold(MusicCollection().toggle(track(1), "*")) { s, i -> s.record(track(i)) }
        assertEquals(200, saved.recent.size)
        assertEquals(track(201).id, saved.recent.first())
        assertEquals(200, saved.record(track(2)).recent.size)
        assertEquals(track(2).id, saved.record(track(2)).recent.first())
        assertEquals(setOf(track(1).id), saved.clearHistory().online.keys)
        assertTrue(saved.clearHistory().toggle(track(1), "*").online.isEmpty())
        assertEquals(saved, saved.record(track(1).copy(id = "podcast")))
    }
}
