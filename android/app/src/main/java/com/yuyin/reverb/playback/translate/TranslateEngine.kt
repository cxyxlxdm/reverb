package com.yuyin.reverb.playback.translate

import android.content.Context
import com.yuyin.reverb.data.assets.ModelCatalog
import com.yuyin.reverb.data.assets.ModelStore
import com.yuyin.reverb.data.local.SettingsStore
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient

/** 中英互译的两个方向。模型路径/文件名与 [ModelCatalog] 一一对应。 */
enum class TranslationDirection(
    val source: String,
    val target: String,
    val prefix: String,
    val model: ModelCatalog.Model
) {
    EN_ZH(
        source = TranscriptTranslation.EN,
        target = TranscriptTranslation.ZH_HANS,
        prefix = ">>cmn_Hans<<",
        model = ModelCatalog.translateEnZh
    ),
    ZH_EN(
        source = TranscriptTranslation.ZH_HANS,
        target = TranscriptTranslation.EN,
        prefix = "",
        model = ModelCatalog.translateZhEn
    );

    companion object {
        fun forLanguages(source: String, target: String): TranslationDirection? = when {
            source == TranscriptTranslation.EN && target.startsWith("zh") -> EN_ZH
            source.startsWith("zh") && target == TranscriptTranslation.EN -> ZH_EN
            else -> null
        }
    }
}

/**
 * 端侧翻译引擎。实现是 `OpusMtEngine`（ONNX Runtime + Opus-MT 模型），
 * 模型由 [ModelStore] 按需下载，与 ASR 共用同一套下载器（续传/校验/蜂窝闸门）。
 */
interface TranslationEngine {

    sealed interface Stage {
        data class DownloadingModel(val done: Long, val total: Long) : Stage
        data object LoadingModel : Stage
        data object NeedUnmetered : Stage
    }

    sealed interface Outcome {
        data class Ok(val text: String) : Outcome
        data object NeedUnmetered : Outcome
        data object Failed : Outcome
    }

    /** 翻译一句。挂起直到完成；取消由协程取消传播。 */
    suspend fun translate(
        text: String,
        direction: TranslationDirection,
        onStage: (Stage) -> Unit
    ): Outcome

    fun close()
}

/**
 * Opus-MT 的 Android 实现。
 *
 * 两件事分开：**模型就绪**走 [ModelStore]（网络、校验、闸门），**推理**走
 * `libreverb_translate.so`（JNI，C++ 核心与鸿蒙共用）。同一时刻只常驻一个方向的
 * 模型句柄 —— 每方向 int8 权重约 246 MB，同时加载两台手机扛不住；切方向时先关旧的。
 */
