package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.util.ShortHash
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.HistoryEntry
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** 播放历史：最近播放置顶，记录续播进度，最多保留 100 条。 */
class HistoryStore internal constructor(dir: File) {
    constructor(context: Context) : this(context.filesDir)
    private val file = File(dir, "history.json")
    private val pointsFile = File(dir, "resume_points.json")
    private val lock = Any()
    private val max = 100

    private val _history = MutableStateFlow(load())
    val history: StateFlow<List<HistoryEntry>> = _history

    private val _points = MutableStateFlow(loadPoints())
    val points: StateFlow<Map<String, ResumePoint>> = _points

    private fun loadPoints(): Map<String, ResumePoint> {
        if (!pointsFile.exists()) return emptyMap()
        return try {
            val loaded = ResumePoint.decode(JSONObject(pointsFile.readText()))
            loaded - _history.value.map { ShortHash.hex16(it.episode.id) }.toSet()
        } catch (_: Exception) {
            JsonWriter.markLoadFailed(pointsFile)
            emptyMap()
        }
    }

    private fun setPoints(value: Map<String, ResumePoint>) {
        if (value == _points.value) return
        _points.value = value
        JsonWriter.write(pointsFile) { ResumePoint.encode(value).toString() }
    }

    fun hasSavedPosition(episodeId: String): Boolean =
        _points.value.isNotEmpty() && ShortHash.hex16(episodeId) in _points.value

    fun positionFor(episodeId: String): Long =
        _history.value.firstOrNull { it.episode.id == episodeId }?.positionMs
            ?: _points.value[ShortHash.hex16(episodeId)]?.positionMs ?: 0L

    /** 开始播放某集：置顶，保留已有进度。 */
    fun record(episode: Episode, now: Long) {
        synchronized(lock) {
            val key = ShortHash.hex16(episode.id)
            val saved = _points.value[key]
            val existing = _history.value.firstOrNull { it.episode.id == episode.id }
            val list = _history.value.filterNot { it.episode.id == episode.id }.toMutableList()
            list.add(
                0,
                HistoryEntry(
                    episode = episode,
                    positionMs = existing?.positionMs ?: saved?.positionMs ?: 0L,
                    durationMs = existing?.durationMs ?: saved?.durationMs ?: 0L,
                    updatedAt = now
                )
            )
            val trimmed = if (list.size > max) list.subList(0, max).toList() else list
            _history.value = trimmed
            persist(trimmed)
            if (saved != null) setPoints(_points.value - key)
        }
    }

    /** 更新当前集进度（不改变顺序，避免频繁写导致抖动）。 */
    fun updatePosition(episodeId: String, positionMs: Long, durationMs: Long) {
        synchronized(lock) {
            if (_history.value.none { it.episode.id == episodeId }) {
                // 清理后仍在播放时，只推进保留的进度，不让已删历史重新出现。
                val key = ShortHash.hex16(episodeId)
                if (key !in _points.value) return
                val point = ResumePoint(positionMs, durationMs, System.currentTimeMillis())
                setPoints(if (point.valid) _points.value + (key to point) else _points.value - key)
                return
            }
            val list = _history.value.map {
                if (it.episode.id == episodeId) it.copy(positionMs = positionMs, durationMs = durationMs) else it
            }
            _history.value = list
            persist(list)
        }
    }

    fun isPlayed(episodeId: String): Boolean =
        _history.value.firstOrNull { it.episode.id == episodeId }?.played ?: false

    /** 标记某集是否已播完（不改变顺序）。 */
    fun markPlayed(episodeId: String, played: Boolean) {
        synchronized(lock) {
            if (_history.value.none { it.episode.id == episodeId }) return
            val list = _history.value.map {
                if (it.episode.id == episodeId) it.copy(played = played) else it
            }
            _history.value = list
            persist(list)
            com.yuyin.reverb.util.Logger.i("HistoryStore", "markPlayed id=$episodeId played=$played")
        }
    }

