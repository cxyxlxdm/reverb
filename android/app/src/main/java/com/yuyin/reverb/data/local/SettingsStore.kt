package com.yuyin.reverb.data.local

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

/**
 * 应用设置：主题模式(0 跟随系统/1 浅色/2 深色)、字号倍率、配色索引、
 * 是否允许蜂窝下载、是否开启订阅更新提醒。全部持久化并以 StateFlow 暴露。
 */
class SettingsStore(context: Context) {
    private val prefs = context.getSharedPreferences("reverb_settings", Context.MODE_PRIVATE)

    // 本机权限决定不随设置备份迁移。系统授权后以实际权限为准。
    var microphoneDeclined: Boolean
        get() = prefs.getBoolean("microphone_declined", false)
        set(value) { prefs.edit().putBoolean("microphone_declined", value).apply() }

    // 本机引导完成后不因清理历史而重新出现。
    private val _guideCompleted = MutableStateFlow(prefs.getBoolean("guide_completed", false))
    val guideCompleted: StateFlow<Boolean> = _guideCompleted

    fun completeGuide() {
        prefs.edit().putBoolean("guide_completed", true).apply()
        _guideCompleted.value = true
    }

    val themeMode = MutableStateFlow(prefs.getInt("theme_mode", 0)) // 未手选主题时随系统明暗切换
    val fontScale = MutableStateFlow(prefs.getFloat("font_scale", 1.0f))
    val accentIndex = MutableStateFlow(prefs.getInt("accent_index", 0))
    val allowCellularDownload = MutableStateFlow(prefs.getBoolean("cellular_dl", false))
    // 默认**关**:隐私政策写明「仅在你主动开启『订阅更新提醒』时征求你的同意」,
    // 默认开就等于没经用户主动开启便去要通知权限,两者不能同时成立。
    val updatesEnabled = MutableStateFlow(prefs.getBoolean("updates_enabled", false))
    val defaultSpeed = MutableStateFlow(prefs.getFloat("default_speed", 1.0f))
    val skipBackSec = MutableStateFlow(prefs.getInt("skip_back", 10))
    val skipForwardSec = MutableStateFlow(prefs.getInt("skip_fwd", 30))
    val language = MutableStateFlow(prefs.getString("language", "") ?: "") // "" = 跟随系统
    val spectrumEnabled = MutableStateFlow(prefs.getBoolean("spectrum_enabled", false)) // 真实频谱(需录音权限),默认关
    /**
     * 逐字稿功能开关(默认**开**,与 macOS 一致)。
     *
     * 它只管**要不要显示播放页第三页**;真正能不能本机识别取决于包里有没有引擎
     * (`AsrFactory.HAS_ENGINE`)。合并前大陆商店那份没有引擎,那个渠道的设置页里连这一项都不显示,
     * 于是这个值形同虚设,也不影响"有官方稿的集照样出第三页"(见 H205)。
     */
    val transcriptLanguage = MutableStateFlow(
        prefs.getString("transcript_language", "").orEmpty().takeIf { it in TRANSCRIPT_LANGUAGES }.orEmpty()
    )
    val transcriptionEnabled = MutableStateFlow(prefs.getBoolean("transcription_enabled", true))
    // 沿用旧入口开关，已废弃的精简模式不参与判断。随心听模式独立保存。
    val radioEnabled = MutableStateFlow(prefs.getBoolean("radio_enabled", true))
    /** 投播(默认**开**):播放页顶栏那颗接收端选择器。关掉即隐藏入口,已连上的会话当场断开。 */
    val stampShortcut = MutableStateFlow(prefs.getBoolean("player_stamp_shortcut", false))
    val castEnabled = MutableStateFlow(prefs.getBoolean("cast_enabled", true))
    /** 局域网同步(默认**开**):设置里的「局域网同步」入口。关掉即隐藏入口并收起已打开的面板。 */
    val lanSyncEnabled = MutableStateFlow(prefs.getBoolean("lan_sync_enabled", true))
    /**
     * 三方内容目录与封面(默认**开**):同时控制播客榜单、随包种子与三方封面。
     * 2026-12-04 起不再向应用商店提交包,当初为合规默认关掉内置目录的理由已不存在,
     * 默认值翻成 true、与其它三端一致;开关保留,老用户已存的值仍沿用。
     * 关键词搜索与用户主动粘贴的 RSS / 视频链接不属于这个开关的裁剪范围。
     */
    val resumePreview = MutableStateFlow(prefs.getBoolean("resume_preview", true))

