package com.yuyin.reverb.data.local

import android.content.Context
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.data.remote.PodcastRepository
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.withContext
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import java.io.File
import com.yuyin.reverb.util.PublicationDate

/**
 * 「追更」收件箱:合并**所有订阅的全部单集**,按发布时间倒序,持久化到 inbox.json。
 * 打开即用缓存秒显,再后台刷新替换。零后端,直接抓各订阅的 RSS。
 *
 * **内存侧不截断,落盘侧有界**(见 [persist] 那条分工的理由)。
 * 2026-10-10 之前这里是「每源只留最新 12 集 / 全局 100 条」,于是这一页只显示
 * 每个频道的头几集 —— 与"追更 = 管理我订阅的全部内容"的定位不符,用户反馈的正是这个。
 * 顺带一句省不掉的钱:`repo.feed()` 本来就整份下载并解析全量 RSS(`RssParser` 没有条目上限),
 * 那两道截断从来只限制"留下多少条",不省网络也不省解析。实测 20 个订阅源共 7,464 集
 * (中位数 ~200,最大 2,828),所以真正要重新算的是**排序成本**与**落盘体量**,不是流量。
 */
class InboxStore(context: Context) {
    private val file = File(context.filesDir, "inbox.json")
    private val refreshLock = Mutex()
    private val prefs = context.getSharedPreferences("inbox_refresh", Context.MODE_PRIVATE)
    private val _status = MutableStateFlow(InboxRefresh(lastSuccess = prefs.getLong("last_success", 0L)))
    val status: StateFlow<InboxRefresh> = _status
    @Volatile private var completed = 0L
    private var lastFeeds = emptySet<String>()
    private val persistMax = 300 // 落盘只留最新 300 条(内存留全量),理由见 persist
    private val parallelism = 8 // 有限并发,兼顾速度与连接数
    private val perFeedTimeoutMs = 8_000L // 单个 feed 超时:避免一个慢源拖垮整体刷新

    private val _episodes = MutableStateFlow(load())
    val episodes: StateFlow<List<Episode>> = _episodes

    /** 发现和追更共用一轮刷新。订阅变更时等前一轮结束，再按新清单替换，防止旧请求回填。 */
    suspend fun refresh(subs: List<Podcast>, repo: PodcastRepository, retryOnly: Boolean = false) {
        val start = completed
        val subscribed = subs.mapTo(linkedSetOf()) { it.feedUrl }
        refreshLock.withLock {
            if (completed != start && lastFeeds == subscribed) return
            val before = _status.value
            val targets = before.targets(subscribed, retryOnly)
            if (retryOnly && (subscribed != lastFeeds || targets.isEmpty())) return
            _status.value = before.copy(running = true)
            val cached = _episodes.value
            try {
                val results = LinkedHashMap<String, List<Episode>?>()
                val gate = Semaphore(parallelism)
                val keys = HashMap<String, Long>()
                fun sorted(): List<Episode> {
                    val merged = mergeInbox(cached, subscribed, results)
                    for (ep in merged) keys.getOrPut(ep.id) { parsePubMillis(ep.pubDate) }
                    return sortedStable(merged, keys)
                }
                withContext(Dispatchers.IO) {
                    for (url in targets) launch {
                        gate.withPermit {
                            val fetched = try {
                                withTimeoutOrNull(perFeedTimeoutMs) { repo.feed(url)?.episodes }
                            } catch (cancelled: CancellationException) {
                                throw cancelled
                            } catch (_: Exception) {
                                null
                            }
                            synchronized(results) {
                                results[url] = fetched
                                if (cached.isEmpty() && !fetched.isNullOrEmpty()) _episodes.value = sorted()
                            }
                        }
                    }
                }
                val latest = withContext(Dispatchers.Default) { sorted() }
                val next = if (subscribed.isEmpty()) InboxRefresh()
                    else before.finish(subscribed, results, System.currentTimeMillis())
                _episodes.value = latest
                if (latest != cached) persist(latest)
                if (next.lastSuccess != before.lastSuccess) {
                    prefs.edit().putLong("last_success", next.lastSuccess).apply()
                }
                lastFeeds = subscribed
                completed++
                _status.value = next
                com.yuyin.reverb.util.Logger.i(TAG, "refresh ok=${next.successful} failed=${next.failed.size} episodes=${latest.size}")
            } finally {
                if (_status.value.running) _status.value = before
            }
        }
    }