    fun clear(onlyPlayed: Boolean, keepPositions: Boolean) = synchronized(lock) {
        if (onlyPlayed) {
            _history.value = _history.value.filterNot { it.played }
        } else {
            val retained = if (keepPositions) _points.value.toMutableMap() else mutableMapOf()
            if (keepPositions) {
                val now = System.currentTimeMillis()
                for (row in _history.value) if (row.hasResumePoint) {
                    retained[ShortHash.hex16(row.episode.id)] = ResumePoint(row.positionMs, row.durationMs, now)
                }
            }
            setPoints(retained)
            _history.value = emptyList()
        }
        persist(_history.value)
    }

    /** 同时合并历史与独立进度，旧快照不能把已清理的未听完记录写回列表。 */
    fun mergeForRestore(incoming: List<HistoryEntry>, points: Map<String, ResumePoint>) = synchronized(lock) {
        if (incoming.isEmpty() && points.isEmpty()) return@synchronized
        val rows = _history.value.associateBy { it.episode.id }.toMutableMap()
        val saved = _points.value.toMutableMap()
        for (row in incoming) {
            val id = row.episode.id
            val key = ShortHash.hex16(id)
            if ((rows[id]?.updatedAt ?: -1) >= row.updatedAt ||
                (saved[key]?.updatedAtMs ?: -1) >= row.updatedAt) continue
            rows[id] = row
            saved.remove(key)
        }
        if (points.isNotEmpty()) {
            val visible = rows.keys.associateBy(ShortHash::hex16)
            for ((key, point) in points) {
                val row = visible[key]?.let { rows[it] }
                if (row != null) {
                    if (point.updatedAtMs > row.updatedAt) {
                        rows[row.episode.id] = row.copy(positionMs = point.positionMs, durationMs = point.durationMs,
                            updatedAt = point.updatedAtMs, played = false)
                    }
                } else if (point.updatedAtMs > (saved[key]?.updatedAtMs ?: 0)) saved[key] = point
            }
        }
        setPoints(saved)
        _history.value = rows.values.sortedByDescending { it.updatedAt }.take(max)
        persist(_history.value)
    }

    private fun load(): List<HistoryEntry> {
        if (!file.exists()) return emptyList()
        return try {
            val arr = JSONArray(file.readText())
            val out = ArrayList<HistoryEntry>(arr.length())
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                // 逐条宽容:原先这里是抛异常型的 `o.getJSONObject("episode")`,
                // 一条缺 episode 键的记录就把整个循环打断 ⇒ **整份历史被当成空**,
                // 之后任何一次 persist(播放中每约 5 秒就有一次)都会把这个空态永久落盘。
                // 现在坏的那一条只丢那一条,其余照常读回(REVIEW-2026-10-25 高-3 附带条)。
                val epObj = o.optJSONObject("episode") ?: continue
                val h = runCatching {
                    HistoryEntry(
                        episode = EpisodeJson.fromJson(epObj),
                        positionMs = o.optLong("positionMs"),
                        durationMs = o.optLong("durationMs"),
                        updatedAt = o.optLong("updatedAt"),
                        played = o.optBoolean("played", false)
                    )
                }.getOrNull()
                if (h != null) out.add(h)
                else com.yuyin.reverb.util.Logger.w("HistoryStore", "history.json 第 $i 条读坏了,跳过")
            }
            out
        } catch (e: Exception) {
            // 顶层解析失败 → 只当"这次读不出来",不当"用户没有历史":标记 + 留证,
            // 空态整份写回由 JsonWriter 的空态闸挡下(见那里的 writeAtomically)
            JsonWriter.markLoadFailed(file)
            com.yuyin.reverb.util.Logger.e("HistoryStore", "history.json 读取失败,按空处理", e)
            emptyList()
        }
    }

    /**
     * 去抖异步写。**JSON 的构造也推迟到 IO 线程上**(见 [JsonWriter]) ——
     * 播放中每约 5 秒就会走一次这里,而这份文件实测可达几百 KB,
     * 原先整段跑在主线程的 ticker 上。
     */
    private fun persist(list: List<HistoryEntry>) {
        JsonWriter.write(file) {
            val arr = JSONArray()
            for (h in list) {
                arr.put(
                    JSONObject()
                        .put("episode", EpisodeJson.toJson(h.episode))
                        .put("positionMs", h.positionMs)
                        .put("durationMs", h.durationMs)
                        .put("updatedAt", h.updatedAt)
                        .put("played", h.played)
                )
            }
            arr.toString()
        }
    }
}