    fun setResumePreview(enabled: Boolean) {
        prefs.edit().putBoolean("resume_preview", enabled).apply()
        resumePreview.value = enabled
    }

    val thirdPartyContentEnabled = MutableStateFlow(prefs.getBoolean("third_party_content_enabled", true))
    /**
     * 逐字高亮(默认开)。它管两件事:
     * - 界面:当前句是**逐字**上色,还是整句一个颜色;
     * - 本机识别:whisper 要不要额外算 DTW 词级时间戳 —— 那会**多花约 70% 时间**
     *   (冷机实测 1 小时音频 11 分钟 vs 6.5 分钟)。
     *
     * 合并前两个渠道都有这个开关但**含义不同**(商店那份没有识别引擎,它只影响
     * 「发布方提供的逐字稿」怎么渲染,那种稿本来就带词级时间,开着零代价;完整版要为此多算一遍),
     * 副标题因此按渠道各写一份。现在只有一份包,副标题留的是完整版那一句(见 H205)。
     */
    val wordHighlight = MutableStateFlow(prefs.getBoolean("word_highlight", true))
    val contextualRadio = MutableStateFlow(prefs.getBoolean("contextual_radio", false)) // 播客随心听模式:false 随机 / true 情境,默认随机
    val subsGrid = MutableStateFlow(prefs.getBoolean("subs_grid", false)) // 订阅排列:false 列表(一行一个)/ true 宫格,默认列表
    /**
     * 播放模式的**回落值**:0 顺序 / 1 单曲循环 / 2 随机。
     * 两个用途 —— ① 老版本"全局一份"时代存的就是这个键,升级后它成为每一列的**起点**;
     * ② 没有列身份的起播(发现页 / 历史行 / 迷你条 / 单曲播放)用它。
     *
     * ⚠️ 1 这个位置 2026-09-28 之前是「列表循环」,含义换成了「单曲循环」而**存的数没变**
     * (见 `PlayMode` 的注释与 H118)。
     *
     * 这里只存 **ordinal**(枚举本体在 `playback/PlayerController.PlayMode`),
     * 免得数据层反向依赖播放层。新增模式**只能加在枚举末尾**。
     */
    val playModeDefault = MutableStateFlow(prefs.getInt("play_mode", 0))

