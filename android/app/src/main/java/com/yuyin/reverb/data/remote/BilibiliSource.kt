package com.yuyin.reverb.data.remote

import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.FeedResult
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext
import okhttp3.FormBody
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.net.URLEncoder
import java.time.Instant
import java.util.concurrent.ConcurrentHashMap

/**
 * 把一段 B 站视频当成一集播客来播。
 *
 * **不建任何中转**:解析与取流都由设备直连 B 站的公开接口完成。
 * 这一条是本方案能进本仓库的前提 —— 它保住了约束一(零后端),也让
 * `docs/PRIVACY.md` 里「不转存或代理节目内容 … 直接访问发布方或托管方提供的原始地址」
 * 这句已发布的承诺继续成立。原始调研(2026-09-15)想走 Cloudflare Worker,被否,
 * 理由与实测读数见 `docs/research/2026-09-15-bilibili-audio-proxy.md`。
 *
 * 三个实测结论决定了这里的写法(2026-10-28 首测,2026-10-31 复测订正):
 *  1. 三个接口**都不需要签名**:`x/web-interface/wbi/search/type` 的路径里带 `wbi`,
 *     但**不校验签名**(实测:不带 `w_rid`、`wts` 随便填,照样 20 条)。
 *     ⚠️ **但 `view` 现在要 Cookie**(H236):不带 `buvid3` 会被风控回 **HTTP 412**,
 *     而 10-28 那句「不需要 Cookie」只对当时的出口成立。见 [ensureCookie]。
 *     ⚠️ 而**搜索反而不能带**(同一天实测:带上就从 20 条变成 `v_voucher` 零条)——
 *     这一条与第 4 条一起说明:这个接口族的风控是**按端点分别判的**,别推成一条通则。
 *  2. 直链的 `deadline` 参数是**请求时刻 + 2 小时**,比「几小时」还紧 ⇒
 *     **绝不能把直链持久化**(历史、队列、备份里存的都是 `bilibili://` 伪地址,播放前才解析)。
 *  3. `dash.audio` 里排第一的那条常常落在 PCDN 上,实测同一个视频换一轮取链,
 *     三条候选的可用性还会**互换**(一轮是 #0 通、两条 backup 403;另一轮 #0 直接 503)。
 *     每条音轨另带两条 `backupUrl`。⇒ 解析后必须**探测**再交给播放器,并按游标轮换起点;
 *     否则表现是「点了没反应」,而日志里只有一个 503/403。
 *     ⚠️ 探活与播放**都要 UA + Referer**,而且 UA 不能含 `Android`(全 403)——
 *     原先这里写的是「四种组合实测都是同样的码」,2026-10-28 复测推翻了它,详见 [UA]。
 *     ⚠️ 但那是 **`upos-*` 镜像节点**的口径:`*.mcdn.bilivideo.cn` 那类 PCDN 节点**什么都不查**
 *     (空 UA、无 Referer 也一样 206)。所以「不带头也偶尔能播」是真的 —— 取决于这一集的
 *     候选 #0 落在哪一侧;按最严的那侧对待(一律带头),见 [streamHeaders]。
 *  4. ⚠️ **搜索要 `Referer: https://www.bilibili.com/`**,缺了会被风控软拦:
 *     回 **`code=0` + `data:{"v_voucher": …}` + 零条结果** —— 看起来完全像「没搜到」,
 *     而不是报错。这一条踩过:本地用 curl 连试三次全 0 条,差点把「搜索做不了」写进结论;
 *     同一台机器只补一个 Referer 就出 20 条(2026-10-28,逐组对照记在
 *     `docs/TROUBLESHOOTING.md`)。所以下面 [getJson] 对所有请求都带 Referer。
 *  5. 音频流是 `.m4s` 分片 MP4(`ftyp`/`moov`/`sidx`/`moof`/`mdat`,实测头部),
 *     `Range` 请求回 206 ⇒ 播放器按普通渐进流处理、拖动进度条可用。
 *  6. ⚠️ **充电专属视频没有 `dash.audio`**:playurl 对它们只回旧的 `durl`(一个混流的
 *     `video/mp4`),`fetchCandidates` 拿到空数组 ⇒ 解析必然失败。而**搜索接口不带任何
 *     标记**(实测两条确认的充电视频:`is_charge_video=0`、`badgepay` / `corner` 全空),
 *     唯一判据是 `view` 的 `data.is_upower_exclusive` ⇒ 只能在搜到之后补一次 view 再筛,
 *     见 [isCharging] 与 H231。
 *
 * ⚠️ `x/space/<mid>/arc/search`(UP 主投稿列表)曾于 2026-10-28 被记成「被风控挡住
 * (`-352` / `-412` / `-799`),所以订阅 UP 主不做」。**2026-12-14 复测推翻了这条**:
 * 挡住的是**没带 WBI 签名**,不是接口。同一台机器、同一出口,带正确 `w_rid` 的
 * `x/space/wbi/arc/search` 匿名就回 `code=0` + 30 条 vlist、翻页正常(偶发 HTTP 412,
 * 重试一次即过);不带签名则回 `-352`。签名实现见 [BilibiliWbi]。
 * 关注列表 `x/relation/followings` 反过来**必须登录**(匿名回 `-101 账号未登录`),
 * 所以 1.1.4 的「B 站关注」= 扫码登录拿 `SESSDATA` + 签名拉投稿。
 * (上面这条路径**不写通配星号**:Kotlin 的块注释可以嵌套,星号紧跟在斜杠后面
 * 会当场把注释吃掉 —— 第一版就是这么编不过的。)
 */
