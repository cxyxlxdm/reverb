package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.data.model.DownloadedEpisode
import com.yuyin.reverb.data.model.Episode
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** 已下载分集的持久化列表。 */
class DownloadStore internal constructor(private val file: File) {
    constructor(context: Context) : this(File(context.filesDir, "downloads.json"))
    private val lock = Any()

    // 备份只恢复链接。与离线文件共用一个账本，但播放器和离线计数只读取 downloads。
    private val _links = MutableStateFlow<List<Episode>>(emptyList())
    val links: StateFlow<List<Episode>> = _links

    private val _downloads = MutableStateFlow(load())
    val downloads: StateFlow<List<DownloadedEpisode>> = _downloads

    fun backupEpisodes(): List<Episode> = synchronized(lock) {
        _downloads.value.map { it.episode } + _links.value
    }

    fun restoreLinks(episodes: List<Episode>) = synchronized(lock) {
        val offline = _downloads.value.mapTo(hashSetOf()) { it.episode.id }
        _links.value = (episodes + _links.value).filter { it.id.isNotBlank() && it.id !in offline }
            .distinctBy { it.id }
        persist(_downloads.value)
    }

    fun get(episodeId: String): DownloadedEpisode? = _downloads.value.firstOrNull { it.episode.id == episodeId }

    fun contains(episodeId: String): Boolean = _downloads.value.any { it.episode.id == episodeId }

    fun add(episode: Episode, localPath: String) {
        synchronized(lock) {
            val list = _downloads.value.toMutableList()
            list.removeAll { it.episode.id == episode.id }
            list.add(0, DownloadedEpisode(episode, localPath))
            _links.value = _links.value.filterNot { it.id == episode.id }
            _downloads.value = list
            persist(list)
        }
    }

    fun remove(episodeId: String) {
        synchronized(lock) {
            _links.value = _links.value.filterNot { it.id == episodeId }
            val list = _downloads.value.filterNot { it.episode.id == episodeId }
            _downloads.value = list
            persist(list)
        }
    }

    fun removeLink(episodeId: String) = synchronized(lock) {
        _links.value = _links.value.filterNot { it.id == episodeId }
        persist(_downloads.value)
    }

    /** 只删除确认时列出的文件。失败的记录、后来下载的单集和待下载链接都保留。 */
    internal fun deleteFiles(selected: List<DownloadedEpisode>): Set<String> = synchronized(lock) {
        val requested = selected.associateBy { it.episode.id }
        val removed = mutableSetOf<String>()
        val kept = _downloads.value.filterNot { item ->
            val id = item.episode.id
            requested[id] == item && runCatching {
                val audio = File(item.localPath)
                !audio.exists() || (audio.isFile && audio.delete())
            }.getOrDefault(false) && removed.add(id)
        }
        if (removed.isNotEmpty()) {
            _downloads.value = kept
            persist(kept)
        }
        removed
    }

    private fun load(): List<DownloadedEpisode> {
        if (!file.exists()) return emptyList()
        return try {
            val arr = JSONArray(file.readText())
            val out = ArrayList<DownloadedEpisode>(arr.length())
            val pending = mutableListOf<Episode>()
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val path = o.optString("localPath")
                // `getJSONObject("episode")` → `optJSONObject` + 逐条 runCatching:
                // 原先缺 episode 键会抛 JSONException,跳出整个循环 ⇒ **一份好端端的下载账本
                // 因为一条坏记录被当成"零下载"**,而那个空态紧接着就会被 persist 落回盘上
                // (REVIEW-2026-10-25 高-3 附带条,与 HistoryStore 同型)
                val epObj = o.optJSONObject("episode") ?: continue
                val d = runCatching { DownloadedEpisode(EpisodeJson.fromJson(epObj), path) }.getOrNull()
                if (d != null) {
                    // 系统换机也只带回账本，没有对应文件的旧记录降级成链接。
                    if (path.isNotBlank() && File(path).isFile && File(path).length() > 0) out.add(d)
                    else if (d.episode.id.isNotBlank()) pending.add(d.episode)
                } else com.yuyin.reverb.util.Logger.w("DownloadStore", "downloads.json 第 $i 条读坏了,跳过")
            }
            val offline = out.mapTo(hashSetOf()) { it.episode.id }
            _links.value = pending.filterNot { it.id in offline }.distinctBy { it.id }
            out
        } catch (e: Exception) {
            // 读坏 ≠ 一个下载都没有:标记 + 留证(见 JsonWriter)
            JsonWriter.markLoadFailed(file)
            com.yuyin.reverb.util.Logger.e("DownloadStore", "downloads.json 读取失败,按空处理", e)
            emptyList()
        }
    }

    private fun persist(list: List<DownloadedEpisode>) {
        try {
            val arr = JSONArray()
            for (d in list) {
                arr.put(
                    JSONObject()
                        .put("episode", EpisodeJson.toJson(d.episode))
                        .put("localPath", d.localPath)
                )
            }
            for (episode in _links.value) {
                arr.put(JSONObject().put("episode", EpisodeJson.toJson(episode)).put("localPath", ""))
            }
            // 原子写:.part → rename,见 JsonWriter.writeAtomically(REVIEW-2026-10-25 高-3 A 步)
            JsonWriter.writeAtomically(file, arr.toString())
        } catch (e: Exception) {
        }
    }
}