    /**
     * **每一列自己的**播放模式:key = `playQueue` 的那个 tag
     * ("inbox" / "fav" / "dl" / 频道主页的 "podcast:<feedUrl,缺图链接时用频道名>"),value = ordinal。
     *
     * 2026-09-28 从"全局一份"改成"按列一份":用户实测「在最新里切了随机,收藏里也变随机」
     * 之后判定模式属于**这一列怎么播**,不属于"我怎么听"(见 H119)。
     * 没存过的列回落到 [playModeDefault],所以升级当天各列的起点就是用户原本设的那个值。
     *
     * 为什么存成 `tag=ordinal` 的 StringSet 而不是拼一个大字符串:tag 里带 `:` 与 `/`,
     * feedUrl 里还可能出现 `=` 与 `,` —— **一条一个 entry**,才不会被 URL 里的分隔符拆坏。
     *
     * ⚠️ 解析按**最后一个** `=` 切,不是第一个:频道列的 tag 就是 feedUrl,而 URL 的 query
     * 里带 `=` 很常见(`?feed=abc`)。按第一个切会把键切成半截、后缀也因带 `=` 而解析不出数字,
     * 于是**这一列的设置读不回来、静默回落到默认**(写进去还在,读不出来 —— 最难查的那种)。
     * value 恒为纯数字,所以"最后一个 `=` 之后要能解析成 Int"是足够强的判据;
     * 真出现不合这个格式的条目就整条丢(等价于没设过)。
     *
     * 已知残留:退订之后这一列的条目不会自动清(一条几字节,且重新订阅还能接上原设置)。
     * **这是决定,不是待办**(理由记在 H119):三端的读点都只是**按 tag 取那一格**
     * (Android 起播时把整表复制进内存后按 tag 查、鸿蒙同义、macOS 逐条转成 PlayMode 后按 tag 查),
     * 没有任何一处把"表里有这个键"当成"还在订阅"。清它反而丢掉"重新订阅接上原模式"这份好处。
     * 别再当 bug 翻出来。
     */
    private val _playModeByTag = MutableStateFlow(readPlayModeMap())
    val playModeByTag: StateFlow<Map<String, Int>> = _playModeByTag

    private fun readPlayModeMap(): Map<String, Int> =
        (prefs.getStringSet("play_mode_map", emptySet()) ?: emptySet())
            .mapNotNull { e ->
                val i = e.lastIndexOf('=')
                if (i <= 0) return@mapNotNull null
                e.substring(0, i) to (e.substring(i + 1).toIntOrNull() ?: return@mapNotNull null)
            }.toMap()

    /** 写某一列的模式。**空 tag 不写这张表** —— 它表示"没有列身份",走 [setPlayModeDefault]。
     *  这条分流不是防御性摆设:表里的 `""` 一旦有值就会和回落键打架,两处各存一份、读的时候不知听谁。*/
    fun setPlayModeFor(tag: String, v: Int) {
        if (tag.isEmpty()) return setPlayModeDefault(v)
        if (_playModeByTag.value[tag] == v) return
        val next = _playModeByTag.value + (tag to v)
        prefs.edit().putStringSet("play_mode_map", next.entries.map { "${it.key}=${it.value}" }.toSet()).apply()
        _playModeByTag.value = next
    }

    /**
     * 是否已同意**当前版本**的隐私政策。
     *
     * **在同意之前不得初始化任何可能读取系统网络信息的组件** ——媒体库(media3)与
     * WorkManager 内部都会调 ConnectivityManager.getActiveNetworkInfo(),应用市场
     * 把它判定为「获取 SSID」,且要求必须在用户同意之后才可发生。
     * 详见 MainActivity 与 ReverbApp 里的门控。
     *
     * 存的是**已同意的政策版本号**而不是布尔:政策有实质性变更时(新增网络访问点、
     * 新增权限、改变数据用途…),按合规惯例应重新征求同意。把 [PRIVACY_VERSION] +1
     * 即可让所有用户再看一次同意页。
     */
    val privacyAccepted = MutableStateFlow(loadPrivacyAccepted())

    private fun loadPrivacyAccepted(): Boolean {
        val v = prefs.getInt("privacy_version", 0)
        if (v > 0) return v >= PRIVACY_VERSION
        // 兼容早期版本:那时只存了布尔 privacy_accepted。视为已同意版本 1。
        if (prefs.getBoolean("privacy_accepted", false)) {
            prefs.edit().putInt("privacy_version", 1).apply()
            return 1 >= PRIVACY_VERSION
        }
        return false
    }

