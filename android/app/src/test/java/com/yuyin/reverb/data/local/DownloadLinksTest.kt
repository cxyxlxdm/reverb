package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class DownloadLinksTest {
    @get:Rule val folder = TemporaryFolder()
    private val episode = Episode("1", "测试", "", "https://example.invalid/a.mp3", "", "示例")

    @Test fun linkOnlyRoundTripDoesNotMarkDownloaded() {
        val file = File(folder.root, "downloads.json")
        DownloadStore(file).restoreLinks(listOf(episode, episode))
        val store = DownloadStore(file)
        assertFalse(store.contains(episode.id))
        assertNull(store.get(episode.id))
        assertEquals(listOf(episode), store.links.value)
        val json = JSONObject().put("downloads", JSONArray().put(EpisodeJson.toJson(store.backupEpisodes().single())))
        val preview = BackupManager.preview(json.toString())
        assertEquals(setOf(BackupManager.Section.DOWNLOADS), preview.sections)
        assertEquals(1, preview.downloadCount)
        store.removeLink(episode.id)
        assertTrue(DownloadStore(file).backupEpisodes().isEmpty())
    }

    @Test fun localAudioTakesPrecedenceAndMissingFilesBecomeLinks() {
        val file = File(folder.root, "downloads.json")
        val audio = folder.newFile("audio.mp3").apply { writeText("audio") }
        val store = DownloadStore(file)
        store.restoreLinks(listOf(episode))
        store.add(episode, audio.absolutePath)
        store.restoreLinks(listOf(episode))
        assertTrue(DownloadStore(file).links.value.isEmpty())
        assertEquals(listOf(episode), store.backupEpisodes())
        assertTrue(store.contains(episode.id))
        audio.delete()
        val restored = DownloadStore(file)
        assertFalse(restored.contains(episode.id))
        assertEquals(listOf(episode), restored.links.value)
    }

    @Test fun deletingOfflineAudioKeepsLinksLateArrivalsAndFailedDeletions() {
        val file = File(folder.root, "downloads.json")
        val store = DownloadStore(file)
        val audio = folder.newFile("one").apply { writeText("audio") }
        store.restoreLinks(listOf(episode.copy(id = "link")))
        store.add(episode, audio.absolutePath)
        store.add(episode.copy(id = "fail"), folder.newFolder("directory").absolutePath)
        val confirmed = store.downloads.value
        store.add(episode.copy(id = "late"), folder.newFile("two").apply { writeText("ok") }.absolutePath)
        assertEquals(setOf("1"), store.deleteFiles(confirmed))
        assertFalse(audio.exists())
        assertTrue(store.contains("fail"))
        assertTrue(DownloadStore(file).contains("late"))
        assertEquals(listOf("link"), store.links.value.map { it.id })
        assertTrue(store.deleteFiles(emptyList()).isEmpty())
    }
}
