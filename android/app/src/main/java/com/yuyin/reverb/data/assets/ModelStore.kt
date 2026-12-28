package com.yuyin.reverb.data.assets

import android.content.Context
import com.yuyin.reverb.data.local.SettingsStore
import com.yuyin.reverb.util.CellularGate
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.job
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest

/**
 * 按需资源(目前只有语音模型)的**下载、校验、删除**。1.1.2 新建,设计口径见
 * `docs/ON-DEMAND-ASSETS.md`。
 *
 * 为什么要有这么一层,而不是在 `SenseVoiceEngine` 里顺手 curl 一下:
 * 1. **包从 258 MB 掉到 30 MB** 的前提是模型不在包里 —— 那"怎么把它弄到本地"就从
 *    "拷 assets"变成了一条真正的网络路径,要有续传、校验、重试、闸门、进度;
 * 2. 这些东西**每一端都要有**(鸿蒙同口径另写一份),而且将来翻译模型也挂同一个下载器,
 *    写两遍必然漂移(本仓库反复踩过"判据抄第二份时漏调用点",见 `CellularGate` 的注释)。
 *
 * 三条容易写错、这里刻意固定的口径:
 * - **落点是 `filesDir/sensevoice/`,与 1.1.1 从 assets 拷贝的目标路径完全一致。**
 *   老用户升级后文件已经在那儿,判定顺序是"先认文件、再补 sha",零下载。
 * - **`.part` 保留**:下载中杀进程/断网,下次接着下,不从 0 开始(228 MB 重下是分钟级)。
 * - **校验失败就删掉重来**,不在坏数据上续传 —— 半截文件续上去只会得到一个 sha 永远不对的死循环。
 *
 * 不做两件事(与文档一致):
 * - **不自动重下**:一个文件 3 次(1s / 3s / 8s 退避)之后如实报错。反复在后台拉 228 MB 是流量事故。
 * - **不在启动时预下载**:默认什么都不问,用户点「生成转录」或「语音搜索」时才下。
 */