    /**
     * 稳定全序:发布时间倒序,同值按 id 升序(消闪动,理由见调用处)。
     *
     * 毫秒从 [keys] 查,**不在比较器里调 [parsePubMillis]**:全量之后一轮约七千集,
     * 一次排序的比较次数是十万量级,而解析组合可能要处理多种格式和时区 —— 那是硬规矩 6 那条乘法(调用次数 × 每次成本)炸掉的形状,
     * 原先 100 条时看不出来。查表是 O(1) 且无分配。
     */
    private fun sortedStable(src: Collection<Episode>, keys: Map<String, Long>): List<Episode> {
        val out = ArrayList<Episode>(src.size)
        out.addAll(src)
        out.sortWith(compareByDescending<Episode> { keys[it.id] ?: 0L }.thenBy { it.id })
        return out
    }

    private fun load(): List<Episode> {
        if (!file.exists()) return emptyList()
        return try {
            val arr = JSONArray(file.readText())
            val out = ArrayList<Episode>(arr.length())
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                // 逐条 runCatching:一条坏记录只丢那一条,不打断整份(REVIEW-2026-10-25 高-3 附带条)
                runCatching { EpisodeJson.fromJson(o) }.onSuccess { out.add(it) }
            }
            out
        } catch (e: Exception) {
            // 读坏的缓存先留证，防止空态回写覆盖。
            JsonWriter.markLoadFailed(file)
            com.yuyin.reverb.util.Logger.w(TAG, "inbox.json 读取失败,按空处理")
            emptyList()
        }
    }

    /// 去抖异步写(冷启动逐源填充时会连着调多次,只落最后一次);失败静默,不影响内存态。
    ///
    /// **只落最新 [persistMax] 条,而内存里是全量** —— 这是有意的分工,不是漏改:
    ///  1. 这份文件的用处只有「冷启动秒显」,而 [load] 跑在 Application 主线程上
    ///     (`ReverbApp` 构造里 new 出来),七千集整份 JSON 解析就是 H65 那个形状的主线程卡顿;
    ///  2. 体量:每条连 `description`(shownotes 原文)一起存,而**单条大小差一个数量级** ——
    ///     装机实测(2026-10-10)落盘 300 条那份是 min 678 / 中位 1,354 / max 9,143 B,
    ///     另一个两源组合的 160 条那份中位 3,611 B(取决于频道简介长短,见 H168)
    ///     ⇒ **按中位 1.4–3.6 KB 外推到七千集,全量落盘是 10–27 MB 这一档**,不是几 KB 的事。
    ///     300 条实测 **741 KB**(鸿蒙那份同规模是 333 KB),是旧那 100 条封顶的**三倍条数**、
    ///     但绝对量仍在亚 MB —— 这一倍数是本轮唯一一处"明知变差仍选它"的取舍:
    ///     秒显要覆盖得住"当天打开就往下翻"的深度,而实测 `am start -W` 在 300 条缓存下
    ///     与 160 条时同量级(2.3 s vs 2.6 s,抖动大于差值)。
    ///     **装机要盯的就是这一条**:若 `am start -W` 或首帧明显变慢,先降到 100,再谈给冷启动那份裁掉 description。
    ///     另外它排在设置页「清空缓存」与手动备份的旁边,体量要能被那一屏解释。
    /// 因为落的是**排序后的前缀**,秒显阶段看到的就是全量列表的开头,刷新完只做后缀追加,
    /// 不会出现"前 300 条换顺序"。
    /// 代价(如实写在这里):深滚之后杀进程,重进要从头显;要找回那一集得等刷新完再翻,
    /// 或去频道主页(那边本来就是全量)。
    private fun persist(list: List<Episode>) {
        val keep = if (list.size > persistMax) list.subList(0, persistMax) else list
        JsonWriter.write(file) {
            val arr = JSONArray()
            for (e in keep) arr.put(EpisodeJson.toJson(e))
            arr.toString()
        }
    }

    internal companion object {
        const val TAG = "InboxStore"

        fun parsePubMillis(raw: String): Long = PublicationDate.instant(raw)?.toEpochMilli() ?: 0L
    }
}