    fun setThemeMode(v: Int) { prefs.edit().putInt("theme_mode", v).apply(); themeMode.value = v }
    fun setFontScale(v: Float) { prefs.edit().putFloat("font_scale", v).apply(); fontScale.value = v }
    fun setAccentIndex(v: Int) { prefs.edit().putInt("accent_index", v).apply(); accentIndex.value = v }
    fun setAllowCellularDownload(v: Boolean) { prefs.edit().putBoolean("cellular_dl", v).apply(); allowCellularDownload.value = v }
    fun setUpdatesEnabled(v: Boolean) { prefs.edit().putBoolean("updates_enabled", v).apply(); updatesEnabled.value = v }
    fun setDefaultSpeed(v: Float) { prefs.edit().putFloat("default_speed", v).apply(); defaultSpeed.value = v }
    fun setSkipBackSec(v: Int) { prefs.edit().putInt("skip_back", v).apply(); skipBackSec.value = v }
    fun setSkipForwardSec(v: Int) { prefs.edit().putInt("skip_fwd", v).apply(); skipForwardSec.value = v }
    fun setLanguage(tag: String) { prefs.edit().putString("language", tag).apply(); language.value = tag }
    fun setSpectrumEnabled(v: Boolean) { prefs.edit().putBoolean("spectrum_enabled", v).apply(); spectrumEnabled.value = v }
    fun setTranscriptLanguage(tag: String) {
        if (tag !in TRANSCRIPT_LANGUAGES) return
        prefs.edit().putString("transcript_language", tag).apply()
        transcriptLanguage.value = tag
    }

    fun setTranscriptionEnabled(v: Boolean) { prefs.edit().putBoolean("transcription_enabled", v).apply(); transcriptionEnabled.value = v }
    fun setRadioEnabled(v: Boolean) { prefs.edit().putBoolean("radio_enabled", v).apply(); radioEnabled.value = v }
    fun setStampShortcut(v: Boolean) {
        prefs.edit().putBoolean("player_stamp_shortcut", v).apply()
        stampShortcut.value = v
    }
    fun setCastEnabled(v: Boolean) { prefs.edit().putBoolean("cast_enabled", v).apply(); castEnabled.value = v }
    fun setLanSyncEnabled(v: Boolean) { prefs.edit().putBoolean("lan_sync_enabled", v).apply(); lanSyncEnabled.value = v }
    fun setThirdPartyContentEnabled(v: Boolean) {
        prefs.edit().putBoolean("third_party_content_enabled", v).apply()
        thirdPartyContentEnabled.value = v
        onThirdPartyContentChanged?.invoke(v)
    }
    fun setWordHighlight(v: Boolean) { prefs.edit().putBoolean("word_highlight", v).apply(); wordHighlight.value = v }
    fun setContextualRadio(v: Boolean) { prefs.edit().putBoolean("contextual_radio", v).apply(); contextualRadio.value = v }
    fun setSubsGrid(v: Boolean) { prefs.edit().putBoolean("subs_grid", v).apply(); subsGrid.value = v }
    fun setPlayModeDefault(v: Int) { prefs.edit().putInt("play_mode", v).apply(); playModeDefault.value = v }

    /**
     * 同意当前版本的隐私政策。
     * 用 commit() 而非 apply():紧接着就要启动此前被门控的组件,不能容忍异步写还没落盘。
     */
    fun acceptPrivacy() {
        prefs.edit().putInt("privacy_version", PRIVACY_VERSION).commit()
        privacyAccepted.value = true
    }