class ModelStore(
    context: Context,
    private val http: OkHttpClient,
    private val settings: SettingsStore?,
    private val model: ModelCatalog.Model = ModelCatalog.asr
) {

    /** `ensure()` 的三种结局。引擎据此决定报哪个 `Stage`,不在这里编 UI 文案。 */
    enum class Ensure {
        /** 文件齐、sha 对得上,可以用 */
        Ready,
        /** 要下模型,但被计费链路拦下了(见 [CellularGate])。**不是失败**,是"改个开关就能用" */
        NeedUnmetered,
        /** 下载/校验失败(网络、镜像、磁盘)。已按 3 次退避重试过 */
        Failed
    }

    /**
     * 设置页那一行要显示的状态。**不放进 `TranscriptStore`**:它描述的是"这台机器上有没有
     * 模型",与"哪一集在转写"无关,生命周期也不一样(前者跨集常驻)。
     */
    sealed interface Status {
        /** 本机没有模型(没下过,或被用户删了) */
        data object Absent : Status
        data class Downloading(val done: Long, val total: Long) : Status
        data object Ready : Status
        data class Failed(val reason: String) : Status
    }

    private val appCtx = context.applicationContext

    /** 落点目录(`<filesDir>/sensevoice/`)。**与 1.1.1 从 assets 拷贝的目标路径一致** */
    val dir: File = File(appCtx.filesDir, model.dirName)
    private val marker = File(dir, MARKER_FILE)

    private val _status = MutableStateFlow<Status>(Status.Absent)
    val status: StateFlow<Status> = _status.asStateFlow()

    init {
        // 构造时只做一次**廉价**判定(看文件在不在 + 大小),不算 sha —— 那是 228 MB 的读盘,
        // 而设置页/引擎都会自己调一次 `refresh()`。
        _status.value = if (sizesMatch()) Status.Ready else Status.Absent
    }

    // ── 对外 ──

    /**
     * 重新算一次状态。设置页打开时调;引擎在动手前也会调。
     * 走 `Dispatchers.IO`,因为可能要算 sha(只在标记缺失/文件变动时)。
     */
    suspend fun refresh() {
        withContext(Dispatchers.IO) {
            /**
             * 这里**故意只认大小、不读 228 MB 算 sha** —— 设置页打开就要出数,
             * 而"这份文件到底是不是好的"由真正要用它的 `ensure()` 负责(那时多花 1~2 s 无所谓)。
             * 拿大小当"在不在"的判据对设置页足够:它显示的是"已下载 228 MB / 未下载",
             * 而不是"校验通过"。
             */
            val previous = _status.value
            if (previous is Status.Downloading) return@withContext
            val next = if (sizesMatch()) Status.Ready else previous as? Status.Failed ?: Status.Absent
            _status.compareAndSet(previous, next)
        }
    }

    /** 文件是否**看起来**齐(只看大小)。引擎用它决定要不要先报"下载"阶段。 */
    fun sizesMatch(): Boolean = model.files.all { f ->
        val file = File(dir, f.name)
        file.exists() && file.length() == f.bytes
    }

    /** 缓存未命中后，在告知下载量之前只验本地文件，绝不联网。 */
    suspend fun availableOffline(): Boolean = withContext(Dispatchers.IO) {
        GATE.withLock { verified(allowHash = true) }
    }

    fun totalBytes(): Long = model.totalBytes

    /** 任意模型文件路径。调用前应确认 `ensure()` 返回了 [Ensure.Ready]。 */
    fun file(name: String): File = File(dir, name)

    /** ASR 模型文件路径（旧调用点保持原样）。 */
    fun modelFile(): File = file("model.int8.onnx")

    /** ASR 词表路径。 */
    fun tokensFile(): File = file("tokens.txt")

    /**
     * 保证模型就绪。**挂起直到做完或被取消**;取消时 `.part` 保留,下次接着下。
     *
     * @param onProgress `(已下载, 总字节)`。每 200 ms 或每 4 MB 一次,不逐块刷 UI。
     *   调用方可以直接把它转成 `AsrEngine.Stage.DownloadingModel`。
     */
    suspend fun ensure(onProgress: (Long, Long) -> Unit = { _, _ -> }): Ensure =
        withContext(Dispatchers.IO) {
            GATE.withLock {
                // 1) 快路径:标记与文件都对得上 → 零读盘
                if (verified(allowHash = false)) {
                    _status.value = Status.Ready
                    return@withLock Ensure.Ready
                }
                // 2) 文件在、大小对,但没验过(老用户升级后的第一次)→ 补一次 sha,不下载
                if (verified(allowHash = true)) {
                    _status.value = Status.Ready
                    return@withLock Ensure.Ready
                }
                // 3) 真要下:先过计费闸门。被拦就如实说,不静默降级
                if (CellularGate.blocked(settings, appCtx)) {
                    Logger.w(TAG, "模型下载被计费链路拦下")
                    _status.value = Status.Failed(REASON_UNMETERED)
                    return@withLock Ensure.NeedUnmetered
                }
                try {
                    downloadAll(onProgress)
                } finally {
                    // 从设置页返回会取消页面协程，保留断点，解除进度态。
                    if (_status.value is Status.Downloading) _status.value = Status.Absent
                }
            }
        }

    /** 已占用字节(设置页那一行显示用)。 */
    fun usageBytes(): Long =
        runCatching { dir.listFiles()?.sumOf { it.length() } ?: 0L }.getOrDefault(0L)

    /**
     * 删掉模型。**只删模型文件,不动已生成的逐字稿缓存** —— 稿子是用户等了几分钟的结果,
     * 而模型下次转写再下就行。
     */
    fun delete() {
        runCatching { dir.listFiles()?.forEach { it.delete() } }
        _status.value = Status.Absent
        Logger.i(TAG, "模型已删除")
    }

    // ── 校验 ──

    /**
     * 全部文件就绪?
     *
     * @param allowHash 允许算 sha。`false` 时只认**标记文件里记着的那一份**(大小 + mtime + sha 都对上),
     *   一次读盘都不用 —— 这是识别前的快路径。`true` 才真的算一遍(228 MB 约 1~2 s)。
     */
    private fun verified(allowHash: Boolean): Boolean {
        val known = readMarker()
        // 只有"确实算了 sha"或"标记缺失"时才重写标记 —— 每次进识别都写一遍小文件没意义
        var needWrite = known == null
        for (f in model.files) {
            val file = File(dir, f.name)
            if (!file.exists() || file.length() != f.bytes) return false
            val rec = known?.optJSONObject(f.name)
            val trusted = rec != null &&
                rec.optLong("bytes") == f.bytes &&
                rec.optLong("mtime") == file.lastModified() &&
                rec.optString("sha256") == f.sha256
            if (trusted) continue
            if (!allowHash) return false
            if (sha256(file) != f.sha256) {
                Logger.w(TAG, "${f.name} 的 sha256 不符,删掉重下")
                runCatching { file.delete() }
                return false
            }
            needWrite = true
        }
        if (needWrite) writeMarker()
        return true
    }

    /**
     * 标记文件。**它是"这份文件已经按 sha 验过"的凭据,不是模型的一部分** ——
     * 有它就能跳过每次 1~2 s 的整份读盘,没了也只是重算一次。
     *
     * 记 `mtime` 是为了让"文件被换过但大小相同"也能被发现(手动替换、备份恢复)。
     */
    private fun readMarker(): JSONObject? = try {
        if (marker.exists()) JSONObject(marker.readText()) else null
    } catch (e: Exception) {
        null
    }

    private fun writeMarker() {
        try {
            val o = JSONObject().put("id", model.id).put("version", model.version)
            for (f in model.files) {
                val file = File(dir, f.name)
                o.put(
                    f.name,
                    JSONObject()
                        .put("bytes", f.bytes)
                        .put("mtime", file.lastModified())
                        .put("sha256", f.sha256)
                )
            }
            marker.writeText(o.toString())
        } catch (e: Exception) {
            Logger.w(TAG, "标记写失败(只影响下次要重算 sha):${e.message}")
        }
    }

    // ── 下载 ──

    private suspend fun downloadAll(onProgress: (Long, Long) -> Unit): Ensure {
        val total = model.totalBytes
        _status.value = Status.Downloading(0, total)
        var base = 0L
        for (f in model.files) {
            val file = File(dir, f.name)
            // 已经对的那一份不重下(多文件时只补缺的那个)
            if (file.exists() && file.length() == f.bytes && sha256(file) == f.sha256) {
                base += f.bytes
                continue
            }
            val ok = fetchWithRetry(f, file) { got ->
                val done = base + got
                _status.value = Status.Downloading(done, total)
                onProgress(done, total)
            }
            if (!ok) {
                _status.value = Status.Failed(REASON_NETWORK)
                return Ensure.Failed
            }
            base += f.bytes
            _status.value = Status.Downloading(base, total)
            onProgress(base, total)
        }
        writeMarker()
        _status.value = Status.Ready
        Logger.i(TAG, "模型就绪 ${total / 1024 / 1024} MB")
        return Ensure.Ready
    }

    /**
     * 一个文件,最多 3 次;每次失败后 1s / 3s / 8s 再试,**换下一个源也算一次尝试**
     * (主路镜像挂了就自动落到 GitHub)。
     */
    private suspend fun fetchWithRetry(
        f: ModelCatalog.AssetFile,
        dest: File,
        onProgress: (Long) -> Unit
    ): Boolean {
        val part = File(dest.parentFile, dest.name + PART_SUFFIX)
        for (attempt in 0 until MAX_ATTEMPTS) {
            val source = model.sources[attempt % model.sources.size]
            val url = model.url(source, f)
            try {
                if (fetchOnce(url, f, part, onProgress)) {
                    // 大小 + sha 全对才转正。`rename` 失败(跨分区/权限)退化成拷贝
                    if (part.length() == f.bytes && sha256(part) == f.sha256) {
                        if (dest.exists()) dest.delete()
                        if (!part.renameTo(dest)) {
                            part.copyTo(dest, overwrite = true)
                            part.delete()
                        }
                        return true
                    }
                    Logger.w(TAG, "${f.name} 校验未过(第 ${attempt + 1} 次)url=$url")
                } else {
                    Logger.w(TAG, "${f.name} 下载未完成(第 ${attempt + 1} 次)url=$url")
                }
            } catch (e: CancellationException) {
                // 用户取消/切集:`.part` 留着,下次接着下
                throw e
            } catch (e: Exception) {
                Logger.w(TAG, "${f.name} 第 ${attempt + 1} 次异常:${e.message}")
            }
            // 校验失败说明这份 .part 不可信 —— 删掉重来,不在坏数据上续传
            runCatching { part.delete() }
            if (attempt < MAX_ATTEMPTS - 1) delay(BACKOFF[attempt])
        }
        return false
    }

    /**
     * 单次 HTTP。支持 `Range` 续传:
     * - 服务端回 **206** → 追加写 `.part`;
     * - 回 **200**(不支持 Range)→ 从头写;
     * - 回 **416**(`.part` 比远端还长)→ 删掉,下次从 0 开始。
     */
    private suspend fun fetchOnce(
        url: String,
        f: ModelCatalog.AssetFile,
        part: File,
        onProgress: (Long) -> Unit
    ): Boolean {
        part.parentFile?.mkdirs()
        var have = if (part.exists()) part.length() else 0L
        if (have > f.bytes) {
            runCatching { part.delete() }
            have = 0L
        }

        val builder = Request.Builder().url(url).header("User-Agent", USER_AGENT)
        if (have > 0) builder.header("Range", "bytes=$have-")
        val call = http.newCall(builder.build())

        // 协程取消要真的把连接掐掉,否则 blocking 的 `execute()` 会一直读到超时
        val ctx = currentCoroutineContext()
        val onCancel = ctx.job.invokeOnCompletion { call.cancel() }
        try {
            call.execute().use { resp ->
                if (resp.code == 416) {
                    Logger.w(TAG, "${f.name} 服务端拒绝续传(416),删掉 .part 重来")
                    runCatching { part.delete() }
                    return false
                }
                if (!resp.isSuccessful) {
                    Logger.w(TAG, "${f.name} HTTP ${resp.code}")
                    return false
                }
                val body = resp.body ?: return false
                val append = resp.code == 206 && have > 0
                var done = if (append) have else 0L
                var lastEmit = 0L
                var lastMark = done

                FileOutputStream(part, append).use { out ->
                    body.byteStream().use { input ->
                        val buf = ByteArray(1 shl 16)
                        while (true) {
                            ctx.ensureActive()
                            val n = input.read(buf)
                            if (n < 0) break
                            out.write(buf, 0, n)
                            done += n
                            val now = System.currentTimeMillis()
                            // 每 200 ms 或每 4 MB 一次 —— 逐块回调会让设置页每秒重组几十次
                            if (now - lastEmit >= PROGRESS_MS || done - lastMark >= PROGRESS_BYTES) {
                                lastEmit = now
                                lastMark = done
                                onProgress(done)
                            }
                        }
                    }
                    out.flush()
                }
                onProgress(done)
                return true
            }
        } finally {
            onCancel.dispose()
        }
    }

    private fun sha256(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(1 shl 16)
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it.toInt() and 0xFF) }
    }

    companion object {
        private const val TAG = "ModelStore"
        private const val MARKER_FILE = ".verified.json"
        private const val PART_SUFFIX = ".part"
        private const val USER_AGENT = "Reverb/1.1 (Android podcast client)"

        /** 3 次尝试,两次退避。文档写的是 1s / 3s / 8s —— 8s 那次之后不再等 */
        private const val MAX_ATTEMPTS = 3
        private val BACKOFF = longArrayOf(1_000L, 3_000L)

        private const val PROGRESS_MS = 200L
        private const val PROGRESS_BYTES = 4L * 1024 * 1024

        /**
         * 全局互斥。**同一时刻只下一个文件、只下一个模型** ——
         * 转写与语音搜索可能同时触发下载,不加锁就是两路各拉 228 MB。
         * 放 companion 是因为进程内只有一个 `ModelStore` 实例,但"只有一个"这件事
         * 不该由调用方保证。
         */
        private val GATE = Mutex()

        const val REASON_UNMETERED = "unmetered"
        const val REASON_NETWORK = "network"
    }
}
