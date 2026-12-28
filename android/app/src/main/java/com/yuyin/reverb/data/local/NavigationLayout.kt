package com.yuyin.reverb.data.local

import android.content.Context
import android.util.AtomicFile
import java.io.File
import java.security.MessageDigest
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.receiveAsFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject

internal object Destinations {
    val classic = listOf("discover", "inbox", "library")
    val all = classic + listOf("music", "subscriptions", "history", "queue", "downloads", "notes", "radio", "bilibili")
    val scenes = listOf("daily", "commute", "sleep")
    val landing = listOf("last", "online", "local", "mine")
    val templates = listOf(listOf("music", "inbox", "discover", "library"),
        listOf("inbox", "discover", "library"), listOf("inbox", "music"), classic)
    private val objectId = Regex("channel:[a-f0-9]{64}|playlist:[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}")
    fun module(id: String) = when (id.substringBefore(':')) {
        "playlist" -> "music"
        "channel" -> "subscriptions"
        else -> id
    }
    fun valid(id: String) = id in all || objectId.matches(id)
    fun channel(id: String) = "channel:" + MessageDigest.getInstance("SHA-256")
        .digest(id.toByteArray()).joinToString("") { "%02x".format(it) }
    fun section(id: String) = when (id) {
        "subscriptions" -> "subs"
        "downloads" -> "dl"
        else -> id
    }
}

internal data class NavScene(val items: List<String>, val home: String = items.firstOrNull().orEmpty(), val musicLanding: String = "last") {
    fun repair(disabled: Set<String>, online: Boolean = true): NavScene {
        val safe = items.filter { Destinations.valid(it) && Destinations.module(it) !in disabled }
            .distinct().take(5).ifEmpty { listOf("library") }
        return NavScene(safe, home.takeIf { it in safe } ?: safe.first(), when {
            musicLanding !in Destinations.landing -> "last"
            !online && musicLanding == "online" -> "local"
            else -> musicLanding
        })
    }
    fun add(id: String, replacing: String? = null): NavScene = when {
        id in items || !Destinations.valid(id) -> this
        items.size < 5 -> copy(items = items + id)
        replacing !in items -> this
        else -> copy(items = items.map { if (it == replacing) id else it }, home = if (home == replacing) id else home)
    }
    fun remove(id: String) = if (items.size < 2) this else copy(items = items - id).repair(emptySet())
    fun move(id: String, to: Int): NavScene {
        if (id !in items || to !in items.indices) return this
        return copy(items = items.toMutableList().apply { remove(id); add(to, id) })
    }
    fun encode() = JSONObject().put("items", JSONArray(items)).put("home", home).put("musicLanding", musicLanding)
}

internal data class NavigationLayout(
    val activeScene: String = "daily",
    val revision: Long = 0,
    val disabled: Set<String> = emptySet(),
    val scenes: Map<String, NavScene> = defaults
) {
    val scene get() = scenes.getValue(activeScene)
    fun editing(next: NavScene) = copy(scenes = scenes + (activeScene to next))
    fun switched(module: String, enabled: Boolean): NavigationLayout {
        require(module in setOf("music", "radio", "bilibili"))
        val blocked = if (enabled) disabled - module else disabled + module
        // 广播只沿用原有偏好，模板与历史配置同样要清理对应入口。
        return copy(disabled = blocked).normalize().copy(disabled = blocked - "radio")
    }
    fun normalize(online: Boolean = true) = copy(scenes = scenes.mapValues { it.value.repair(disabled, online) })
    fun encode(): String = JSONObject().put("schemaVersion", 1).put("defaultsVersion", 2)
        .put("revision", revision).put("activeScene", activeScene)
        .put("disabled", JSONArray(disabled)).put("scenes", JSONObject().apply {
            scenes.forEach { (key, scene) -> put(key, scene.encode()) }
        }).toString()
    class Newer : Exception()
    companion object {
        private val oldCommute = NavScene(listOf("inbox", "downloads", "music", "library"))
        val defaults = mapOf("daily" to NavScene(Destinations.classic),
            "commute" to NavScene(listOf("discover", "inbox", "music", "library")),
            "sleep" to NavScene(listOf("downloads", "music")))
        fun decode(text: String): NavigationLayout {
            val raw = JSONObject(text)
            if (raw.getInt("schemaVersion") > 1) throw Newer()
            require(raw.getInt("schemaVersion") == 1)
            val rev = raw.getLong("revision")
            require(rev in 0 until Long.MAX_VALUE)
            val data = raw.getJSONObject("scenes")
            fun strings(json: JSONArray) = List(json.length()) { json.optString(it) }
            val disabled = strings(raw.optJSONArray("disabled") ?: JSONArray()).intersect(setOf("music","bilibili"))
            return NavigationLayout(raw.optString("activeScene").takeIf { it in defaults } ?: "daily", rev, disabled,
                defaults.mapValues { (key, fallback) ->
                    val obj = data.optJSONObject(key) ?: return@mapValues fallback
                    val saved = NavScene(strings(obj.optJSONArray("items") ?: JSONArray()), obj.optString("home"), obj.optString("musicLanding"))
                    // 只识别旧版完整默认值，升级后手动排回旧顺序也要保留。
                    if (key == "commute" && raw.optInt("defaultsVersion", 1) < 2 && saved == oldCommute) fallback else saved
                }).normalize()
        }
    }
}