    companion object {
        val TRANSCRIPT_LANGUAGES = listOf("", "zh-CN", "en", "ja", "ko", "yue")
        /** 开关变化时让在途目录请求与封面投播元数据立即失效;由应用容器注入。 */
        var onThirdPartyContentChanged: ((Boolean) -> Unit)? = null

        /**
         * 四档字号**倍率**。从 `ui/screens/SettingsScreen.kt` 下移到数据层,原因是
         * `BackupManager` 也要用它:跨端备份里字号有 `fontScale`(倍率,契约)和
         * `fontIndex`(下标,旧鸿蒙那份本地格式)两种写法,读对方来的备份要在两者之间换算,
         * 而这个换算是**数据层的口径**,不该让数据层反过来 import 一个 UI 文件里的私有常量。
         *
         * ⚠️ 这四个数与鸿蒙 `theme/Theme.ets` 的 `FONT_SCALES` **必须逐项相同**。
         * 倍率是无量纲的,不参与"外壳按 1vp≈1.18dp 换算"那一套(见 H122 的口径区分);
         * 两端取不同数的话,设置页两边都显示「小」而实际字号不同,且谁都不报错。
         */
        val FONT_SCALES = listOf(0.85f, 1.0f, 1.15f, 1.3f)

        /// 倍率 → 档位下标,取最近的一档(外部备份给的数未必正好落在某档上)。
        fun fontIndexFor(scale: Float): Int {
            var best = 1
            var diff = Float.MAX_VALUE
            FONT_SCALES.forEachIndexed { i, s ->
                val d = kotlin.math.abs(s - scale)
                if (d < diff) { diff = d; best = i }
            }
            return best
        }

        /// 下标 → 倍率,越界夹到端点(备份是外部输入)。
        fun scaleForFontIndex(index: Int): Float =
            FONT_SCALES[index.coerceIn(0, FONT_SCALES.lastIndex)]

        /**
         * 隐私政策版本。**政策有实质性变更时把这个数 +1**,所有用户会再看一次同意页。
         *
         * 什么算"实质性变更":新增/变更网络访问地址、新增权限、改变数据的收集或用途、
         * 新增会外发数据的功能。纯措辞润色不必 +1。
         *
         * 变更历史:
         *   1 = 首个版本(2026-08)。含:无后端服务、本地存储项、网络访问地址(发布方 RSS /
         *       官网推荐清单 / 可选的公开检索接口)、网络状态权限与 SSID 说明、权限清单。
         *   2 = 2026-10(随 1.0.5)。新增网络访问地址(GitHub 公开发布页接口 api.github.com 及其
         *       资产下载)、新增权限 REQUEST_INSTALL_PACKAGES、同意页多一段「应用内更新」自述。
         *       ⚠️ 这三样**当时只在自分发完整版**:商店渠道那一段是空串、包里也没有那项权限,所以
         *       商店用户重看的同意页与上一版逐字相同。版本号没做成按渠道不同的常量:自述文档
         *       (privacy.html)两个渠道都变了,而商店渠道本身正等整体收口(见 ROADMAP),
         *       为一次性的重问引入两套版本号更容易漂。
         *       ⚠️ **2026-10-18 两 flavor 合成一份包**(H205)之后这段前提变了:那三样现在进唯一的包,
         *       所有用户看到的都是同一份自述。上面的记的是当时为什么只有一个版本号 —— 不改写。
         *   3 = 2026-10-29(随 1.0.6)。新增网络访问地址:视频站公开接口 `api.bilibili.com`、
         *       它的内容分发网络(`*.bilivideo.com` / `*.bilivideo.cn` 等,含第三方 CDN 节点)、
         *       封面图地址与短链 `b23.tv`;同意页多一段「视频链接」自述。
         *       ⚠️ 与「应用内更新」那次一样,这是**新功能 + 新地址**两件事同时发生,纯措辞润色不构成 +1。
         *       **1.0.7 的直播流没有 +1**:它不引入任何有名有姓的第三方 —— 请求的就是用户
         *       自己粘贴的那条流地址,与「粘 RSS」同一类,同意页正文第一段已写明
         *       「直接请求发布方或托管方」。所以只改自述(docs/PRIVACY.md 与 privacy.html),不重问。
         *   4 = 未发版(私有订阅)。不引入新的网络地址,但**新增一类本机保存、并随请求发出去的
         *       数据**:用户为某个源输入的用户名与密码(HTTP Basic),只发给该源自己的主机。
         *       这是"改变数据的收集或用途",按上面的口径要 +1。同意页多一段「私有订阅」。
         *       ⚠️ macOS/iOS 那一侧此时已因「桌面补上应用内更新」停在 4,本轮一起到 5 ——
         *       同一个功能在四端都有,不该一端重问、一端不重问(见 Stores.swift 的说明)。
         *       **局域网同步没有再加一档**:它与私有订阅同在 1.0.8、都还没发出去,用户会在同一次
         *       重看里读到两段。它新增的是本机监听端口与「发给用户自己配对的另一台设备」,
         *       不是新的第三方地址,同意页多一段「局域网同步」。鸿蒙版没有这个功能,不加那一段。
         *   5 = 未发版(跨设备播放交接,2026-11-15)。同步配对之后,页面不关闭期间会把
         *       **当前这一集**的标题、封面与音频地址、播放位置、播放态与倍速发给对端 ——
         *       这是一类新的、离开本机的数据(不属于原来自述的那六个备份分区),所以 +1。
         *       它没有新增加密连接、没有新的第三方地址,同意页只在「局域网同步」那一段里补一句。
         *       同轮的 macOS/iOS 从 5 到 6、鸿蒙从 4 到 5,四端一起重问(见 Stores.swift / SettingsStore.ets)。
         *   6 = 未发版(1.0.9 直播电台 + 投播)。两件事:新增一个**第三方目录地址**
         *       `radio-browser.info`(搜索词发给它,与 apple/fyyd/gpodder 同一类公开目录);
         *       投播会把同一 Wi-Fi 下某台设备的地址拿来做 HTTP/SOAP 与音频直传,并在
         *       Android 17 上首次查找时请求「本地网络」权限(那条权限 1.0.8 已为局域网同步声明,
         *       这一轮多了一个使用者)。同意页多一段「直播电台与投播」。
         *       同轮 macOS/iOS 6 → 7、鸿蒙 5 → 6。
         *   7 = 未发版(1.1.0 搜索历史 + 语音搜索)。**既有权限多了一个使用者**:麦克风
         *       (RECORD_AUDIO 此前只为播放页「真实频谱」声明,这一轮语音搜索也用它),
         *       同意页「真实频谱」那一段不动,另起一段「搜索历史与语音搜索」写清两者:
         *       搜索历史(最近搜过的词,最多 20 条)只存本机、不进备份、不进局域网同步、
         *       不上传,可单条删除或一键清空;语音搜索只在用户点按麦克风时录音,
         *       识别在本机离线完成,录音只活在内存里、用完即丢。
         *       同轮鸿蒙 6 → 7、macOS/iOS 7 → 8。
         *   8 = 未发版(1.1.1)。新增网络访问地址:开发者只读静态下载镜像
         *       `cxyxl.cn/reverb/downloads/releases.json` 与同域安装包直链(GitHub 降为兜底),
         *       以及第三方转接源 `rssgen.podwise.ai` / 音频 CDN `media.xyzcdn.net`
         *       (部分内置精选节目的原始 feed 无法直接读取时才使用)。按口径 +1,
         *       同意页的「联网时」与「应用内更新」两段同步改写。同轮鸿蒙 7 → 8、
         *       macOS/iOS 8 → 9。
         *   9 = 未发版(1.1.1 小宇宙源兼容,2026-12-04)。新增解析服务 `cgi.getpodcast.xyz`:
         *       小宇宙的公开地址 `feed.xyzfm.space` 被平台拦成 302 时,把这个**公开地址**
         *       交给它换出可访问的 `rssgen.podwise.ai` 地址(只收到公开地址,不收到账号、
         *       标识符、订阅列表或收听内容)。同意页「搜索与三方内容」一段补写这一句。
         *       (9 与 10 这两档的说明原先漏记在这里,2026-12-08 补上 —— 代码与提交记录
         *       `1076b54` 里有,注释里没有,属于本仓库最典型的"改了一半"。)
         *   10 = 未发版(1.1.1,2026-12-05)。**不是新增能力,是纠正对外口径**:
         *       自有镜像(cxyxl.cn)成为唯一正式更新服务,GitHub 只作为镜像异常时的内部降级,
         *       同意页与隐私政策同步改写。政策文本有实质变更 ⇒ 四端一起重问。
         *       同轮鸿蒙 9 → 10、macOS/iOS 10 → 11。
         *   11 = 未发版(1.1.2)。**语音识别模型改为按需下载**(`docs/ON-DEMAND-ASSETS.md`):
         *       安装包里不再有 228 MB 的模型,首次使用「生成转录」或语音搜索时,从
         *       `cxyxl.cn/reverb/models/asr-sensevoice-int8/v1/` 下载一次。这是**既有域名的
         *       新用途**(下载可执行模型的二进制),也是"改变数据的用途",按口径 +1。
         *       请求只有 `GET` 一个静态文件与可选的 `Range` 头,不携带账号、标识符、
         *       订阅列表或收听内容;模型只进不出,不上传任何东西。
         *       同意页「离线语音转文字」一段整段改写(原来写的是"随包的 SenseVoiceSmall 模型")。
         *       同轮鸿蒙 10 → 11、macOS/iOS 11 → 12 —— 政策文本是同一份,四端一起重问。
         *   12 = 未发版(1.1.4)。**关联 B 站账号**:扫码登录成功后把视频站的登录 Cookie
         *        (`SESSDATA` 等)存进本机 `bilibili_auth.json`,不进备份 / 导出 / 日志;
         *        新增登录域名 `passport.bilibili.com`,关注 / 动态 / 投稿请求带这份 Cookie。
         *        同意页新增「B 站账号关联」一段,隐私政策同步。同轮鸿蒙 11 → 12、
         *        macOS / iOS 12 → 13 —— 政策文本四端共用一份。
         *   13 = 未发版(1.1.7)。**端侧翻译模型按需下载**(`docs/ON-DEVICE-TRANSLATION.md`):
         *        安装包里只有推理引擎,中英双向的 Opus-MT 模型(每方向约 246 MB)不随包,
         *        首次翻译某个语言对时从 `cxyxl.cn/reverb/models/translate-opus-mt-{en,zh}-en/v1/`
         *        下载一次;请求只有 `GET` 与可选的 `Range` 头,不携带账号、标识符或逐字稿内容,
         *        逐字稿原文与译文都不离开设备。这是**既有域名的新用途**(下载另一类模型二进制),
         *        按口径 +1;同意页新增「端侧离线翻译」一段。
         *        同轮鸿蒙 13 → 14、macOS / iOS 14 → 15 —— 政策文本四端共用一份。
         *
         *   18 = 未发版(1.1.10)。在线音乐:向 Audius 请求分类/关键词/曲目,
         *        向 music.163.com 及其接口域请求网易云曲目；网页会话使用 Cookie。
         *        同轮 macOS / iOS 17 → 18。
         *   19 = 未发版(1.1.10)。**网易云改用余音原生播放器取流**:新增
         *        `interface.music.163.com` 的播放地址请求；扫码登录成功后可把
         *        `MUSIC_U` / `__csrf` 登录 Cookie 存进本机 `netease_auth.json`
         *        (不进备份 / 导出 / 日志),仅发给网易云用于取流。未登录仍只播放免费整曲。
         *        同意页与隐私政策同步改写。同轮 macOS / iOS 18 → 19。
         *
         * 改这个数之后**必须重新打包**,并同步更新 docs/PRIVACY.md 与 reverb/privacy.html。
         */
        // 20 增加本机音乐播放历史，最近 200 首，可单独清空。
        // 21 网易云登录后预览收藏与歌单、本机关注歌手。
        // 22 网易云展开时读取公开分类，按需使用登录凭证获取推荐。
        // 23 打开网易云歌词时按曲目编号匿名请求同步歌词。
        const val PRIVACY_VERSION = 23
    }
}
