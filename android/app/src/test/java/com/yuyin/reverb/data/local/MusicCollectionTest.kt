package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.MusicArtist
import org.junit.Assert.*
import org.junit.Test

class MusicCollectionTest {
    @Test fun artistFollowsAreLocalAndKeyedByProviderAndId() {
        val a = MusicArtist.parse("netease:12", " Alex ")!!
        val b = MusicArtist.parse("audius:12", "Alex")!!
        val c = MusicArtist.parse("netease:13", "Alex")!!
        val song = Episode("netease-track:1", "one", "", "netease://track/1", "", "Alex", artists = listOf(a, c))
        val original = MusicCollection().toggleArtist(a).toggleArtist(b).toggleArtist(c).record(song)
        val read = MusicCollection.decode(original.encode())
        assertEquals(listOf(c, b, a), read.artists)
        assertEquals(listOf(a, c), read.online[song.id]?.artists)
        assertEquals(listOf(c, b), read.toggleArtist(a).artists)
        assertTrue(read.favorites.isEmpty())
        assertNull(MusicArtist.parse("netease:0", "Alex"))
    }

    @Test fun retryRequiresOriginalPersistedPlaylist() {
        val old = MusicCollection().toggle(track(1), "A").reconcile()
        val id = "playlist:" + old.listIDs.getValue("A")
        assertNull(MusicCollection.recover(id, null))
        assertNull(MusicCollection.recover(id, "{"))
        assertNull(MusicCollection.recover(id, MusicCollection().toggle(track(2), "A").reconcile().encode()))
        assertEquals("B", MusicCollection.recover(id, old.rename("A", "B").encode())?.title(id))
    }

    @Test fun pinSurvivesRenameButNotRecreation() {
        val old = MusicCollection().toggle(track(1), "A").reconcile()
        val id = "playlist:" + old.listIDs.getValue("A")
        val renamed = MusicCollection.decode(old.rename("A","B").encode())
        assertEquals("B", renamed.title(id))
        val deleted = renamed.remove(track(1).id).reconcile()
        assertNull(deleted.toggle(track(2),"B").reconcile().title(id))
    }
    private fun track(i: Int) = Episode("netease-track:$i", "title", "", "private-url", "private-art", "artist")
    @Test fun assignSeveralListsWithoutTouchingHeartHistoryOrOrder() {
        val song = track(1)
        val before = MusicCollection().toggle(song, "*").record(song)
            .toggle(song, "A").toggle(track(2), "A").toggle(song, "B")
        val after = before.assign(song, setOf("A", "C", "D"))
        assertEquals(listOf("A", "C", "D"), after.names)
        assertEquals(before.lists["A"], after.lists["A"])
        assertEquals(before.favorites, after.favorites)
        assertEquals(before.recent, after.recent)
        val restored = MusicCollection.decode(after.encode())
        assertEquals(after.lists, restored.lists)
        assertEquals(after.online.keys, restored.online.keys)
        assertFalse(after.encode().contains("private-"))
        assertEquals(listOf(track(2).id), after.assign(song, emptySet()).lists["A"])
        assertEquals(listOf("A", "B"), before.names)
    }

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
