package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.TranscribedSegment
import com.yuyin.reverb.playback.translate.TranslationDirection
import com.yuyin.reverb.playback.translate.TranslationEngine
import com.yuyin.reverb.playback.translate.TranscriptTranslation
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * 逐字稿翻译的状态机与缓存（Android / 鸿蒙同口径；Apple 端对应 `TranscriptTranslator`）。
 *
 * 语义与 Apple 端一致：
 *  - 方向由正文判定（中→英、英→中），不跟界面语言；
 *  - 40 句一批，进度可见；
 *  - 译文按「集 × 源语言 × 目标语言」缓存，与逐字稿同目录（`transcripts/`）；
 *  - 缓存失效 = 版本 + 归属 id + 正文 SHA-256 摘要三重判据；
 *  - 换集 / 重转时 `reset()` 作废在途任务与旧译文。
 */
class TranslationStore(context: Context) {

    sealed interface State {
        data object Idle : State
        data object Preparing : State
        data class NeedsModel(val direction: TranslationDirection) : State
        data class DownloadingModel(val done: Long, val total: Long) : State
        data object LoadingModel : State
        data class Translating(val done: Int, val total: Int) : State
        data object Done : State
        data class Failed(val message: String) : State
        data object Unsupported : State
        data object NeedUnmetered : State
    }

    private val dir = File(context.filesDir, "transcripts").apply { mkdirs() }
    private val scope = CoroutineScope(SupervisorJob())
    private val tag = "Translate"

    private val _state = MutableStateFlow<State>(State.Idle)
    val state: StateFlow<State> = _state.asStateFlow()

    /** 与 `segments` 逐条对齐；空串表示这一句没有译文（原文为空）。 */
    private val _lines = MutableStateFlow<List<String>>(emptyList())
    val lines: StateFlow<List<String>> = _lines.asStateFlow()

    private val _showsTranslation = MutableStateFlow(false)
    val showsTranslation: StateFlow<Boolean> = _showsTranslation.asStateFlow()

    private val _sourceLanguage = MutableStateFlow<String?>(null)
    val sourceLanguage: StateFlow<String?> = _sourceLanguage.asStateFlow()
    private val _targetLanguage = MutableStateFlow<String?>(null)
    val targetLanguage: StateFlow<String?> = _targetLanguage.asStateFlow()

    private var generation = 0
    private var job: Job? = null
    private var episodeId = ""
    private var digest = ""
    private var transcriptKey = ""

    /**
     * 切集 / 重转时作废在途任务与当前译文（不删磁盘缓存）。
     * 界面在换集与稿子内容变化时调；同一集的同一份稿重复调是无害的。
     */
    fun sync(episodeId: String, segments: List<TranscribedSegment>) {
        val key = "${segments.size}:${segments.firstOrNull()?.startMs ?: -1}:${segments.lastOrNull()?.startMs ?: -1}"
        if (episodeId == this.episodeId && key == transcriptKey) return
        val wasActive = job?.isActive == true
        val sameEpisode = episodeId == this.episodeId
        // 同一集正在翻译、稿子只是流式追加（转写还没结束）时不打断；只有换集或稿子换了一份才作废
        if (sameEpisode && wasActive && segments.size >= (this.lines.value.size) && this.transcriptKey.isNotEmpty()) {
            transcriptKey = key
            return
        }
        reset()
        this.episodeId = episodeId
        transcriptKey = key
    }

    suspend fun stopForCleanup() {
        val writing = job
        reset()
        writing?.join()
    }

    fun reset() {
        generation++
        job?.cancel()
        job = null
        _state.value = State.Idle
        _lines.value = emptyList()
        _showsTranslation.value = false
        _sourceLanguage.value = null
        _targetLanguage.value = null
        episodeId = ""
        digest = ""
        transcriptKey = ""
    }

    fun toggleVisible() {
        if (_lines.value.isEmpty()) return
        _showsTranslation.value = !_showsTranslation.value
    }

