package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.HistoryEntry
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class HistoryCleanupTest {
    @get:Rule val folder = TemporaryFolder()
    private fun episode(i: Int) = Episode("past$i", "标题", "", "https://example.invalid/$i", "", "节目")

    @Test fun oldRowsSurviveCleanupAsPointsAndResumeWithoutHistory() {
        val old = JSONArray()
        for (i in 1..4) old.put(JSONObject().put("episode", EpisodeJson.toJson(episode(i)))
            .put("positionMs", i * 3000).put("durationMs", 120000).put("played", i == 4))
        File(folder.root, "history.json").writeText(old.toString())
        val store = HistoryStore(folder.root)
        store.clear(onlyPlayed = true, keepPositions = false)
        assertEquals(3, store.history.value.size)
        store.clear(onlyPlayed = false, keepPositions = true)
        JsonWriter.flush()
        val reloaded = HistoryStore(folder.root)
        assertTrue(reloaded.history.value.isEmpty())
        assertFalse(File(folder.root, "resume_points.json").readText().contains("标题"))
        for (i in 1..3) {
            reloaded.record(episode(i), 100)
            assertEquals(i * 3000L, reloaded.positionFor("past$i"))
        }
        assertTrue(reloaded.points.value.isEmpty())
        JsonWriter.flush()
    }

    @Test fun applePointsRoundTripThroughSyncAndDoNotReviveClearedRows() {
        val point = JSONObject("""{"1a7788c961138c92":{"positionMs":3000,"updatedAtMs":1798421808103,"durationMs":120000}}""")
        val store = HistoryStore(folder.root)
        val decoded = ResumePoint.decode(point)
        store.mergeForRestore(emptyList(), decoded)
        store.mergeForRestore(listOf(HistoryEntry(episode(1), 100, 120000, 3000)), decoded)
        assertTrue(store.history.value.isEmpty())
        assertEquals(3000L, store.positionFor("past1"))
        assertEquals(decoded, ResumePoint.decode(ResumePoint.encode(store.points.value)))
        store.updatePosition("past1", 4200, 120000)
        assertEquals(4200L, store.positionFor("past1"))
        store.clear(onlyPlayed = false, keepPositions = false)
        store.updatePosition("past1", 5400, 120000)
        assertEquals(0L, store.positionFor("past1"))
        JsonWriter.flush()
    }
}