/** 只写本机 noBackup 目录。快照与主文件各自原子替换，提交成功前不通知页面。 */
internal class NavigationStore private constructor(dir: File) {
    private val current = AtomicFile(File(dir, "navigation.json"))
    private val previous = AtomicFile(File(dir, "navigation.previous.json"))
    private val last = AtomicFile(File(dir, "navigation.last.json"))
    val recovery = MutableStateFlow(false)
    private var future = false
    private fun read(): NavigationLayout {
        future = false
        recovery.value = false
        for (file in listOf(current, previous)) {
            if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) continue
            try {
                val value = NavigationLayout.decode(file.readFully().decodeToString())
                recovery.value = file === previous
                return value
            } catch (_: NavigationLayout.Newer) { future = true; recovery.value = true; break }
            catch (_: Exception) { recovery.value = true }
        }
        return NavigationLayout()
    }
    private val data = MutableStateFlow(read())
    val state = data.asStateFlow()
    private var page: String? = null
    private val lastPages = runCatching { JSONObject(last.readFully().decodeToString()) }.getOrDefault(JSONObject())
    fun landing(online: Boolean): String {
        val layout = state.value
        val target = page ?: layout.scene.musicLanding.takeUnless { it == "last" } ?: lastPages.optString(layout.activeScene, "online")
        return if (!online && target == "online") "local" else target
    }
    fun rememberPage(scene: String, id: String) {
        if (scene != data.value.activeScene || page == id || id !in Destinations.landing) return
        page = id
        runCatching { write(last, lastPages.put(scene, id).toString()) }
    }
    private fun write(file: AtomicFile, json: String) {
        val stream = file.startWrite()
        try { stream.write(json.toByteArray()); file.finishWrite(stream) }
        catch (e: Exception) { file.failWrite(stream); throw e }
        check(file.readFully().decodeToString() == json)
    }
    fun reload() { data.value = read(); page = null }
    private val removals = Channel<List<String>>(Channel.BUFFERED)
    val removedFromScenes = removals.receiveAsFlow()

    @Synchronized fun removed(ids: Set<String>) {
        val layout = state.value
        val next = layout.copy(scenes = layout.scenes.mapValues { (_, scene) ->
            scene.copy(items = scene.items - ids).repair(layout.disabled)
        })
        if (next == layout) return
        if (commit(next)) removals.trySend(Destinations.scenes.filter { next.scenes[it] != layout.scenes[it] })
        else recovery.value = true
    }
    @Synchronized fun commit(draft: NavigationLayout, reset: Boolean = false): Boolean {
        val before = data.value
        if ((future && !reset) || before.revision != draft.revision || before.revision >= Long.MAX_VALUE - 1) return false
        val next = (if (reset) NavigationLayout(disabled = before.disabled) else draft).normalize().copy(revision = before.revision + 1)
        return try {
            write(previous, before.encode())
            write(current, next.encode())
            if (before.activeScene != next.activeScene || before.scene.musicLanding != next.scene.musicLanding) page = null
            recovery.value = false
            future = false
            data.value = next
            true
        } catch (_: Exception) { false }
    }
    companion object {
        private var shared: NavigationStore? = null
        @Synchronized fun get(context: Context) = shared ?: NavigationStore(context.applicationContext.noBackupFilesDir).also { shared = it }
    }
}