    /**
     * 用户点「翻译」：判定语言 → 命中缓存就秒显 → 否则启动后台任务。
     */
    fun begin(
        episode: Episode,
        segments: List<TranscribedSegment>,
        engine: TranslationEngine?,
        canTranslate: suspend (TranslationDirection) -> Boolean
    ) {
        if (segments.isEmpty()) return
        if (job?.isActive == true) return
        generation++
        val gen = generation
        episodeId = episode.id
        _lines.value = emptyList()
        _showsTranslation.value = false

        val source = TranscriptTranslation.sourceLanguage(segments)
        val target = source?.let { TranscriptTranslation.targetFor(it) }
        val direction = if (source != null && target != null) TranslationDirection.forLanguages(source, target) else null
        if (source == null || target == null || direction == null) {
            _sourceLanguage.value = null
            _targetLanguage.value = null
            _state.value = State.Unsupported
            Logger.i(tag, "源语言不在中英范围内,不提供翻译 id=${episode.id}")
            return
        }
        if (engine == null) {
            _state.value = State.Failed("")
            return
        }
        _sourceLanguage.value = source
        _targetLanguage.value = target
        digest = TranscriptTranslation.digest(segments, target)
        _state.value = State.Preparing

        job = scope.launch {
            // 缓存命中走 IO；命中就秒显
            val cached = withContext(Dispatchers.IO) { loadCache(episode.id, source, target, digest) }
            if (gen != generation) return@launch
            if (cached != null) {
                _lines.value = cached
                _state.value = State.Done
                _showsTranslation.value = true
                Logger.i(tag, "命中译文缓存 ${cached.size} 句 id=${episode.id}")
                return@launch
            }
            if (!canTranslate(direction)) {
                if (gen == generation) _state.value = State.NeedsModel(direction)
                return@launch
            }
            if (gen != generation) return@launch
            runTranslate(gen, episode.id, segments, source, target, direction, engine)
        }
    }

    private suspend fun runTranslate(
        gen: Int,
        id: String,
        segments: List<TranscribedSegment>,
        source: String,
        target: String,
        direction: TranslationDirection,
        engine: TranslationEngine
    ) {
        val total = segments.size
        val out = MutableList(total) { "" }
        var i = 0
        _state.value = State.Translating(0, total)
        while (i < total) {
            if (!scope.coroutineContext.isActive || gen != generation) return
            val end = minOf(i + BATCH_SIZE, total)
            for (idx in i until end) {
                if (gen != generation) return
                val text = segments[idx].text.trim()
                if (text.isEmpty()) continue
                var blocked = false
                val outcome = engine.translate(text, direction) { stage ->
                    if (gen != generation) return@translate
                    when (stage) {
                        is TranslationEngine.Stage.DownloadingModel ->
                            _state.value = State.DownloadingModel(stage.done, stage.total)
                        TranslationEngine.Stage.LoadingModel ->
                            _state.value = State.LoadingModel
                        TranslationEngine.Stage.NeedUnmetered -> {
                            blocked = true
                            _state.value = State.NeedUnmetered
                        }
                    }
                }
                if (gen != generation) return
                when (outcome) {
                    is TranslationEngine.Outcome.Ok -> out[idx] = outcome.text
                    TranslationEngine.Outcome.NeedUnmetered -> {
                        _state.value = State.NeedUnmetered
                        return
                    }
                    TranslationEngine.Outcome.Failed -> {
                        if (!blocked) {
                            _state.value = State.Failed("")
                            Logger.w(tag, "第 $idx 句翻译失败 id=$id")
                        }
                        return
                    }
                }
            }
            if (gen != generation) return
            _lines.value = out.toList()
            _state.value = State.Translating(end, total)
            i = end
        }
        _state.value = State.Done
        _showsTranslation.value = true
        withContext(Dispatchers.IO) { saveCache(id, source, target, digest, out) }
        Logger.i(tag, "翻译完成 ${out.size} 句 id=$id")
    }

    // ── 缓存 ──

    private fun cacheFile(episodeId: String, source: String, target: String) =
        File(dir, TranscriptTranslation.cacheFileName(episodeId, source, target))

    private fun loadCache(episodeId: String, source: String, target: String, expectDigest: String): List<String>? {
        val f = cacheFile(episodeId, source, target)
        if (!f.exists()) return null
        return try {
            val root = JSONObject(f.readText())
            if (root.optInt("version") != TranscriptTranslation.CACHE_VERSION) return null
            if (root.optString("episodeId") != episodeId) return null
            if (root.optString("source") != source || root.optString("target") != target) return null
            if (root.optString("digest") != expectDigest) return null
            val arr = root.optJSONArray("lines") ?: return null
            val out = ArrayList<String>(arr.length())
            for (i in 0 until arr.length()) out.add(arr.optString(i))
            out
        } catch (e: Exception) {
            Logger.w(tag, "译文缓存读坏了,当作没有:${e.message}")
            null
        }
    }

    private fun saveCache(episodeId: String, source: String, target: String, digest: String, lines: List<String>) {
        try {
            val arr = JSONArray()
            for (line in lines) arr.put(line)
            JsonWriter.writeAtomically(
                cacheFile(episodeId, source, target),
                JSONObject()
                    .put("version", TranscriptTranslation.CACHE_VERSION)
                    .put("episodeId", episodeId)
                    .put("source", source)
                    .put("target", target)
                    .put("digest", digest)
                    .put("lines", arr)
                    .toString()
            )
        } catch (e: Exception) {
            Logger.w(tag, "译文缓存写失败:${e.message}")
        }
    }

    companion object {
        private const val BATCH_SIZE = 40
    }
}