class OpusMtEngine(
    context: Context,
    http: OkHttpClient,
    settings: SettingsStore
) : TranslationEngine {

    private val appCtx = context.applicationContext
    private val stores: Map<TranslationDirection, ModelStore> = TranslationDirection.values().associateWith {
        ModelStore(appCtx, http, settings, it.model)
    }

    /** 设置页与下载进度读的是这一份 ModelStore 的状态（同一实例，不另建）。 */
    fun store(direction: TranslationDirection): ModelStore = stores.getValue(direction)

    private val mutex = Mutex()
    private var active: TranslationDirection? = null
    private var handle: Long = 0L
    private var nativeUnavailable = false

    override suspend fun translate(
        text: String,
        direction: TranslationDirection,
        onStage: (TranslationEngine.Stage) -> Unit
    ): TranslationEngine.Outcome = withContext(Dispatchers.Default) {
        val store = stores.getValue(direction)
        if (store.sizesMatch()) onStage(TranslationEngine.Stage.LoadingModel)
        val ensure = store.ensure { done, total ->
            onStage(TranslationEngine.Stage.DownloadingModel(done, total))
        }
        when (ensure) {
            ModelStore.Ensure.Ready -> Unit
            ModelStore.Ensure.NeedUnmetered -> return@withContext TranslationEngine.Outcome.NeedUnmetered
            ModelStore.Ensure.Failed -> {
                Logger.w(TAG, "翻译模型下载失败 direction=${direction.name}")
                return@withContext TranslationEngine.Outcome.Failed
            }
        }
        mutex.withLock {
            if (!ensureNative(direction, store)) return@withLock TranslationEngine.Outcome.Failed
            val maxTokens = (text.length * 2 + 16).coerceIn(32, 256)
            val out = try {
                TranslateNative.nativeTranslate(handle, text, maxTokens)
            } catch (e: Throwable) {
                Logger.e(TAG, "native translate failed", e)
                null
            }
            if (out.isNullOrBlank()) {
                Logger.w(TAG, "翻译失败: ${runCatching { TranslateNative.nativeLastError() }.getOrDefault("")}")
                TranslationEngine.Outcome.Failed
            } else {
                TranslationEngine.Outcome.Ok(out.trim())
            }
        }
    }

    private fun ensureNative(direction: TranslationDirection, store: ModelStore): Boolean {
        if (nativeUnavailable) return false
        if (active == direction && handle != 0L) return true
        if (handle != 0L) {
            runCatching { TranslateNative.nativeClose(handle) }
            handle = 0L
            active = null
        }
        return try {
            val h = TranslateNative.nativeOpen(
                store.file(encoderFile(direction)).absolutePath,
                store.file(decoderFile(direction)).absolutePath,
                store.file(tokenizerFile(direction)).absolutePath,
                direction.prefix,
                THREADS
            )
            if (h == 0L) {
                Logger.e(TAG, "翻译引擎加载失败: ${TranslateNative.nativeLastError()}", null)
                false
            } else {
                handle = h
                active = direction
                Logger.i(TAG, "翻译模型已加载 direction=${direction.name}")
                true
            }
        } catch (e: Throwable) {
            // 最常见的失败是 .so 没打进包（漏跑 tools/build-translate.sh）
            nativeUnavailable = true
            Logger.e(TAG, "libreverb_translate 不可用", e)
            false
        }
    }

    override fun close() {
        if (handle != 0L) {
            runCatching { TranslateNative.nativeClose(handle) }
            handle = 0L
            active = null
        }
    }

    companion object {
        private const val TAG = "Translate"
        private const val THREADS = 4
        /**
         * 模型目录里的文件名带方向前缀（GitHub Release 资产名扁平），这里按方向拼出来。
         * 与 `ModelCatalog.translateEnZh / translateZhEn` 的 `files` 一一对应。
         */
        fun encoderFile(direction: TranslationDirection) = when (direction) {
            TranslationDirection.EN_ZH -> "en-zh-encoder.int8.onnx"
            TranslationDirection.ZH_EN -> "zh-en-encoder.int8.onnx"
        }
        fun decoderFile(direction: TranslationDirection) = when (direction) {
            TranslationDirection.EN_ZH -> "en-zh-decoder.int8.onnx"
            TranslationDirection.ZH_EN -> "zh-en-decoder.int8.onnx"
        }
        fun tokenizerFile(direction: TranslationDirection) = when (direction) {
            TranslationDirection.EN_ZH -> "en-zh-tokenizer.json"
            TranslationDirection.ZH_EN -> "zh-en-tokenizer.json"
        }
    }
}

/** JNI 入口。只做字符串/句柄转换，推理在共享 C++ 核心里。 */
internal object TranslateNative {
    @JvmStatic external fun nativeOpen(
        encoder: String,
        decoder: String,
        tokenizer: String,
        prefix: String,
        threads: Int
    ): Long

    @JvmStatic external fun nativeTranslate(handle: Long, text: String, maxTokens: Int): String?

    @JvmStatic external fun nativeClose(handle: Long)

    @JvmStatic external fun nativeLastError(): String

    init {
        System.loadLibrary("reverb_translate")
    }
}