class BilibiliSource(
    private val client: OkHttpClient,
    private val authStore: com.yuyin.reverb.data.local.BilibiliAuthStore? = null
) {

    private val TAG = "Bilibili"

    /** 一次解析出来的候选流地址 + 它的失效时刻(毫秒)。只在内存里,不落盘。 */
    private class Track(val urls: List<String>, val expiresAt: Long, val durationSec: Long)

    private val tracks = ConcurrentHashMap<String, Track>()
    /** 每集下次从第几个候选开始试。重试(换一个 503 的 PCDN 节点)靠它生效。 */
    private val cursor = ConcurrentHashMap<String, Int>()
    /**
     * bvid → 是不是「充电专属」。只缓存**判定了的**结论(取不到就放行、不落缓存),
     * 只在内存里、有上限 —— 它是搜索结果过滤的中间结果,不是持久数据。见 H231。
     */
    private val charging = ConcurrentHashMap<String, Boolean>()

    /**
     * 接口请求要带的 `buvid3` / `buvid4`(B 站下发的匿名标识)。见 [ensureCookie] 与 H236。
     *
     * 只放内存、不落盘:进程重启后换一个新的没有任何副作用,而落盘会白白在用户设备上
     * 留一个用不上的标识。
     */
    @Volatile private var cookie: String? = null
    private val cookieLock = Any()

    /**
     * WBI 签名的 mixinKey 缓存(见 [BilibiliWbi])。从 `nav` 的 `wbi_img` 算出来,
     * 6 小时换一次 —— B 站每天轮换 key,留足余量;只在内存里。
     */
    @Volatile private var mixinKey: String? = null
    @Volatile private var mixinKeyAt: Long = 0L
    private val wbiLock = Any()

    /**
     * 一次解析的结果:探通的直链 + **这一 P 的真实时长(秒)**。
     *
     * 为什么要把时长一起带出来:搜索接口给的 `duration` 对**多 P 视频是整条视频的总和**
     * (实测 `BV1MN4dewEQZ`:26 个 P,搜索回 `457:6` = 27 426 秒),而播放这一路只解析
     * **P1**(1 127 秒)—— 元数据里那个数于是比真正在放的东西大 24 倍。它不止是列表上
     * 一个数字:macOS 拿它当「显式跳转的上限」、三端的批注拿它当位置上限、历史行拿它当
     * 「这一集的长度」。`playurl` 的 `data.dash.duration`(秒)与 `data.timelength`(毫秒)
     * 给的正是**这个 cid** 的长度 ⇒ 解析处是唯一能同时知道「播哪一段」与「它多长」的地方。
     * 见 H226。
     */
    data class ResolvedStream(val url: String, val durationSec: Long)

    // ---------------------------------------------------------------- 伪地址

    /**
     * 播放前要解析的地址形态。
     *
     * 存这个而不是真直链的原因只有一个:**直链 2 小时就废**。历史记录、待播队列、
     * 播放态快照都会跨启动甚至跨设备走备份,一旦把签名直链写进去,第二天点开就是
     * 「这一集播不了」,而用户没有任何线索知道该重新搜一次。
     */
    private fun audioUri(bvid: String, cid: Long) = "$SCHEME://audio/$bvid/$cid"

    private fun videoUri(bvid: String) = "$SCHEME://video/$bvid"

    companion object {
        private const val SCHEME = "bilibili"
        // 注意这三条路径**不在同一个前缀下**:playurl 挂在 `/x/player/` 而不是 `/x/web-interface/`。
        private const val API = "https://api.bilibili.com/x"
        private const val REFERER = "https://www.bilibili.com/"
        /**
         * ⚠️ **这一串是两个相反约束的交点,不是随便挑的**(2026-10-28 同一台机器逐组实测)。
         *
         *  - **取流(CDN)** 不要 `Android`:UA 含 `Android` ⇒ 同一集三条候选**全 403**;
         *    iOS / 桌面串 ⇒ 全 206。缺 `Referer` 同样 403(与 UA 无关)。
         *    ⚠️ 这条只管 **`upos-*` 镜像节点**;`*.mcdn.bilivideo.cn` 那类 PCDN 节点不查这两样
         *    (空 UA、无 Referer 也 206),所以"不带头偶尔也能播"取决于候选 #0 落在哪一侧。
         *  - **搜索接口**反过来不要桌面串:桌面 Chrome ⇒ `code=0` + `v_voucher` + **零条**
         *    (软拦,看起来像"没搜到",两轮复测稳定);iOS / `Android` 串 ⇒ 20 条。
         *
         * ⇒ **只有 iOS 串两头都过**。本端原先用带 `Android` 的那串:搜索正常,
         * 但 [probe] 恒 403 ⇒ 日志里永远是 `all candidates probe failed, using #0`,
         * 也就是 PCDN 轮换那层保护**从没生效过** —— 播放能出声只是碰巧 #0 可用。
         */
        private const val UA =
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 " +
                "(KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
        /**
         * 公开热门榜专用 UA。iPhone 串打 `ranking/v2` 会稳定回 `code=-352`(风控),
         * 桌面 Chrome 串实测三次都是 `code=0` + 100 条;搜索与取流仍用 [UA]。
         */
        private const val WEB_UA =
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 " +
                "(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
        private val BV_RE = Regex("BV[0-9A-Za-z]{10}")
        private val HHMM_RE = Regex("^(\\d+):(\\d+)$")

        /**
         * 标题强相关过滤的停用词。搜「怎么做一个播客」时,「怎么/做一个」不承担检索语义,
         * 留着会把 2 字片段切碎(见 [isTitleRelevant])。长的放前面,避免短词先把长词拆坏。
         */
        private val RELEVANCE_STOP_WORDS = listOf(
            "以及", "怎么", "如何", "为什么", "什么", "居然", "竟然", "原来是", "居然是",
            "的", "了", "也", "都", "是", "在", "与", "和", "或", "并", "而", "及", "啊", "呀", "吧", "呢", "吗"
        )

        /** 去掉停用词、空白、标点与符号,只留字母/数字(含汉字),再转小写。 */
        private fun relevanceKey(raw: String): String {
            var s = raw.lowercase()
            for (w in RELEVANCE_STOP_WORDS) s = s.replace(w, "")
            return s.filter { it.isLetterOrDigit() }
        }

        /**
         * 标题是否与关键词强相关。
         *
         * 为什么需要这一层:B 站搜索是**模糊匹配**,`title` / `description` / `tag` 任一处命中
         * 都会返回;短词或泛词(「播客」「美食教程」「学习资料」)的返回里因此混着大量标题
         * 与关键词无关的视频,用户看起来就是「搜索结果掺了推荐流」。2026-11-04 用真实接口
         * 复测:20 条里标题命中关键词的只有 8~13 条。
         *
         * 规则借自 `houliabc/bilibili-search-purify` 的 strict match,但**只借最保守的一条**:
         * 清洗后整词包含,或关键词的任意 2 字连续片段出现在标题里,就算相关。
         * 该项目的黑名单词库(擦边 / 标题党)是主观词表,不适合塞进客户端,没有采用。
         *
         * 2 字片段是「美食教程」还能留下「家常菜做法」这类近义标题的折中;整词命中要求
         * 太严会把语义相近的结果全删掉。**全删空时调用方要退回原列表**(见 [searchEpisodes]),
         * 宁可留杂音也不要给用户一屏空白。
         */
        internal fun isTitleRelevant(title: String, keyword: String): Boolean {
            val k = relevanceKey(keyword)
            if (k.isEmpty()) return true
            val t = relevanceKey(title)
            if (t.contains(k)) return true
            if (k.length >= 2) {
                for (i in 0..k.length - 2) if (t.contains(k.substring(i, i + 2))) return true
            }
            return false
        }

        /** 见 [getJson]:只有**快于这个数**的失败才补一次。慢失败(真超时)重试等于把等待翻倍。 */
        private const val RETRY_FAST_MS = 3000L
        private const val RETRY_DELAY_MS = 400L

        /** 这一集是不是需要播放前解析。三端同口径(鸿蒙/ macOS 用同一个前缀判断)。 */
        fun isPseudo(url: String): Boolean = url.startsWith("$SCHEME://")

        /**
         * **取流**(不是探活、不是接口)要带的两个头。
         *
         * `upos-*` 镜像节点缺任何一个都 403 —— 实测:空 UA / curl / ExoPlayer 串全 403,
         * iPhone 串 + Referer 才 206(见 [UA]);mcdn 节点不查,但按严的那侧对待。
         * 播放器与整集缓存都从这条直链取,所以两处都要给。
         */
        fun streamHeaders(): Map<String, String> = mapOf("User-Agent" to UA, "Referer" to REFERER)

        /**
         * 这条地址要不要补 [streamHeaders]。
         *
         * 判据是 playurl 直链的参数指纹,**不是域名白名单**:同一集的三条备用落在
         * `upos-*.bilivideo.com` / `*.mcdn.bilivideo.cn:8082`,再往外还有第三方 CDN 域名,
         * 按域名列迟早漏一个,而漏掉的那一路就是 403。
         * 普通 RSS enclosure 不会同时带 `upsig` 与 `deadline` 这两个参数。
         */
        fun needsStreamHeaders(url: String): Boolean {
            val u = url.lowercase()
            if (!u.startsWith("http")) return false
            return u.contains("bilivideo.") || (u.contains("upsig=") && u.contains("deadline="))
        }

        /**
         * 用户输入看起来是不是「某一条视频」。
         *
         * 单认 BV 号就够:分享文案里的完整链接、`?p=` 参数、`b23.tv` 短链后面都藏着它。
         * 这一步是**廉价的字符串判断**,所以可以放在搜索框的同步路径上;
         * 真正的网络动作(短链跟随、view 接口)在 [resolveInput] 里。
         */
        fun looksLikeVideo(input: String): Boolean =
            BV_RE.containsMatchIn(input) || input.contains("b23.tv") || input.contains("bili2233.cn")

        /** `bilibili://video/<bvid>` → bvid;不是这个形态就 null。 */
        fun videoIdOf(feedUrl: String): String? =
            if (feedUrl.startsWith("$SCHEME://video/")) feedUrl.removePrefix("$SCHEME://video/").takeIf { it.isNotBlank() }
            else null

        /** `bilibili://audio/<bvid>/<cid>` → (bvid, cid)。 */
        fun parseAudioUri(url: String): Pair<String, Long>? {
            if (!url.startsWith("$SCHEME://audio/")) return null
            val parts = url.removePrefix("$SCHEME://audio/").split('/')
            if (parts.size != 2) return null
            val cid = parts[1].toLongOrNull() ?: return null
            return parts[0] to cid
        }

        /**
         * 翻页追加时按 id 去重(保留先到的顺序)。动态流里同一条视频可能被不同 UP 转发,
         * 跨页也可能重复;不去重的话列表里会出现两条一模一样的行。
         */
        internal fun appendUniqueEpisodes(existing: List<Episode>, incoming: List<Episode>): List<Episode> {
            if (incoming.isEmpty()) return existing
            val seen = HashSet<String>(existing.size + incoming.size)
            for (e in existing) seen.add(e.id)
            val out = ArrayList<Episode>(existing.size + incoming.size)
            out.addAll(existing)
            for (e in incoming) if (seen.add(e.id)) out.add(e)
            return out
        }

        /** 关注列表翻页追加:按 mid 去重。 */
        internal fun appendUniqueUsers(existing: List<BiliUser>, incoming: List<BiliUser>): List<BiliUser> {
            if (incoming.isEmpty()) return existing
            val seen = HashSet<String>(existing.size + incoming.size)
            for (u in existing) seen.add(u.mid)
            val out = ArrayList<BiliUser>(existing.size + incoming.size)
            out.addAll(existing)
            for (u in incoming) if (seen.add(u.mid)) out.add(u)
            return out
        }
    }

    // ---------------------------------------------------------------- 粘链接

    /**
     * 用户在搜索框里贴了一个 B 站地址(或干脆只贴了 BV 号)。
     *
     * 认三种形态:BV 号本体、`bilibili.com/video/BV…`(可带 `?p=`)、`b23.tv` 短链。
     * 短链要**跟随一次重定向**才能拿到 BV —— 不跟随的话用户看到的是「没搜到」,
     * 而链接在市场分享里最常见的就是短链形态。
     */
    suspend fun resolveInput(input: String): FeedResult? = withContext(Dispatchers.IO) {
        val q = input.trim()
        if (q.isEmpty()) return@withContext null
        val bvid = bvidOf(q) ?: return@withContext null
        val result = view(bvid) ?: return@withContext null
        com.yuyin.reverb.util.Logger.i(TAG, "resolve ok parts=${result.episodes.size}")
        result
    }

    private fun bvidOf(input: String): String? {
        BV_RE.find(input)?.let { return it.value }
        // 短链:只有 b23.tv / bili2233.cn 这两种;别的短链不猜,免得把无关 URL 当视频解析
        if (!input.contains("b23.tv") && !input.contains("bili2233.cn")) return null
        return try {
            val resp = client.newCall(
                Request.Builder().url(input).header("User-Agent", UA).build()
            ).execute()
            resp.use {
                // 不 follow:OkHttp 默认会跟,但我们只要 Location 里的 BV;
                // 用 header 取比再读一次页面快得多(页面里有几十 KB 的 JSON-LD)。
                val loc = it.header("Location") ?: it.request.url.toString()
                BV_RE.find(loc)?.value
            }
        } catch (e: Exception) {
            com.yuyin.reverb.util.Logger.e(TAG, "short link failed", e)
            null
        }
    }

    /**
     * 频道页的入口:`bilibili://video/<bvid>` → [FeedResult]。
     *
     * 与 [resolveInput] 的唯一区别是入参形态 —— 一个是用户贴的原文,一个是上一次
     * 已经归一过的伪地址。分 P、封面、作者都重新取一次:标题改了、视频被 UP 删了,
     * 这里要跟着变,而不是让频道页永远停在第一次贴进来时的样子。
     */
    suspend fun feedOf(feedUrl: String): FeedResult? {
        val bvid = videoIdOf(feedUrl) ?: return null
        return view(bvid)
    }

    /**
     * bvid → 频道元信息 + 全部分 P。
     *
     * 单 P 视频就是「一集」;多 P 视频把每一 P 拆成一集(它们各有自己的 cid,
     * 而 playurl 是按 cid 取的)。合集(season)不做 —— 那要 space 接口,见类注释。
     */
    suspend fun view(bvid: String): FeedResult? = withContext(Dispatchers.IO) {
        val data = getJson("$API/web-interface/view?bvid=$bvid", withCookie = true)?.optJSONObject("data") ?: run {
            com.yuyin.reverb.util.Logger.w(TAG, "view failed bvid=$bvid")
            return@withContext null
        }
        // 充电专属视频没有可播的音频流:playurl 对它们只回旧的 `durl`(混流 video/mp4),
        // `dash.audio` 是空的 ⇒ 播放必然失败。放它进来只会变成「播放条切走了、报错、
        // 重试也不会好」。频道页、粘贴链接、以及搜索结果点播放的兜底(见 [resolvePlayback])
        // 都从这里过 ⇒ 这是唯一需要设闸的地方。见 H231。
        if (data.optBoolean("is_upower_exclusive", false)) {
            charging[bvid] = true
            com.yuyin.reverb.util.Logger.w(TAG, "view skip charging bvid=$bvid")
            return@withContext null
        }
        val title = data.optString("title")
        val owner = data.optJSONObject("owner")
        val mid = owner?.optString("mid").orEmpty()
        val upName = owner?.optString("name").orEmpty()
        val cover = https(data.optString("pic"))
        val desc = stripTags(data.optString("desc"))
        val pubDate = date(data.optLong("pubdate", 0L))

        val podcast = Podcast(
            id = "$SCHEME:$bvid",
            title = title,
            // 作者位写 UP 名,后面跟一个平台标记 —— 列表里同名频道很多,没有这一格
            // 用户分不清「这是播客」还是「这是一段视频」。应用内可以明写平台名。
            author = upName,
            artworkUrl = cover,
            feedUrl = videoUri(bvid),
            description = desc
        )

        val pages = data.optJSONArray("pages")
        val episodes = ArrayList<Episode>(pages?.length() ?: 1)
        if (pages == null || pages.length() == 0) {
            // 兜底:老接口理论上总给 pages,真没有就按单集处理(cid 取 data.cid)
            val cid = data.optLong("cid")
            if (cid > 0) {
                episodes.add(
                    Episode(
                        id = "$SCHEME:$bvid:$cid",
                        title = title,
                        description = desc,
                        audioUrl = audioUri(bvid, cid),
                        artworkUrl = cover,
                        podcastTitle = upName,
                        durationSec = data.optLong("duration"),
                        pubDate = pubDate,
                        feedUrl = videoUri(bvid)
                    )
                )
            }
        } else {
            for (i in 0 until pages.length()) {
                val p = pages.optJSONObject(i) ?: continue
                val cid = p.optLong("cid")
                if (cid <= 0) continue
                val part = p.optString("part").trim()
                val page = p.optInt("page", i + 1)
                episodes.add(
                    Episode(
                        id = "$SCHEME:$bvid:$cid",
                        // 单 P 视频不给自己加「P1」前缀:那会让播放页标题与用户在 B 站看到的不一样。
                        title = if (pages.length() == 1) title else part.ifBlank { "P$page" },
                        description = desc,
                        audioUrl = audioUri(bvid, cid),
                        artworkUrl = cover,
                        podcastTitle = upName,
                        durationSec = p.optLong("duration"),
                        pubDate = pubDate,
                        feedUrl = videoUri(bvid)
                    )
                )
            }
        }
        if (episodes.isEmpty()) {
            com.yuyin.reverb.util.Logger.w(TAG, "view no playable cid bvid=$bvid")
            return@withContext null
        }
        // mid 只用来打日志:订阅 UP 主那条路没做,留着它方便排查「同一个 UP 的另一条视频」
        com.yuyin.reverb.util.Logger.d(TAG, "view ok mid=$mid parts=${episodes.size}")
        FeedResult(podcast, episodes)
    }

    // ---------------------------------------------------------------- 关键词搜单集

    /**
     * 搜「单集」,不搜频道。
     *
     * 路径里带 `wbi` 但**实测免签**(见类注释第 1 条)—— 别看到路径名就去实现签名,
     * 那是原始调研里最贵的一块工作量,而且并不需要。
     *
     * 结果天然是视频粒度,正好对上「单集」这个语义;每个视频各自成一个
     * `bilibili://video/<bvid>` 频道,点进频道页会重新取一次元信息(见 [PodcastRepository.feed])。
     */
    suspend fun searchEpisodes(keyword: String, page: Int = 1): List<Episode> =
        searchPage(keyword, page).orEmpty()

    internal suspend fun searchPage(keyword: String, page: Int = 1): List<Episode>? = withContext(Dispatchers.IO) {
        val kw = keyword.trim()
        if (kw.isEmpty()) return@withContext emptyList()
        // 1.1.6:page_size 20 → 50(实测接口接受 50,返回仍是完整字段)。原先一页 20 条再经
        // 标题相关性与充电专属两道过滤,用户一屏常常只剩个位数,「加载更多」翻一页也只补几条;
        // 一页 50 条过滤后约 45 条,手感接近正常搜索结果。上限就是 50(再大接口只回 20)。
        val url = "$API/web-interface/wbi/search/type?search_type=video&keyword=${enc(kw)}&page=$page&page_size=50"
        val data = getJson(url)?.optJSONObject("data")
        val arr = data?.optJSONArray("result") ?: run {
            // 风控软拦的指纹是 `v_voucher`(code 仍是 0,没有 result)。单独报一句,
            // 否则日志里只剩 "search failed",下一个人会去怀疑关键词或网络。
            if (data?.has("v_voucher") == true) {
                com.yuyin.reverb.util.Logger.w(TAG, "search soft-blocked (v_voucher) — 检查 Referer")
            } else {
                com.yuyin.reverb.util.Logger.w(TAG, "search failed")
            }
            return@withContext null
        }
        val out = ArrayList<Episode>(arr.length())
        val bvids = ArrayList<String>(arr.length())
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val bvid = o.optString("bvid")
            if (bvid.isBlank()) continue
            val cover = https(o.optString("pic"))
            val author = stripTags(o.optString("author"))
            bvids.add(bvid)
            out.add(
                Episode(
                    // 搜索结果是「一个视频」,分 P 要等进频道页才知道 ⇒ id 先用 bvid 占位。
                    // 播放路径不靠 id 认视频(它解析 audioUrl),所以稳定性够用;但它与频道页的
                    // `$SCHEME:$bvid:$cid` **不是同一个 id** —— 同一视频两个入口各播一次会留两条
                    // 历史、两份缓存(见 H226 教训④与 ROADMAP 技术债)。
                    id = "$SCHEME:search:$bvid",
                    title = stripTags(o.optString("title")),
                    description = stripTags(o.optString("description")),
                    // 搜索结果里没有 cid,**这里刻意不给可播地址**:直接构造一个假 cid 会让
                    // 播放请求打到别人那一集。用户点进频道页拿到的才是真 cid。
                    audioUrl = videoUri(bvid),
                    artworkUrl = cover,
                    podcastTitle = author,
                    // ⚠️ 多 P 视频这个数是**整条视频的总和**(实测 `BV1MN4dewEQZ`:26 个 P,
                    // 这里回 `457:6` = 27 426 秒),而点开播放只给 P1(1 127 秒)。
                    // 搜索接口没有任何字段能分辨多 P(`episode_count_text` 对它们也是空),
                    // 所以列表这一行只能照它显示;真值的纠正发生在解析处 ——
                    // `resolvePlayback` 会把那个 cid 的时长带回来覆盖掉它(见 [ResolvedStream])。
                    durationSec = HHMM_RE.find(o.optString("duration"))?.let { m ->
                        m.groupValues[1].toLong() * 60 + m.groupValues[2].toLong()
                    } ?: 0L,
                    pubDate = date(o.optLong("pubdate", 0L)),
                    feedUrl = videoUri(bvid)
                )
            )
        }
        // 先按标题相关性剔掉模糊命中的无关条目(见 [isTitleRelevant])。放在充电判定**之前**:
        // 既让用户看到的列表干净,也把逐条 `view` 请求从 20 个降到实际候选数。
        // 全滤空时退回原列表 —— 语义搜索(标题不含任何关键词片段)宁可留杂音也不白屏。
        val relevantIdx = out.indices.filter { isTitleRelevant(out[it].title, kw) }
        val droppedIrrelevant = if (relevantIdx.isEmpty()) 0 else out.size - relevantIdx.size
        val poolIdx = if (relevantIdx.isEmpty()) out.indices.toList() else relevantIdx
        // 充电专属视频要在这里就剔掉(见类注释第 6 条):用户点它只会看到播放条切走、
        // 然后「播放失败,点按重试」,而那个重试永远不会成功 —— 看起来完全是播放器的 bug。
        // 搜索接口不带判据,只能逐条补一次 view(`isCharging` 有内存缓存,同一视频不重复问)。
        // 一页 50 条不能一次全并发(50 个 view 同时出去容易撞风控),用信号量把并发压到 8;
        // 顺序收、一条失败就放行,不误删正常视频。
        val gate = Semaphore(8)
        val flags = coroutineScope {
            poolIdx.map { i -> async { gate.withPermit { isCharging(bvids[i]) } } }.awaitAll()
        }
        val kept = ArrayList<Episode>(poolIdx.size)
        for (j in poolIdx.indices) if (!flags[j]) kept.add(out[poolIdx[j]])
        val dropped = poolIdx.size - kept.size
        com.yuyin.reverb.util.Logger.i(
            TAG, "search count=${kept.size}" +
                (if (droppedIrrelevant > 0) " dropped_irrelevant=$droppedIrrelevant" else "") +
                (if (dropped > 0) " dropped_charge=$dropped" else "")
        )
        kept
    }

    /**
     * 匿名公开热门榜(`x/web-interface/ranking/v2`),给音阁「哔哩哔哩」段在未关联账号时撑起来。
     *
     * 这条接口**不需要 Cookie 也不需要 WBI 签名**(2026-12-16 实测 code=0 / 100 条);
     * 条目自带 `cid`,所以与搜索结果不同,这里给出的 `audioUrl` 是真地址。
     * 只取前 [limit] 条:整段是"先看看有什么",不是无限列表。
     */
    suspend fun fetchPopular(limit: Int = 20): List<Episode> = withContext(Dispatchers.IO) {
        val arr = getJson("$API/web-interface/ranking/v2?rid=0&type=all", ua = WEB_UA)
            ?.optJSONObject("data")?.optJSONArray("list") ?: run {
            Logger.w(TAG, "popular ranking failed")
            return@withContext emptyList()
        }
        val out = ArrayList<Episode>(minOf(limit, arr.length()))
        for (i in 0 until minOf(limit, arr.length())) {
            val o = arr.optJSONObject(i) ?: continue
            val bvid = o.optString("bvid")
            if (bvid.isBlank()) continue
            out.add(
                Episode(
                    // id / audioUrl 与搜索、UP 投稿同形 —— 同一视频从三个入口进来
                    // 留的是同一条历史、同一份缓存,别再引入第三种形态。
                    id = "$SCHEME:search:$bvid",
                    title = stripTags(o.optString("title")),
                    description = stripTags(o.optString("desc")),
                    audioUrl = videoUri(bvid),
                    artworkUrl = https(o.optString("pic")),
                    podcastTitle = stripTags(o.optJSONObject("owner")?.optString("name").orEmpty()),
                    durationSec = o.optLong("duration"),
                    pubDate = date(o.optLong("pubdate")),
                    feedUrl = videoUri(bvid)
                )
            )
        }
        Logger.i(TAG, "popular count=${out.size}")
        out
    }

    /**
     * 这条视频是不是「充电专属」(UP 主设了付费门槛)。见类注释第 6 条与 H231。
     *
     * 只认 `view` 的 `data.is_upower_exclusive`:搜索接口对这类视频**不带任何标记**
     * (实测 `is_charge_video` 恒 0,`badgepay` / `corner` 全空)。
     *
     * 取不到一律返回 false(**放行**):一次超时或风控不该把一条正常视频从结果里抹掉;
     * 漏过滤的代价只是回到修之前那个「切条 + 报错」,可看见、可重试。只缓存判定出来的结论。
     */
    private suspend fun isCharging(bvid: String): Boolean {
        charging[bvid]?.let { return it }
        val data = getJson("$API/web-interface/view?bvid=$bvid", withCookie = true)?.optJSONObject("data") ?: return false
        val exclusive = data.optBoolean("is_upower_exclusive", false)
        // 条目本身很小(bvid + 一个布尔),但搜索是长期入口:不设上限迟早堆起来。
        if (charging.size > 512) charging.clear()
        charging[bvid] = exclusive
        return exclusive
    }

    // ---------------------------------------------------------------- B 站账号(扫码登录)

    /** 关注列表里的一位 UP 主。 */
    data class BiliUser(val mid: String, val uname: String, val face: String, val sign: String)

    /** 关注列表一页。 */
    data class FollowingsPage(val users: List<BiliUser>, val total: Int)

    /** 浏览和搜索共用已加载的页。缺少 total 时按页长判断，重复页不推进游标。 */
    internal class FollowingList(
        val users: List<BiliUser> = emptyList(),
        val page: Int = 0,
        private val total: Int = 0,
        val hasMore: Boolean = true
    ) {
        fun matching(query: String): List<BiliUser> {
            val term = query.trim()
            return if (term.isEmpty()) users else users.filter {
                it.uname.contains(term, ignoreCase = true) || it.mid.contains(term)
            }
        }

        fun appending(next: FollowingsPage): FollowingList? {
            val merged = appendUniqueUsers(users, next.users)
            val count = if (next.total > 0) next.total else total
            val more = if (count > 0) merged.size < count else next.users.size >= 50
            if (merged.size == users.size && (more || next.users.isNotEmpty())) return null
            return FollowingList(merged, page + 1, count, more)
        }
    }

    /**
     * 关注动态流一页。
     *
     * 1.1.9 起不再只读第一页:动态流接口用不透明的 `offset` 翻页,`has_more` 表示还有下一页。
     * `offset` 必须原样带回下一次请求(不是页码),所以和条目一起交给 UI 保存。
     */
    data class FollowingFeedPage(
        val items: List<Episode>,
        val offset: String,
        val hasMore: Boolean
    )

    /** 扫码登录二维码:`url` 画成二维码,`qrcodeKey` 用来轮询。 */
    data class QrLogin(val url: String, val qrcodeKey: String)

    /**
     * 轮询结果。[state]:WAITING 未扫码 / SCANNED 已扫码未确认 / EXPIRED 二维码失效 /
     * SUCCESS 成功 / ERROR 网络或接口失败。
     */
    data class QrPoll(val state: State, val message: String = "") {
        enum class State { WAITING, SCANNED, EXPIRED, SUCCESS, ERROR }
    }

    /** 短信登录第一步的极验参数。滑块成功后把 validate / seccode 回填再发短信。 */
    data class SmsCaptcha(val gt: String, val challenge: String, val token: String,
                          var validate: String = "", var seccode: String = "")

    sealed class SmsSendResult {
        data class Sent(val captchaKey: String) : SmsSendResult()
        object CaptchaFailed : SmsSendResult()
        object TooFrequent : SmsSendResult()
        data class Error(val reason: String) : SmsSendResult()
    }

    sealed class SmsLoginResult {
        object Success : SmsLoginResult()
        object WrongCode : SmsLoginResult()
        object Expired : SmsLoginResult()
        data class Error(val reason: String) : SmsLoginResult()
    }

    // ---- 短信验证码登录(1.1.5) ----

    /** POST form,返回 (JSONObject, Set-Cookie 列表);任何失败回 null。 */
    private fun postForm(url: String, params: List<Pair<String, String>>): Pair<JSONObject, List<String>>? = try {
        val body = FormBody.Builder().apply {
            params.forEach { add(it.first, it.second) }
        }.build()
        val req = Request.Builder()
            .url(url).post(body)
            .header("User-Agent", UA)
            .header("Referer", "https://passport.bilibili.com/login")
            .build()
        client.newCall(req).execute().use { resp ->
            val text = resp.body?.string()
            if (!resp.isSuccessful || text.isNullOrBlank()) null
            else JSONObject(text) to resp.headers("Set-Cookie")
        }
    } catch (e: Exception) {
        Logger.e(TAG, "postForm error", e)
        null
    }

    /** 第一步:取极验参数。滑块由 WebView 跑,成功后回填 validate/seccode。 */
    suspend fun smsCaptcha(): SmsCaptcha? = withContext(Dispatchers.IO) {
        val root = getJson("https://passport.bilibili.com/x/passport-login/captcha?source=main_web")
            ?: return@withContext null
        val data = root.optJSONObject("data") ?: return@withContext null
        val g = data.optJSONObject("geetest") ?: return@withContext null
        val gt = g.optString("gt")
        val challenge = g.optString("challenge")
        val token = data.optString("token")
        if (gt.isBlank() || challenge.isBlank() || token.isBlank()) return@withContext null
        SmsCaptcha(gt, challenge, token)
    }

    /** 第二步:发短信。-105 是极验没过。 */
    suspend fun smsSend(tel: String, captcha: SmsCaptcha, cid: String = "1"): SmsSendResult = withContext(Dispatchers.IO) {
        val result = postForm("https://passport.bilibili.com/x/passport-login/web/sms/send", listOf(
            "tel" to tel, "cid" to cid, "source" to "main_web",
            "token" to captcha.token, "challenge" to captcha.challenge,
            "validate" to captcha.validate, "seccode" to captcha.seccode
        )) ?: return@withContext SmsSendResult.Error("network")
        when (val code = result.first.optInt("code")) {
            0 -> {
                val key = result.first.optJSONObject("data")?.optString("captcha_key").orEmpty()
                if (key.isBlank()) SmsSendResult.Error("no-captcha-key") else SmsSendResult.Sent(key)
            }
            -105, -2001 -> SmsSendResult.CaptchaFailed
            -2032, -3009 -> SmsSendResult.TooFrequent
            else -> SmsSendResult.Error("code=$code")
        }
    }

    /** 第三步:验证码登录,成功后从 Set-Cookie 取凭证落 authStore。 */
    suspend fun smsLogin(tel: String, code: String, captchaKey: String,
                         cid: String = "1"): SmsLoginResult = withContext(Dispatchers.IO) {
        val result = postForm("https://passport.bilibili.com/x/passport-login/web/login/sms", listOf(
            "cid" to cid, "tel" to tel, "code" to code, "source" to "main_web",
            "captcha_key" to captchaKey, "keep" to "true"
        )) ?: return@withContext SmsLoginResult.Error("network")
        when (val c = result.first.optInt("code")) {
            0 -> {
                val cookie = cookieFromSetCookie(result.second)
                if (cookie.isBlank()) return@withContext SmsLoginResult.Error("no-cookie")
                val profile = navProfile(cookie)
                var mid = cookieValue(cookie, "DedeUserID")
                if (profile != null && profile.first.isNotBlank()) mid = profile.first
                if (mid.isBlank()) return@withContext SmsLoginResult.Error("no-mid")
                authStore?.save(cookie, mid, profile?.second ?: "", profile?.third ?: "")
                SmsLoginResult.Success
            }
            -2001, 120 -> SmsLoginResult.WrongCode
            else -> SmsLoginResult.Error("code=$c")
        }
    }

    /** 从 Cookie 串里取某个键的值。 */
    private fun cookieValue(cookie: String, name: String): String {
        val marker = "$name="
        val i = cookie.indexOf(marker)
        if (i < 0) return ""
        return cookie.substring(i + marker.length)
            .substringBefore(';').trim()
    }

    /**
     * 生成扫码登录二维码。`passport.bilibili.com` 而不是 `api.bilibili.com` ——
     * 登录相关全挂在 passport 域下,拼错域会回 404 而不是可读的错。
     */
    suspend fun qrcodeGenerate(): QrLogin? = withContext(Dispatchers.IO) {
        val url = "https://passport.bilibili.com/x/passport-login/web/qrcode/generate?source=main-web"
        val data = getJson(url)?.optJSONObject("data") ?: run {
            Logger.w(TAG, "qrcode generate failed")
            return@withContext null
        }
        val qrUrl = data.optString("url")
        val key = data.optString("qrcode_key")
        if (qrUrl.isBlank() || key.isBlank()) return@withContext null
        QrLogin(qrUrl, key)
    }

    /**
     * 轮询扫码状态。成功时从响应头 `Set-Cookie` 里取登录凭证并落 [authStore]。
     *
     * 状态码是 `data.code` 而不是顶层 `code`(顶层恒 0):86101 未扫码 / 86090 已扫码
     * 待确认 / 86038 二维码失效 / 0 成功。成功响应同时带回 `refresh_token`,
     * 这里不存 —— 我们不需要续期,过期后重新扫码即可,少存一份凭证少一处泄露面。
     */
    suspend fun qrcodePoll(qrcodeKey: String): QrPoll = withContext(Dispatchers.IO) {
        val url = "https://passport.bilibili.com/x/passport-login/web/qrcode/poll?qrcode_key=$qrcodeKey"
        val resp = getRaw(url) ?: return@withContext QrPoll(QrPoll.State.ERROR, "network")
        val root = resp.second ?: return@withContext QrPoll(QrPoll.State.ERROR, "parse")
        val data = root.optJSONObject("data") ?: return@withContext QrPoll(QrPoll.State.ERROR, "data")
        when (data.optInt("code", -1)) {
            86101 -> QrPoll(QrPoll.State.WAITING)
            86090 -> QrPoll(QrPoll.State.SCANNED)
            86038 -> QrPoll(QrPoll.State.EXPIRED)
            0 -> {
                val cookie = cookieFromSetCookie(resp.third)
                if (cookie.isBlank()) return@withContext QrPoll(QrPoll.State.ERROR, "no-cookie")
                val profile = navProfile(cookie)
                val mid = profile?.first?.takeIf { it.isNotBlank() }
                    ?: cookie.split(';').map { it.trim() }
                        .firstOrNull { it.startsWith("DedeUserID=") }
                        ?.substringAfter('=')?.substringBefore('&') ?: ""
                if (mid.isBlank()) return@withContext QrPoll(QrPoll.State.ERROR, "no-mid")
                authStore?.save(cookie, mid, profile?.second ?: "", profile?.third ?: "")
                Logger.i(TAG, "login ok mid=$mid uname=${profile?.second ?: ""}")
                QrPoll(QrPoll.State.SUCCESS)
            }
            else -> QrPoll(QrPoll.State.WAITING)
        }
    }

    /**
     * 我关注的人。`x/relation/followings` 匿名回 `-101 账号未登录`,必须带登录 Cookie;
     * `ps` 上限 50,`pn` 从 1 开始。只取自己(`vmid = 当前登录 mid`)。
     */
    suspend fun fetchFollowings(pn: Int = 1, ps: Int = 50): FollowingsPage? = withContext(Dispatchers.IO) {
        val mid = authStore?.currentMid() ?: return@withContext null
        val url = "$API/relation/followings?vmid=$mid&pn=$pn&ps=$ps&order=desc"
        val data = getJson(url, withAuth = true)?.optJSONObject("data") ?: return@withContext null
        val arr = data.optJSONArray("list") ?: return@withContext null
        val users = ArrayList<BiliUser>(arr.length())
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val m = o.optString("mid")
            if (m.isBlank()) continue
            users.add(BiliUser(m, o.optString("uname"), https(o.optString("face")), o.optString("sign")))
        }
        Logger.i(TAG, "followings pn=$pn count=${users.size} total=${data.optInt("total", users.size)}")
        FollowingsPage(users, data.optInt("total", 0))
    }

    /**
     * 某位 UP 主的一页投稿(按发布时间倒序,每页 30 条)。
     *
     * **必须带 WBI 签名**:不带时 `-352 风控校验失败` 或 HTTP 412(见类注释与 [BilibiliWbi])。
     * 签名后匿名即可用,不需要登录 Cookie。412 是间歇性的 ⇒ 外层最多重试 3 次、
     * 每次重新签名(换 `wts`);key 也可能轮换,失败一次就清掉 [mixinKey] 缓存。
     *
     * 投稿列表里没有「充电专属」标记(那要逐条 `view`),所以这里**不逐条过滤** ——
     * 点开充电视频时由 [resolvePlayback] / 播放层按原路径提示「播不了」,不在这里
     * 多打 30 个 view 请求。
     */
    suspend fun fetchUpVideos(mid: String, pn: Int = 1): List<Episode>? = withContext(Dispatchers.IO) {
        if (mid.isBlank()) return@withContext null
        var root: JSONObject? = null
        for (attempt in 0 until 3) {
            val key = ensureMixinKey() ?: break
            val query = BilibiliWbi.sign(
                mapOf(
                    "mid" to mid, "pn" to pn.toString(), "ps" to "30",
                    "order" to "pubdate", "platform" to "web", "web_location" to "1550101"
                ), key
            )
            root = getJson("$API/space/wbi/arc/search?$query")
            if (root != null) break
            if (attempt == 0) mixinKey = null
            delay(700L * (attempt + 1))
        }
        val vlist = root?.optJSONObject("data")?.optJSONObject("list")?.optJSONArray("vlist")
            ?: return@withContext null
        val out = ArrayList<Episode>(vlist.length())
        for (i in 0 until vlist.length()) {
            val o = vlist.optJSONObject(i) ?: continue
            val bvid = o.optString("bvid")
            if (bvid.isBlank()) continue
            out.add(
                Episode(
                    // 与搜索结果同形(一个视频一条),这样同一个视频从搜索进来和从 UP 主页
                    // 进来留的是同一条历史、同一份缓存 —— 别再引入第三种 id 形态。
                    id = "$SCHEME:search:$bvid",
                    title = stripTags(o.optString("title")),
                    description = stripTags(o.optString("description")),
                    audioUrl = videoUri(bvid),
                    artworkUrl = https(o.optString("pic")),
                    podcastTitle = o.optString("author"),
                    durationSec = parseLength(o.optString("length")),
                    pubDate = date(o.optLong("created", 0L)),
                    feedUrl = videoUri(bvid)
                )
            )
        }
        Logger.i(TAG, "up videos mid=$mid pn=$pn count=${out.size}")
        out
    }

    /**
     * 关注动态流一页(所有关注 UP 的最新投稿,按时间倒序)。
     *
     * 比「遍历关注列表逐个拉投稿」省一个量级的请求:关注几百人时逐个拉会直接撞风控。
     * 同样要 WBI 签名 + 登录 Cookie。1.1.9 起带 `offset` 翻页:响应里的 `data.offset`
     * 是下一页游标、`data.has_more` 表示是否还有;以前只拉第一页,用户只能看到最新十几条。
     * 失败返回 null,由 UI 保留已有列表并给重试,不要把失败当成「没有更多」。
     */
    suspend fun fetchFollowingFeedPage(offset: String = ""): FollowingFeedPage? = withContext(Dispatchers.IO) {
        if (authStore?.cookieHeader() == null) return@withContext null
        var root: JSONObject? = null
        for (attempt in 0 until 3) {
            val key = ensureMixinKey() ?: break
            val params = LinkedHashMap<String, String>()
            params["type"] = "video"
            params["page"] = "1"
            if (offset.isNotBlank()) params["offset"] = offset
            val query = BilibiliWbi.sign(params, key)
            root = getJson("$API/polymer/web-dynamic/v1/feed/all?$query", withAuth = true)
            if (root != null) break
            if (attempt == 0) mixinKey = null
            delay(700L * (attempt + 1))
        }
        val data = root?.optJSONObject("data") ?: return@withContext null
        val items = data.optJSONArray("items") ?: return@withContext null
        val out = parseFeedItems(items)
        val nextOffset = data.optString("offset", "")
        val hasMore = data.optInt("has_more", 0) != 0 || data.optBoolean("has_more", false)
        Logger.i(TAG, "following feed count=${out.size} hasMore=$hasMore offset=${nextOffset.take(12)}")
        FollowingFeedPage(out, nextOffset, hasMore && nextOffset.isNotBlank() && nextOffset != offset)
    }

    /** 关注动态单页解析。抽成 internal 是为了单测钉住 `modules.module_dynamic.major.archive` 这层。 */
    internal fun parseFeedItems(items: org.json.JSONArray): List<Episode> {
        val out = ArrayList<Episode>(items.length())
        for (i in 0 until items.length()) {
            val item = items.optJSONObject(i) ?: continue
            val modules = item.optJSONObject("modules") ?: continue
            val author = modules.optJSONObject("module_author")
            val major = modules.optJSONObject("module_dynamic")?.optJSONObject("major") ?: continue
            val archive = major.optJSONObject("archive") ?: continue
            val bvid = archive.optString("bvid")
            if (bvid.isBlank()) continue
            out.add(
                Episode(
                    id = "$SCHEME:search:$bvid",
                    title = stripTags(archive.optString("title")),
                    description = stripTags(archive.optString("desc")),
                    audioUrl = videoUri(bvid),
                    artworkUrl = https(archive.optString("cover")),
                    podcastTitle = author?.optString("name") ?: "",
                    durationSec = parseLength(archive.optString("duration_text")),
                    pubDate = date(author?.optLong("pub_ts", 0L) ?: 0L),
                    feedUrl = videoUri(bvid)
                )
            )
        }
        return out
    }

    /** 兼容旧调用:只取第一页的条目。新 UI 走 [fetchFollowingFeedPage]。 */
    suspend fun fetchFollowingFeed(offset: String = ""): List<Episode> =
        fetchFollowingFeedPage(offset)?.items ?: emptyList()

    /** 取并缓存 WBI 的 mixinKey(见 [BilibiliWbi])。nav 未登录回 code=-101 但 `wbi_img` 照发。 */
    private suspend fun ensureMixinKey(): String? {
        val cached = mixinKey
        if (cached != null && System.currentTimeMillis() - mixinKeyAt < 6 * 3600_000L) return cached
        synchronized(wbiLock) {
            val again = mixinKey
            if (again != null && System.currentTimeMillis() - mixinKeyAt < 6 * 3600_000L) return again
            val root = getJsonOnce("$API/web-interface/nav")
            val img = root?.optJSONObject("data")?.optJSONObject("wbi_img") ?: return null
            val key = BilibiliWbi.mixinKey(
                BilibiliWbi.keyOf(img.optString("img_url")),
                BilibiliWbi.keyOf(img.optString("sub_url"))
            )
            if (key.length != 32) return null
            mixinKey = key
            mixinKeyAt = System.currentTimeMillis()
            return key
        }
    }

    /** 需要读响应头(Set-Cookie)的请求:回 `(状态码, JSON, Set-Cookie 列表)`。 */
    private fun getRaw(url: String, withAuth: Boolean = false): Triple<Int, JSONObject?, List<String>>? = try {
        val req = Request.Builder()
            .url(url)
            .header("User-Agent", UA)
            .header("Referer", REFERER)
            .apply { if (withAuth) authStore?.cookieHeader()?.let { header("Cookie", it) } }
            .build()
        client.newCall(req).execute().use { r ->
            val body = r.body?.string()
            val json = if (!body.isNullOrBlank()) runCatching { JSONObject(body) }.getOrNull() else null
            Triple(r.code, json, r.headers.values("Set-Cookie"))
        }
    } catch (e: Exception) {
        Logger.w(TAG, "raw http error")
        null
    }

    /** 每个 `Set-Cookie` 取分号前那段 `name=value`,拼成请求头形态。 */
    private fun cookieFromSetCookie(headers: List<String>): String {
        val out = ArrayList<String>(headers.size)
        for (h in headers) {
            val first = h.substringBefore(';').trim()
            if (first.contains('=')) out.add(first)
        }
        return out.joinToString("; ")
    }

    /** 用登录 Cookie 问一次 `nav`,拿 `(mid, uname, face)`。失败回 null(登录仍算成功)。 */
    private fun navProfile(cookie: String): Triple<String, String, String>? = try {
        val req = Request.Builder()
            .url("$API/web-interface/nav")
            .header("User-Agent", UA)
            .header("Referer", REFERER)
            .header("Cookie", cookie)
            .build()
        client.newCall(req).execute().use { r ->
            val body = r.body?.string()
            val data = if (!body.isNullOrBlank()) JSONObject(body).optJSONObject("data") else null
            if (data == null) null
            else Triple(data.optString("mid"), data.optString("uname"), https(data.optString("face")))
        }
    } catch (e: Exception) {
        null
    }

    /** 时长字符串:`"mm:ss"` 或 `"hh:mm:ss"`,解析失败回 0。 */
    private fun parseLength(raw: String): Long {
        val parts = raw.trim().split(':')
        return when (parts.size) {
            2 -> (parts[0].toLongOrNull() ?: 0L) * 60 + (parts[1].toLongOrNull() ?: 0L)
            3 -> (parts[0].toLongOrNull() ?: 0L) * 3600 +
                (parts[1].toLongOrNull() ?: 0L) * 60 + (parts[2].toLongOrNull() ?: 0L)
            else -> 0L
        }
    }

    // ---------------------------------------------------------------- 播放前解析

    /**
     * `bilibili://audio/<bvid>/<cid>` → 一条**已经探通**的音频直链 + 这一 P 的真实时长。
     *
     * 失败返回 null,由调用方走播放页那条错误状态行 —— 不要在这里重试:
     * 播放器的重投由 [com.yuyin.reverb.playback.PlayerController] 统一管,
     * 两处各自重试会变成「用户在等,两边都在等」。
     *
     * @return 可直接交给播放器的地址与这一段的长秒数;解析不出来(下架、地区、风控)时为 null
     */
    suspend fun resolvePlayback(audioUrl: String): ResolvedStream? = withContext(Dispatchers.IO) {
        // 搜索结果的 audioUrl 是 `bilibili://video/<bvid>`(那时还拿不到 cid)。
        // 用户直接在搜索结果里点播放走的就是这个分支 —— 这里必须自己补一次 view,
        // 否则表现是「搜索结果点播放永远失败」,而列表看起来完全正常。
        //
        // 顺带接住 view 里那条**准确的**分 P 时长:搜索接口给多 P 视频的是整条总和,
        // 而这里只播 P1(见 [ResolvedStream] 的注释)。
        var hint = 0L
        val (bvid, cid) = parseAudioUri(audioUrl) ?: run {
            val id = videoIdOf(audioUrl) ?: return@withContext null
            val first = view(id)?.episodes?.firstOrNull() ?: return@withContext null
            hint = first.durationSec
            parseAudioUri(first.audioUrl) ?: return@withContext null
        }
        val key = "$bvid:$cid"
        val now = System.currentTimeMillis()
        val cached = tracks[key]?.takeIf { it.expiresAt > now }
        val fetched = if (cached == null) fetchCandidates(bvid, cid)?.also {
            tracks[key] = Track(it.urls, it.expiresAt, it.durationSec)
            // 缓存条数不设上限没有意义:用户在听的那几集才可能被重试,而条目本身很小。
            if (tracks.size > 64) tracks.clear()
            com.yuyin.reverb.util.Logger.i(TAG, "resolve candidates=${it.urls.size} ttlMin=${(it.expiresAt - now) / 60000}")
        } else null
        val urls = cached?.urls ?: fetched?.urls
        if (urls == null) {
            com.yuyin.reverb.util.Logger.w(TAG, "resolve failed bvid=$bvid cid=$cid")
            return@withContext null
        }
        // 直链接口没给时长时退到 view 那条(它同样是「这一 P」的口径);都没有就留 0,
        // 由调用方保留原元数据 —— 不猜。
        val durationSec = (cached?.durationSec ?: fetched?.durationSec ?: 0L).takeIf { it > 0 } ?: hint

        // 从游标处开始**逐个探通**:实测排第一的 PCDN 节点会回 503(见类注释第 3 条)。
        // 探测只用 1 字节的 Range,代价是一次 RTT;不探的代价是用户点开一集没反应。
        //
        // 每个候选的码都打出来(三端同口径,见 H225):只记「全失败」时,探针本身坏掉
        // 与节点真的不给流在日志里长得一样。
        val start = (cursor[key] ?: 0) % urls.size
        cursor[key] = (start + 1) % urls.size
        val codes = ArrayList<Int>(urls.size)
        for (i in urls.indices) {
            val candidate = urls[(start + i) % urls.size]
            val code = probe(candidate)
            codes.add(code)
            if (code == 200 || code == 206) {
                com.yuyin.reverb.util.Logger.i(TAG, "probe ok #$i code=$code" + if (i > 0) " fell back" else "")
                return@withContext ResolvedStream(candidate, durationSec)
            }
            com.yuyin.reverb.util.Logger.w(TAG, "probe #$i code=$code")
        }
        // 全部探不通也让第一条去试:探测本身可能被网络抖动误伤,
        // 而播放器至少还会走一次自动重投(见 PlaybackController 的重试口径)。
        com.yuyin.reverb.util.Logger.w(TAG, "all candidates probe failed, using #0 codes=$codes")
        urls.firstOrNull()?.let { ResolvedStream(it, durationSec) }
    }

    private class Candidates(val urls: List<String>, val expiresAt: Long, val durationSec: Long)

    private suspend fun fetchCandidates(bvid: String, cid: Long): Candidates? {
        val data = getJson("$API/player/playurl?bvid=$bvid&cid=$cid&fnval=16&fnver=0&fourk=0")
            ?.optJSONObject("data") ?: return null
        val audio = data.optJSONObject("dash")?.optJSONArray("audio")
            ?: return null
        if (audio.length() == 0) return null
        // 取码率最高的一条。匿名也能拿到全部三档(30216/30232/30280,实测),
        // 所以「匿名只有默认码率」那条调研结论在本端不成立。
        var best: JSONObject? = null
        for (i in 0 until audio.length()) {
            val o = audio.optJSONObject(i) ?: continue
            if (best == null || o.optLong("bandwidth") > best.optLong("bandwidth")) best = o
        }
        val track = best ?: return null
        val urls = ArrayList<String>(3)
        track.optString("baseUrl").takeIf { it.isNotBlank() }?.let(urls::add)
        track.optJSONArray("backupUrl")?.let { bu ->
            for (i in 0 until bu.length()) bu.optString(i).takeIf { it.isNotBlank() }?.let(urls::add)
        }
        if (urls.isEmpty()) return null
        // 这一段(这个 cid)的真实时长:`dash.duration` 是秒,`timelength` 是毫秒;
        // 实测两者一致(`BV1MN4dewEQZ` P1:1127 / 1126143)。优先取秒,免得四舍五入。
        val durationSec = data.optJSONObject("dash")?.optLong("duration", 0L)?.takeIf { it > 0 }
            ?: (data.optLong("timelength", 0L) / 1000L)
        return Candidates(urls, expiryOf(urls.first()), durationSec)
    }

    /**
     * 直链里的 `deadline`(十进制 epoch 秒)就是失效时刻。解析不出来时按
     * 「2 小时后」保守估 —— 那个数是实测出来的:三次请求里 `deadline - now` 都是 7200 秒。
     */
    private fun expiryOf(url: String): Long {
        val deadline = url.substringAfter("deadline=", "").substringBefore('&').toLongOrNull()
        val now = System.currentTimeMillis()
        if (deadline == null) return now + 90L * 60 * 1000
        val at = deadline * 1000
        // 提前 5 分钟作废:拿着一条还剩 20 秒的链接去起播,等于必然失败一次。
        return if (at - now > 10 * 60 * 1000) at - 5 * 60 * 1000 else now + 60 * 1000
    }

    /**
     * 1 字节 Range 探活,**返回状态码**;拿不到(超时 / 连接失败)回 0,由调用方按 200/206 判通
     * —— 503/403 都说明这个节点这会儿不给流。
     *
     * 回码不回 Bool 是为了日志能读出「节点给了什么」(见 H225)。本端这条路本身没中那个坑
     * —— OkHttp 的 `execute()` 自己就带码,macOS 用的是 `URLSession` 的 async 便利方法。
     */
    private fun probe(url: String): Int = try {
        val req = Request.Builder()
            .url(url)
            .header("User-Agent", UA)
            .header("Referer", REFERER)
            .header("Range", "bytes=0-0")
            .build()
        client.newCall(req).execute().use { resp ->
            // 有些 CDN 对 HEAD/小 Range 回 200 + 整个 body,所以这里必须 close 而不是读完
            resp.code
        }
    } catch (e: Exception) {
        com.yuyin.reverb.util.Logger.w(TAG, "probe exception ${e.javaClass.simpleName}: ${e.message}")
        0
    }

    // ---------------------------------------------------------------- 底层

    /**
     * 取一次 `buvid3` / `buvid4` 并留在 [cookie] 里。**这是 `view` 现在能不能用的前置条件**(H236)。
     *
     * 2026-10-31 现场:用户装了最新包,点搜索结果仍然一句「这一集暂时播不了」。日志里
     * `view failed` 全配着 `http 412`,而同一条视频 3 秒后又成功了一次 ⇒ 视频没问题,
     * 是接口在被风控。同一台手机、同一个出口做受控实验(Chrome 里只换请求头):
     *
     * | 请求头 | `view` |
     * |---|---|
     * | Chrome UA,无 Cookie | 412 |
     * | iPhone UA,无 Cookie | 412 |
     * | 两者任一 + buvid3/buvid4 | 200 |
     *
     * UA 不是变量,**Cookie 是**。`x/frontend/finger/spi` 自己**不拦匿名请求**(实测 200),
     * 所以先取它、再拿回下发的两个值当 Cookie 用。10-28 那次「view 不需要 Cookie」的结论
     * 只对当时的网络成立 —— 同一份代码从一个被风控盯上的出口出去就是另一回事。
     *
     * ⚠️ **只给 `view` 带,别给搜索带**(同一天的第二个发现)。第一版是"所有请求一律带",
     * 结果搜索当场变成 `v_voucher` 软拦、零条;同一台手机上的 curl 与 Chrome 用**同一组
     * 请求头**(iPhone UA + Referer + 同一份 buvid)却都是 20 条 ⇒ 变量不是 Cookie 本身,
     * 是「OkHttp 指纹 + 浏览器式 Cookie」这个组合被搜索接口盯上了。所以带上它的判据是
     * **端点**而不是"顺手":`view` 不带就 412,搜索带了就零条。见 [getJson] 的 `withCookie`。
     *
     * `synchronized` 是必要的:搜索一进来就是 20 条并发的 `isCharging`,不锁会同时发 20 次 spi。
     * 失败(超时 / 接口变了)就照旧不带 Cookie 发,让调用方按原来的路径失败 ——
     * 这里多一层错误处理只会把真正的失败原因埋掉。
     */
    private fun ensureCookie() {
        if (cookie != null) return
        synchronized(cookieLock) {
            if (cookie != null) return
            val data = getJsonOnce("$API/frontend/finger/spi")?.optJSONObject("data") ?: return
            val b3 = data.optString("b_3")
            val b4 = data.optString("b_4")
            if (b3.isEmpty()) return
            cookie = if (b4.isEmpty()) "buvid3=$b3" else "buvid3=$b3; buvid4=$b4"
        }
    }

    /**
     * 接口族的统一 GET。**网络层快速失败补一次**(见 H233)。
     *
     * 一次瞬时的拒连不该被判成「这一集播不了」:2026-10-31 的同形现场在鸿蒙那台
     * (`view` 在 14 / 17ms 里被网络栈拒掉),而 H232 已经把「解析失败」改成不提交、
     * 只提示一句 ⇒ 用户点几次几次播不了,看起来像功能坏了。
     *
     * 三个边界:
     *  - **只在快失败时补**:超过 [RETRY_FAST_MS] 的失败通常是真的超时,再等一轮只会让
     *    「播放页转圈」翻倍;
     *  - **`code≠0` 不补**:那是接口在说话(下架 / 风控),再来一次不会变;
     *  - 重试的这一次也受 [API_TIMEOUT_MS] 约束,失败后照样回 null,由播放层提示。
     *
     * [withCookie] 默认关:**搜索带上它反而被软拦**(见 [ensureCookie] 与 H236),
     * 所以只有需要它的那两条 `view` 调用显式传 true。
     */
    private suspend fun getJson(url: String, withCookie: Boolean = false, withAuth: Boolean = false,
                                ua: String = UA): JSONObject? {
        ensureCookie()
        for (attempt in 0 until 2) {
            val startedAt = System.currentTimeMillis()
            val json = getJsonOnce(url, withCookie, withAuth, ua)
            if (json != null) {
                val code = json.optInt("code", 0)
                if (code != 0) {
                    com.yuyin.reverb.util.Logger.w(TAG, "api code=$code msg='${json.optString("message")}'")
                    return null
                }
                return json
            }
            val elapsed = System.currentTimeMillis() - startedAt
            if (attempt == 1 || elapsed >= RETRY_FAST_MS) return null
            com.yuyin.reverb.util.Logger.w(
                TAG,
                "retry after fast failure elapsed=${elapsed}ms endpoint=${com.yuyin.reverb.util.Logger.endpoint(url)}"
            )
            delay(RETRY_DELAY_MS)
        }
        return null
    }

    /** 单次请求:非 200 / 空体 / 传输异常都回 null,是否补一次由 [getJson] 决定。 */
    private fun getJsonOnce(url: String, withCookie: Boolean = false, withAuth: Boolean = false,
                            ua: String = UA): JSONObject? = try {
        val req = Request.Builder()
            .url(url)
            .header("User-Agent", ua)
            // Referer 对这个接口族**不是统一要求**,而是按端点分:
            //  - 搜索(type)**缺了就被风控软拦** —— 回 code=0 + `data:{"v_voucher":…}` + 零条,
            //    看起来"没搜到"(见类注释第 4 条);
            //  - view 现在**还要 Cookie**(见 [ensureCookie] 与 H236),只带 Referer 会 412。
            // 所以这里一律带上:省掉"哪个接口要哪个不要"的分叉,也少一条被当异常客户端的理由。
            .header("Referer", REFERER)
            // Cookie 反过来**不能一律带**:搜索带上就是 v_voucher(见 [ensureCookie])。
            // withAuth 只给「必须登录」的端点(关注列表 / 动态流),登录 Cookie 与匿名 buvid
            // 二选一 —— 不混拼,省得哪天又出现"某个端点讨厌多一个键"。
            .apply {
                if (withAuth) authStore?.cookieHeader()?.let { header("Cookie", it) }
                else if (withCookie) cookie?.let { header("Cookie", it) }
            }
            .build()
        client.newCall(req).execute().use { resp ->
            val body = resp.body?.string()
            if (!resp.isSuccessful || body.isNullOrBlank()) {
                com.yuyin.reverb.util.Logger.w(
                    TAG,
                    "http ${resp.code} endpoint=${com.yuyin.reverb.util.Logger.endpoint(url)}"
                )
                null
            } else {
                JSONObject(body)
            }
        }
    } catch (e: Exception) {
        com.yuyin.reverb.util.Logger.e(
            TAG,
            "http error endpoint=${com.yuyin.reverb.util.Logger.endpoint(url)}",
            e
        )
        null
    }

    /** 封面/头像是 `http://` 或协议相对的 `//host/…`,统一升 https:明文在两端都会被拦。 */
    private fun https(url: String): String = when {
        url.startsWith("//") -> "https:$url"
        url.startsWith("http://") -> "https://" + url.removePrefix("http://")
        else -> url
    }

    /** 搜索结果里的标题夹着 `<em class="keyword">`,展示前必须去掉。 */
    private fun stripTags(s: String): String =
        s.replace(Regex("<[^>]*>"), "")
            .replace("&nbsp;", " ").replace("&lt;", "<")
            .replace("&gt;", ">").replace("&quot;", "\"")
            .replace("&#39;", "'").replace("&amp;", "&")
            .trim()

    private fun date(epochSec: Long): String {
        if (epochSec <= 0) return ""
        return Instant.ofEpochSecond(epochSec).toString()
    }

    private fun enc(s: String): String = URLEncoder.encode(s, "UTF-8")
}
