package com.yuyin.reverb.data.local

import com.yuyin.reverb.data.model.MusicArtist
import android.content.Context
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.remote.NeteaseSource
import com.yuyin.reverb.data.remote.OnlineMusic
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject

/** 音乐独立于播客收藏、统计与待播。用带来源的 id 区分同名歌曲。 */
internal data class MusicCollection(
    val lists: Map<String, List<String>> = emptyMap(),
    val recent: List<String> = emptyList(),
    val online: Map<String, Episode> = emptyMap(),
    val listIDs: Map<String, String> = emptyMap(),
    val artists: List<MusicArtist> = emptyList()
) {
    fun toggleArtist(artist: MusicArtist) = copy(artists =
        if (artists.any { it.id == artist.id }) artists.filterNot { it.id == artist.id } else listOf(artist) + artists)

    fun reconcile(): MusicCollection {
        val seen = mutableSetOf<String>()
        return copy(listIDs = names.associateWith { name ->
            listIDs[name]?.takeIf { Destinations.valid("playlist:$it") && seen.add(it) }
                ?: java.util.UUID.randomUUID().toString()
        })
    }
    fun rename(old: String, name: String): MusicCollection {
        if (old !in names || name in lists || name.isBlank() || name == "*" || name.length > 80) return this
        val id = reconcile().listIDs.getValue(old)
        return copy(lists = lists - old + (name to lists.getValue(old)), listIDs = listIDs - old + (name to id))
    }
    fun title(id: String) = listIDs.entries.firstOrNull { "playlist:" + it.value == id }?.key

    val favorites get() = lists["*"].orEmpty()
    val names get() = lists.keys.filterNot { it == "*" }.sorted()

    fun toggle(ep: Episode, name: String): MusicCollection {
        val old = lists[name].orEmpty()
        val updated = if (ep.id in old) old - ep.id else old + ep.id
        return copy(lists = if (updated.isEmpty()) lists - name else lists + (name to updated)).keep(ep)
    }

    // 只变更这首歌的歌单归属，已在歌单里的曲目不重新排序。
    fun assign(ep: Episode, selected: Set<String>): MusicCollection {
        val next = lists.toMutableMap()
        for (name in names.toSet() + selected) {
            if (name == "*" || name.isBlank()) continue
            val ids = lists[name].orEmpty()
            if ((ep.id in ids) == (name in selected)) continue
            if (name in selected) next[name] = ids + ep.id
            else if (ids.size == 1) next.remove(name)
            else next[name] = ids - ep.id
        }
        return copy(lists = next).keep(ep)
    }

    fun record(ep: Episode) = if (recent.firstOrNull() == ep.id || !ep.isMusic) this
        else copy(recent = (listOf(ep.id) + recent).distinct().take(200)).keep(ep)

    fun remove(id: String) = copy(
        recent = recent - id, lists = lists.mapValues { it.value - id }.filterValues { it.isNotEmpty() },
        online = online - id
    )

    fun clearHistory() = copy(recent = emptyList()).keep(null)

    private fun keep(ep: Episode?): MusicCollection {
        val retained = (lists.values.flatten() + recent).toSet()
        val tracks = if (ep?.isOnlineMusic == true) online + (ep.id to ep) else online
        return copy(online = tracks.filterKeys { it in retained })
    }

    // 不存播放地址、封面链接或登录态。读取时只用来源校验过的编号重建播放项。
    fun encode(): String = JSONObject().apply {
        put("listIDs", JSONObject(listIDs))
        put("lists", JSONObject().apply { lists.forEach { (name, ids) -> put(name, JSONArray(ids)) } })
        put("recent", JSONArray(recent))
        put("artists", encodeArtists(artists))
        put("tracks", JSONArray().apply {
            online.values.forEach { ep ->
                put(JSONObject().put("id", ep.id).put("title", ep.title)
                    .put("artist", ep.podcastTitle).put("seconds", ep.durationSec).put("artists", encodeArtists(ep.artists)))
            }
        })
    }.toString()

    companion object {
        // 从当前偏好重新读取时只认持久标识，不能按歌单名匹配。
        fun recover(id: String, raw: String?): MusicCollection? =
            raw?.let { runCatching { decode(it).reconcile() }.getOrNull() }?.takeIf { it.title(id) != null }

        private fun encodeArtists(artists: List<MusicArtist>) = JSONArray().apply {
            artists.forEach { put(JSONObject().put("id", it.id).put("name", it.name)) }
        }

        private fun decodeArtists(data: JSONObject) = data.optJSONArray("artists")?.let { rows ->
            (0 until rows.length()).mapNotNull { i ->
                val row = rows.optJSONObject(i) ?: return@mapNotNull null
                MusicArtist.parse(row.optString("id"), row.optString("name"))
            }.distinctBy { it.id }
        }.orEmpty()

        fun decode(raw: String): MusicCollection {
            val data = JSONObject(raw)
            fun ids(a: JSONArray) = List(a.length()) { a.getString(it) }.distinct()
            val groups = data.getJSONObject("lists")
            val tracks = data.getJSONArray("tracks")
            val online = buildMap {
                for (i in 0 until tracks.length()) {
                    val row = tracks.getJSONObject(i)
                    val id = row.getString("id")
                    val url = runCatching {
                        when {
                            id.startsWith("netease-track:") -> NeteaseSource.pseudo(id.substringAfter(':'))
                            id.startsWith("audius-track:") -> OnlineMusic.playerURL(id.substringAfter(':'))
                            else -> null
                        }
                    }.getOrNull() ?: continue
                    put(id, Episode(id, row.getString("title"), "", url, "", row.getString("artist"), row.optLong("seconds"), artists = decodeArtists(row)))
                }
            }
            return MusicCollection(groups.keys().asSequence().associateWith { ids(groups.getJSONArray(it)) },
                ids(data.getJSONArray("recent")).take(200), online, data.optJSONObject("listIDs")?.let { values ->
                    values.keys().asSequence().associateWith { values.getString(it) }
                }.orEmpty(), decodeArtists(data))
        }

        fun migrate(legacy: Map<String, *>): MusicCollection {
            val groups = mutableMapOf<String, MutableList<String>>()
            for ((file, keys) in legacy) {
                if (!LocalMusic.audio(file) || keys !is Set<*>) continue
                for (key in keys.filterIsInstance<String>()) groups.getOrPut(key) { mutableListOf() }.add("local-music:$file")
            }
            return MusicCollection(groups)
        }
    }
}

internal class MusicShelf private constructor(context: Context) {
    private val prefs = context.getSharedPreferences("music_lists", Context.MODE_PRIVATE)
    private val navigation by lazy { NavigationStore.get(context) }
    private val initial = runCatching {
        (prefs.getString(KEY, null)?.let { MusicCollection.decode(it) } ?: MusicCollection.migrate(prefs.all)).reconcile()
    }
    private val state = MutableStateFlow(initial.getOrDefault(MusicCollection()))
    val items = state.asStateFlow()
    private var readable = initial.isSuccess

    @Synchronized fun retry(id: String) {
        if (readable && state.value != MusicCollection()) return
        val raw = runCatching { prefs.getString(KEY, null) }.getOrNull()
        val saved = MusicCollection.recover(id, raw) ?: return
        readable = true
        state.value = saved
    }

    @Synchronized private fun save(input: MusicCollection): Boolean {
        if (!readable) return false
        val old = state.value
        if (input == old) return true
        val next = if (old.lists.keys != input.lists.keys) input.reconcile() else input
        val editor = prefs.edit().clear().putString(KEY, next.encode())
        if (old.listIDs == next.listIDs) editor.apply() else if (!editor.commit()) return false
        state.value = next
        val deleted = old.listIDs.values.toSet() - next.listIDs.values.toSet()
        if (deleted.isNotEmpty()) navigation.removed(deleted.map { "playlist:$it" }.toSet())
        return true
    }
    @Synchronized fun follow(artist: MusicArtist) = save(state.value.toggleArtist(artist))
    @Synchronized fun persistIDs() = readable && prefs.edit().putString(KEY, state.value.encode()).commit()
    fun rename(old: String, name: String): Boolean {
        val next = state.value.rename(old, name.trim())
        return next != state.value && save(next)
    }

    fun toggle(ep: Episode, name: String = "*") = save(state.value.toggle(ep, name))
    fun assign(ep: Episode, selected: Set<String>) = save(state.value.assign(ep, selected))
    fun record(ep: Episode) = save(state.value.record(ep))
    fun remove(id: String) = save(state.value.remove(id))
    fun clearHistory() = save(state.value.clearHistory())

    companion object {
        private const val KEY = "shelf/v1"
        private var instance: MusicShelf? = null
        @Synchronized fun get(context: Context) =
            instance ?: MusicShelf(context.applicationContext).also { instance = it }
    }
}
