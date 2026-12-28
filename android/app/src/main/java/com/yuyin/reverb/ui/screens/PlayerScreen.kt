package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowDropDown
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.CastConnected
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Description
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.ui.graphics.asImageBitmap
import com.yuyin.reverb.ui.share.Moment
import kotlinx.coroutines.CancellationException
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.EditNote
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.sp
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.core.content.ContextCompat
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.BuildConfig
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.cast.CastController
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.GuideEpisode
import com.yuyin.reverb.data.local.StampChange
import com.yuyin.reverb.data.model.TranscribedSegment
import com.yuyin.reverb.data.local.ChapterStore
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.playback.asr.AsrFactory
import com.yuyin.reverb.ui.components.Artwork
import com.yuyin.reverb.ui.components.InkWave
import com.yuyin.reverb.ui.components.formatTime
import com.yuyin.reverb.ui.components.rememberSpectrumState
import com.yuyin.reverb.ui.share.ShareCards
import com.yuyin.reverb.ui.share.rememberImageSaver
import com.yuyin.reverb.util.TranscriptExport
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.launch

@OptIn(ExperimentalFoundationApi::class, ExperimentalMaterial3Api::class)
@Composable
fun PlayerScreen(onBack: () -> Unit, onClose: () -> Unit, onOpenChannel: (Episode) -> Unit = {}, onOpenQueue: () -> Unit = {}) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val position by PlayerController.position.collectAsStateWithLifecycle()
    val duration by PlayerController.duration.collectAsStateWithLifecycle()
    val liveStream by PlayerController.liveStream.collectAsStateWithLifecycle()
    val speed by PlayerController.speed.collectAsStateWithLifecycle()
    val sleepRemaining by PlayerController.sleepRemainingMs.collectAsStateWithLifecycle()
    val sleepEnd by PlayerController.sleepEndOfEpisode.collectAsStateWithLifecycle()
    val playbackError by PlayerController.playbackError.collectAsStateWithLifecycle()

    val container = (LocalContext.current.applicationContext as ReverbApp).container
    // 离开逐字稿时收起搜索，导出菜单只在有稿件时出现。
    val transcriptSegments by container.transcriptStore.segments.collectAsStateWithLifecycle()
    var transcriptSearchOpen by remember { mutableStateOf(false) }
    // 「更多」菜单的展开态与长按提示已收进 PlayerMoreMenu 自己:
    // 放在这一层会让每次开菜单都重组整个播放页(含逐字稿的长列表),点开明显卡一下。
    val backSec by container.settingsStore.skipBackSec.collectAsStateWithLifecycle()
    val fwdSec by container.settingsStore.skipForwardSec.collectAsStateWithLifecycle()
    val favorites by container.favoriteStore.favorites.collectAsStateWithLifecycle()
    val hasNext by PlayerController.hasNext.collectAsStateWithLifecycle()
    val hasPrev by PlayerController.hasPrev.collectAsStateWithLifecycle()
    val spectrumEnabled by container.settingsStore.spectrumEnabled.collectAsStateWithLifecycle()
    val appContext = LocalContext.current.applicationContext
    val hasAudioPerm = remember {
        ContextCompat.checkSelfPermission(appContext, android.Manifest.permission.RECORD_AUDIO) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED
    }
    // 仅在开启真频谱、已授权且正在播放时采集,其余走程序化墨纹。
    // BuildConfig.SPECTRUM 是合规降级的备用闸(原先是渠道门控:商店那份恒 false,
    // 因为那个市场把录音列为敏感权限;2026-10-18 两 flavor 合成一份包,见 H205)。
    val spectrum by rememberSpectrumState(
        active = BuildConfig.SPECTRUM && spectrumEnabled && hasAudioPerm && isPlaying
    )

    // 试听结束后自动退回。保留退场画面直到动画结束，避免短暂显示「未在播放」。
    var showingGuide by androidx.compose.runtime.saveable.rememberSaveable {
        mutableStateOf(GuideEpisode.isGuide(current?.id))
    }
    LaunchedEffect(current?.id) {
        if (current == null && showingGuide) onBack()
        else showingGuide = GuideEpisode.isGuide(current?.id)
    }
    val episode = current ?: if (showingGuide) GuideEpisode.get(appContext) else null
    if (episode == null) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Text(stringResource(R.string.player_not_playing), color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        return
    }

    if (episode.isMusic) {
        MusicNowPlaying(episode, onBack, onClose)
        return
    }
    val isFavorite = favorites.any { it.id == episode.id }

    val stampShortcut by container.settingsStore.stampShortcut.collectAsStateWithLifecycle()
    val stamps by container.stampStore.stamps.collectAsStateWithLifecycle()
    val currentSeal = stamps.firstOrNull { it.episodeId == episode.id }?.seal
    var moment by remember { mutableStateOf<Moment?>(null) }
    val ctx = LocalContext.current
    /**
     * 投播(DLNA)。状态在应用级 [CastController] 里:弹层关掉、播放页收起,
     * 电视那边仍在播,所以界面只消费状态、不持有会话。
     */
    val castState by container.cast.state.collectAsStateWithLifecycle()
    // 聚合开关里的「投放」。关掉时入口整颗不出现(不是灰掉),已打开的弹层也当场收起;
    // 已连上的会话由设置页那边断开,这里不用再停一次。
    val castEnabled by container.settingsStore.castEnabled.collectAsStateWithLifecycle()
    var castOpen by remember { mutableStateOf(false) }
    LaunchedEffect(castEnabled) { if (!castEnabled) castOpen = false }
    val castPermMessage = stringResource(R.string.cast_need_network)
    // Android 17 起「本地网络」是运行时权限(与局域网同步同一条):不申请不会崩,
    // 但组播会被丢、设备一个都发现不到 —— 比报错更难查(见 manifest 那段注释)。
    val castPermLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) castOpen = true
        else Toast.makeText(ctx, castPermMessage, Toast.LENGTH_LONG).show()
    }
    // 换集就收尾:投出去的那一路没有跟随换集的能力,继续留着会让「界面 A、电视 B」。
    LaunchedEffect(episode.id) { container.cast.onEpisodeChanged(episode.id) }
    val saveImage = rememberImageSaver { container.settingsStore.thirdPartyContentEnabled.value }
    var sealDialogOpen by remember(episode.id) { mutableStateOf(false) }
    var stampChange by remember(episode.id) { mutableStateOf<StampChange?>(null) }
    LaunchedEffect(stampChange) {
        if (stampChange != null) {
            kotlinx.coroutines.delay(6000)
            stampChange = null
        }
    }
    /**
     * 批注弹层。**时间是按下那一刻的快照,不是跟随播放器的实时值**:
     * `position` 每 500ms 随 ticker 重算(PlayerController 的 ticker),而写一句话要十几秒 ——
     * 若弹层直接读 `position`,标题里的时间会在用户打字时一路往后走,
     * 保存下来的秒与看到的那一秒不是同一秒(功能名义上就是"记下这一秒",这正是它唯一的意义)。
     */
    var noteDialogOpen by remember { mutableStateOf(false) }
    var noteAtMs by remember { mutableStateOf(0L) }
    /**
     * 按下那一刻的**集**,和 `noteAtMs` 一起冻结。
     *
     * 只冻结时间不够:`episode` 来自 `PlayerController.current`,自动续播或手点下一集时它会变,
     * 而弹层还开着(写一句话要十几秒)。保存若读重组后的 `episode`,批注就挂到了**下一集**上,
     * 而标题里显示的还是上一集的那一秒 —— 时间对、集错,比两者都错更难被发现(见 A2-3#11)。
     */
    var noteEpisode by remember { mutableStateOf<Episode?>(null) }

    var dragging by remember { mutableStateOf(false) }
    var dragValue by remember { mutableStateOf(0f) }
    /**
     * 章节(podcast:chapters)。只有发布方给了章表才出现入口 —— 这一集没有章节时
     * 不摆一个点进去空着的按钮(与逐字稿"没稿就不出第三页"同一条口径)。
     *
     * 弹层里的列表只在用户点开时才取(见 `ChapterStore.load`),所以这里挂一次
     * `prepare` 把上一集的章表清掉即可;否则自动续播到下一集时,弹层一开先闪上一集的章。
     */
    val arcContext = LocalContext.current
    val arcPrefs = remember(arcContext) { arcContext.getSharedPreferences("chapter_view", 0) }
    var arcEnabled by remember { mutableStateOf(arcPrefs.getBoolean("cover", true)) }
    var chapterSheetOpen by remember { mutableStateOf(false) }
    val chapterState by container.chapterStore.state.collectAsStateWithLifecycle()
    LaunchedEffect(episode.id) { container.chapterStore.prepare(episode) }
    val chapters = (chapterState as? ChapterStore.State.Done)?.chapters.orEmpty()
    // 当前章:与逐字稿同一条「从后往前找第一个 startMs <= now」。章表已在解析侧保证单调
    val currentChapter = chapters.indexOfLast { it.startMs <= position }
    val sliderValue = if (dragging) dragValue else position.toFloat()
    val maxValue = if (duration > 0) duration.toFloat() else 1f
    /**
     * 直播流没有时间轴:进度条与两端时间换成一句 LIVE。
     *
     * 判据是 `isLive && duration <= 0` 而不是只看 isLive —— 用户粘进来的也可能是一个**有限**的
     * 音频文件,播放器一旦报出时长,进度条与快进快退就重新有意义,那时不该再装作是直播。
     *
     * **但「时长未知」在 HLS 直播上不成立**:Media3 会把播放列表窗口的长度当成时长报上来
     * (实测一路电台 `.m3u8` 报 `60000`),于是那一档退化成 `00:33 / 01:00`、永远走不完。
     * 所以再并上播放器自己的判词 [liveStream](`isCurrentMediaItemLive`)。见 H238。
     */
    val buffering by PlayerController.buffering.collectAsStateWithLifecycle()
    val err = playbackError?.takeIf { it.episodeId == episode.id }
    val liveNoTimeline = episode.hasLiveControls(duration, liveStream, err?.liveInterrupted == true)
    val reconnecting = liveNoTimeline && err?.liveInterrupted == true && err.retrying

    /**
     * 是否有第三页(逐字稿)。有引擎就跟设置开关走 ⇒ 任何一集都能转;
     * 没引擎(合并前商店那份,或以后把 `HAS_ENGINE` 降成 false)则**只有发布方给了逐字稿的那些集
     * 才出现第三页**(用户定的:没稿就别出空页)。
     */
    val transcriptEnabled by container.settingsStore.transcriptionEnabled.collectAsStateWithLifecycle()
    // 直播流不给第三页:逐字稿要么下载整段、要么转写整段,而直播没有"整段"这个边界 ——
    // 挂上去就是一个永远转不完、也永远不落盘的任务。
    // 1.1.6:B 站视频同样不给转录页 —— 视频音轨拿不到可转写的整段音频(解析失败/无音轨),
    // 用户点进去只会一直转不出来;播放页只保留封面与节目笔记两页。
    val isBilibiliVideo = com.yuyin.reverb.data.remote.BilibiliSource.isPseudo(episode.feedUrl) ||
        com.yuyin.reverb.data.remote.BilibiliSource.isPseudo(episode.audioUrl)
    val showTranscript = !liveNoTimeline && !isBilibiliVideo &&
        ((AsrFactory.HAS_ENGINE && transcriptEnabled) || episode.transcriptUrl.isNotBlank())
    val pageCount = if (liveNoTimeline) 1 else if (showTranscript) 3 else 2
    val speechLanguage by container.settingsStore.transcriptLanguage.collectAsStateWithLifecycle()
    val uiLanguage by container.settingsStore.language.collectAsStateWithLifecycle()
    val pagerState = rememberPagerState(pageCount = { pageCount })
    val pageScope = rememberCoroutineScope()
    LaunchedEffect(current?.id, pageCount) {
        transcriptSearchOpen = false
        if (pagerState.currentPage >= pageCount) pagerState.scrollToPage(0)
    }
    LaunchedEffect(pagerState.currentPage) {
        if (pagerState.currentPage != 2) transcriptSearchOpen = false
    }
    val transcriptActions = showTranscript && pagerState.currentPage == 2 && transcriptSegments.isNotEmpty()

    Column(
        Modifier
            .fillMaxSize()
            .padding(horizontal = 16.dp)
    ) {
        Row(
            Modifier.fillMaxWidth().padding(top = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            IconButton(onClick = onBack) {
                Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = stringResource(R.string.a11y_collapse_player))
            }
            Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                if (castEnabled) {
                    val openCast: () -> Unit = {
                        val needPerm = Build.VERSION.SDK_INT >= 37 &&
                            ContextCompat.checkSelfPermission(ctx.applicationContext, Manifest.permission.ACCESS_LOCAL_NETWORK) !=
                            PackageManager.PERMISSION_GRANTED
                        if (needPerm) castPermLauncher.launch(Manifest.permission.ACCESS_LOCAL_NETWORK)
                        else castOpen = true
                    }
                    val output = when (val state = castState) {
                        is CastController.State.Casting -> state.device.name
                        is CastController.State.Stopping -> stringResource(R.string.cast_stopping)
                        is CastController.State.StopFailed -> stringResource(R.string.cast_check_device, state.device.name)
                        else -> null
                    }
                    Row(
                        Modifier.clip(CircleShape)
                            .clickable(role = Role.Button, onClickLabel = stringResource(R.string.a11y_cast), onClick = openCast)
                            .heightIn(min = 48.dp).padding(horizontal = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        if (output != null) {
                            Icon(Icons.Rounded.CastConnected, null, Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
                            Spacer(Modifier.width(6.dp))
                        }
                        Text(
                            output ?: stringResource(R.string.player_local_output),
                            Modifier.weight(1f, fill = false), maxLines = 1, overflow = TextOverflow.Ellipsis,
                            color = if (output != null) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface,
                            style = MaterialTheme.typography.labelLarge
                        )
                        Icon(Icons.Rounded.ArrowDropDown, null, Modifier.size(20.dp))
                    }
                } else {
                    Text(stringResource(R.string.player_local_output), style = MaterialTheme.typography.labelLarge)
                }
            }
            key(episode.id) {
                PlayerMoreMenu(
                    episode = episode, onOpenQueue = onOpenQueue, onClose = onClose,
                    segments = if (transcriptActions) transcriptSegments else emptyList(),
                    stampShortcut = stampShortcut, stamped = currentSeal != null,
                    onOpenStamp = if (liveNoTimeline) null else ({ sealDialogOpen = true }),
                    onChangeShortcut = if (liveNoTimeline) null else container.settingsStore::setStampShortcut
                )
            }
        }

        // 横滑：封面 ↔ 节目笔记
        HorizontalPager(
            state = pagerState,
            modifier = Modifier
                .fillMaxWidth()
                .weight(1f)
        ) { page ->
            when (page) {
                0 -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    InkWave(
                        playing = isPlaying,
                        color = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.fillMaxSize(),
                        amplitudes = spectrum
                    )
                    Box(Modifier.size(260.dp)) {
                        Artwork(episode.artworkUrl, size = 260, corner = 24)
                        if (arcEnabled && !liveNoTimeline && episode.chaptersUrl.isNotBlank()) {
                            ChapterArc(episode, container.chapterStore, chapterState, position, duration)
                        }
                    }
                }
                1 -> ShownotesPage(episode)
                else -> TranscriptPane(
                    episode = episode,
                    store = container.transcriptStore,
                    speechLanguage = speechLanguage.ifEmpty { uiLanguage },
                    /**
                     * 本地音频**两级**:下载件优先,其次"播过即缓存"那一份(见 REVIEW-2026-10-25 中-3 ②)。
                     *
                     * 原先只看 `downloadStore`,于是**明明已经整集在机器上**的一集(听着是从缓存起播的),
                     * 转逐字稿时却要走网络重下一遍 —— 而那条路还要被蜂窝闸门拦(REVIEW 中-3 ① 新接的那道),
                     * 用户看到的就是"这集我能听,却转不了"。两级顺序与起播选源那一路完全一致
                     * (下载 > 缓存,见 `PlayerController.playEpisode`),口径不能在这儿分叉。
                     *
                     * 两级都过 `AudioCacheManager.localPath` / 文件存在性判断:账本可能比文件新
                     * (系统清理、用户手动删过),把不存在的路径交给转写等于白跑一趟网络。
                     */
                    localPath = container.downloadStore.get(episode.id)?.localPath
                        ?.takeIf { java.io.File(it).exists() }
                        ?: com.yuyin.reverb.playback.AudioCacheManager.localPath(episode.id),
                    engine = container.asrEngine,
                    active = pagerState.currentPage == 2,
                    searching = transcriptSearchOpen,
                    onSearchingChange = { transcriptSearchOpen = it }
                )
            }
        }

        if (!liveNoTimeline) PlayerPageTabs(current = pagerState.currentPage, count = pageCount) { page ->
            pageScope.launch {
                if (page < pagerState.pageCount) pagerState.animateScrollToPage(page)
            }
        }
        Spacer(Modifier.height(4.dp))
        Text(
            episode.title,
            style = MaterialTheme.typography.titleLarge,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onBackground,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth()
        )
        if (!liveNoTimeline) {
            Spacer(Modifier.height(6.dp))
            // 频道名:有 feedUrl 时可点,跳转频道主页(随机电台尤其有用)
            val canOpenChannel = episode.feedUrl.isNotBlank()
            Text(
                episode.podcastTitle,
                style = MaterialTheme.typography.bodyMedium,
                color = if (canOpenChannel) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .fillMaxWidth()
                    .then(
                        if (canOpenChannel)
                            Modifier.clickable { onOpenChannel(episode) }
                        else Modifier
                    )
            )
        }

        /**
         * 播放出错状态行(挂在频道名与进度条之间)。
         *
         * 为什么必须有这一行:流式播放断网后播放器进 `STATE_IDLE`,而界面**什么都没变** ——
         * 进度线冻住、按播放键像没反应,用户只能杀掉 App(见 REVIEW-2026-10-25 中-1)。
         * 数据层那份 [PlayerController.playbackError] 10-25 就接好了,当时故意没挂:
         * 五语字符串不能凭空塞没翻译的中文串。这一批补的就是文案。
         *
         * 判据是「**错的还是当前这一集**」:换集后上一集的失败要继续不显示 ——
         * 与自动重投那条同一个闸门(`errorRetryEpisodeId`),两处口径不能分叉。
         *
         * ⚠️ 用屏幕文字而不是 Toast:Toast 对 `uiautomator dump` 不可见,装机验收取不到证据
         * (本仓库的取证口径,见 docs/TROUBLESHOOTING.md 里 H133 那轮)。
         */
        if (!liveNoTimeline && err != null) {
            Text(
                text = if (err.retrying) stringResource(R.string.player_err_retrying, err.retriesUsed)
                    else stringResource(R.string.player_err_failed),
                color = MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodyMedium,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().padding(top = 10.dp)
                    .clickable(enabled = !err.retrying) { PlayerController.retryNow() }
            )
        }

        /**
         * 章节入口(只在发布方给了章表时出现;直播没有时间轴,自然也没有章节)。
         *
         * 显示**当前章标题**而不是"章节"两个字:它在播放时本身就是有用的信息,
         * 也让"点这里能跳章"这件事看得出来(主色可点样式)。
         */
        val showChapters = !liveNoTimeline && episode.chaptersUrl.isNotBlank()
        if (showChapters) {
            Spacer(Modifier.height(4.dp))
            TextButton(
                onClick = { chapterSheetOpen = true },
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(
                    text = chapters.getOrNull(currentChapter)?.title
                        ?: stringResource(R.string.player_chapters),
                    style = MaterialTheme.typography.labelLarge,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }

        Row(
            Modifier.fillMaxWidth().padding(top = 4.dp).heightIn(min = 48.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            if (!liveNoTimeline) SpeedChip(speed)
            Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                SleepChip(sleepRemaining, sleepEnd && !liveNoTimeline, allowEnd = !liveNoTimeline)
            }
            if (!liveNoTimeline) FavoriteButton(
                favorited = isFavorite,
                onToggle = { container.favoriteStore.toggle(episode) }
            )
        }
        if (liveNoTimeline) {
            val status = when {
                err?.liveInterrupted == true && err.retrying -> stringResource(R.string.player_err_live_reconnecting, err.retriesUsed)
                err?.liveInterrupted == true -> stringResource(R.string.player_err_live_interrupted)
                buffering -> stringResource(R.string.live_connecting)
                isPlaying -> stringResource(R.string.live_on_air)
                else -> stringResource(R.string.live_paused)
            }
            Box(Modifier.fillMaxWidth().heightIn(min = 48.dp), contentAlignment = Alignment.Center) {
                if (err?.liveInterrupted == true && !reconnecting) {
                    TextButton(onClick = { PlayerController.reconnectLive() }) { Text(status) }
                } else {
                    Text(status, style = MaterialTheme.typography.labelLarge,
                        color = if (isPlaying) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        } else {
            val notes by container.noteStore.notes.collectAsStateWithLifecycle()
            val marks = remember(notes, chapters, episode.id, duration) {
                val rows = notes.filter { it.episode.id == episode.id && it.episode.audioUrl == episode.audioUrl }
                    .map { AudioMark(it.positionMs, it.text, true) }
                (rows + chapters.map { AudioMark(it.startMs.toLong(), it.title, false) })
                    .filter { it.ms in 0..duration }.sortedBy { it.ms }
            }
            if (marks.isNotEmpty() && duration > 0) {
                androidx.compose.runtime.key(episode.id) {
                    MarkedTrack(marks, duration, position) { ms ->
                        if (PlayerController.current.value?.id == episode.id) PlayerController.seekTo(ms)
                    }
                }
            } else Slider(
                value = sliderValue.coerceIn(0f, maxValue),
                onValueChange = { dragging = true; dragValue = it },
                onValueChangeFinished = {
                    PlayerController.seekTo(dragValue.toLong())
                    dragging = false
                },
                valueRange = 0f..maxValue,
                colors = SliderDefaults.colors(
                    thumbColor = MaterialTheme.colorScheme.primary,
                    activeTrackColor = MaterialTheme.colorScheme.primary,
                    inactiveTrackColor = MaterialTheme.colorScheme.outline
                )
            )
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(
                    formatTime(sliderValue.toLong()),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Text(
                    formatTime(duration),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }

        Spacer(Modifier.height(20.dp))
        // 主控制行:上一集 · 快退 · 播放 · 快进 · 下一集
        // 直播流只留中间那颗播放键:它没有可跳的时间轴,也没有"下一集"可去(播完不续播,
        // 见 PlayerController 的 STATE_ENDED 分支)。
        Row(
            Modifier
                .fillMaxWidth()
                .padding(bottom = 12.dp),
            horizontalArrangement = Arrangement.SpaceEvenly,
            verticalAlignment = Alignment.CenterVertically
        ) {
            if (!liveNoTimeline) {
                PrevNextButton(next = false, enabled = hasPrev) { PlayerController.previous() }
                SkipButton(seconds = backSec, forward = false) { PlayerController.skipBackward() }
            }
            if (liveNoTimeline && (reconnecting || buffering)) {
                androidx.compose.material3.Button(
                    colors = actionButtonColors(),
                    onClick = { PlayerController.cancelLiveReconnect() },
                    modifier = Modifier.padding(vertical = 14.dp).heightIn(min = 48.dp)
                ) { Text(stringResource(if (reconnecting) R.string.live_cancel_reconnect else R.string.action_cancel)) }
            } else Surface(
                shape = CircleShape,
                color = MaterialTheme.colorScheme.primaryContainer,
                modifier = Modifier
                    .size(76.dp)
                    .clip(CircleShape)
            ) {
                IconButton(onClick = { PlayerController.togglePlayPause() }, modifier = Modifier.fillMaxSize()) {
                    Icon(
                        if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        contentDescription = stringResource(if (isPlaying) R.string.a11y_pause else R.string.a11y_play),
                        tint = MaterialTheme.colorScheme.onPrimaryContainer,
                        modifier = Modifier.size(40.dp)
                    )
                }
            }
            if (!liveNoTimeline) {
                SkipButton(seconds = fwdSec, forward = true) { PlayerController.skipForward() }
                PrevNextButton(next = true, enabled = hasNext) { PlayerController.next() }
            }
        }

        if (!liveNoTimeline) Row(
            Modifier
                .fillMaxWidth()
                .padding(bottom = 12.dp),
            horizontalArrangement = Arrangement.SpaceEvenly,
            verticalAlignment = Alignment.Top
        ) {
            PlayerAction(
                icon = Icons.Rounded.Share,
                label = stringResource(R.string.clip_share),
                a11yLabel = stringResource(R.string.clip_share),
                onClick = {
                    val own = container.noteStore.notes.value.filter {
                        it.episode.id == episode.id && it.episode.audioUrl == episode.audioUrl
                    }.map { it.text }
                    moment = Moment(episode, position, container.subscriptionStore.subscriptions.value, own) {
                        container.feedAuthStore.headerForUrl(it) != null
                    }
                }
            )
            PlayerAction(
                icon = Icons.Rounded.EditNote,
                label = stringResource(R.string.action_note),
                a11yLabel = stringResource(R.string.action_note),
                onClick = { noteAtMs = position; noteEpisode = episode; noteDialogOpen = true }
            )
            if (!stampShortcut) {
                PlayerAction(
                    icon = Icons.AutoMirrored.Rounded.QueueMusic,
                    label = stringResource(R.string.queue_title),
                    a11yLabel = stringResource(R.string.a11y_queue),
                    onClick = onOpenQueue
                )
            } else PlayerAction(
                icon = Icons.Rounded.Verified,
                label = stringResource(R.string.action_stamp),
                a11yLabel = stringResource(if (currentSeal != null) R.string.stamp_edit else R.string.action_stamp),
                tint = if (currentSeal != null) MaterialTheme.colorScheme.primary
                else MaterialTheme.colorScheme.onSurfaceVariant,
                onClick = { sealDialogOpen = true }
            )
        }
    }

    moment?.let { snapshot ->
        MomentPreview(snapshot, onSave = saveImage, onDismiss = { moment = null })
    }

    if (chapterSheetOpen) {
        ChapterSheet(
            episode = episode,
            store = container.chapterStore,
            arcEnabled = arcEnabled,
            setArc = { arcEnabled = it; arcPrefs.edit().putBoolean("cover", it).apply() },
            positionMs = position,
            onSeek = { ms ->
                PlayerController.seekTo(ms.toLong())
                chapterSheetOpen = false
            },
            onDismiss = { chapterSheetOpen = false }
        )
    }

    stampChange?.takeIf { !sealDialogOpen && it.saved.seal == currentSeal }?.let { change ->
        androidx.compose.ui.window.Popup(alignment = Alignment.TopCenter) {
            Surface(
                modifier = Modifier.padding(top = 64.dp),
                shape = RoundedCornerShape(24.dp),
                color = MaterialTheme.colorScheme.inverseSurface,
                shadowElevation = 4.dp
            ) {
                Row(Modifier.padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.stamp_saved, change.saved.seal))
                    Spacer(Modifier.width(12.dp))
                    TextButton(onClick = {
                        container.stampStore.undo(change)
                        stampChange = null
                    }) { Text(stringResource(R.string.action_undo), color = MaterialTheme.colorScheme.inversePrimary) }
                }
            }
        }
    }

    if (sealDialogOpen) {
        SealDialog(
            current = currentSeal,
            onPick = { seal ->
                stampChange = container.stampStore.set(
                    episode.id, seal, episode.title, episode.podcastTitle, System.currentTimeMillis()
                )
                sealDialogOpen = false
            },
            onRemove = { stampChange = null; container.stampStore.remove(episode.id); sealDialogOpen = false },
            onDismiss = { sealDialogOpen = false }
        )
    }

    // 保存路径用的是 `noteTarget`(按下那一刻的集),不是 `episode`。
    // `!= null` 那个判断只是给智能转换用 —— 两个字段在同一句里一起写,弹层开着就一定有值。
    val noteTarget = noteEpisode
    if (noteDialogOpen && noteTarget != null) {
        NoteDialog(
            atMs = noteAtMs,
            onSave = { text ->
                container.noteStore.add(noteTarget, noteAtMs, text, System.currentTimeMillis())
                noteDialogOpen = false
            },
            onDismiss = { noteDialogOpen = false }
        )
    }

    if (castOpen && castEnabled) {
        CastDialog(cast = container.cast, episode = episode, onDismiss = { castOpen = false })
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChapterSheet(
    episode: Episode,
    store: ChapterStore,
    arcEnabled: Boolean,
    setArc: (Boolean) -> Unit,
    positionMs: Long,
    onSeek: (Int) -> Unit,
    onDismiss: () -> Unit
) {
    ModalBottomSheet(onDismissRequest = onDismiss) {
        val state by store.state.collectAsStateWithLifecycle()
        // 点开就取。缓存在 store 里,反复开合不会重复下载
        LaunchedEffect(episode.id) { store.load(episode) }

        Text(
            stringResource(R.string.player_chapters),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp)
        )
        Row(Modifier.fillMaxWidth().padding(horizontal = 24.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.arc_switch), Modifier.weight(1f))
            androidx.compose.material3.Switch(checked = arcEnabled, onCheckedChange = setArc)
        }
        when (val s = state) {
            ChapterStore.State.Idle, ChapterStore.State.Loading -> Box(
                Modifier
                    .fillMaxWidth()
                    .height(160.dp),
                contentAlignment = Alignment.Center
            ) { CircularProgressIndicator() }

            ChapterStore.State.Empty -> Text(
                stringResource(R.string.chapters_empty),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 24.dp, vertical = 24.dp)
            )

            // 失败态给的是**再点一次**,不是一个空列表 —— 网络抖一下不该让这一集"没有章节"
            ChapterStore.State.Failed -> TextButton(
                onClick = { store.load(episode) },
                modifier = Modifier.padding(horizontal = 12.dp)
            ) { Text(stringResource(R.string.chapters_failed)) }

            is ChapterStore.State.Done -> {
                val chapters = s.chapters
                val current = chapters.indexOfLast { it.startMs <= positionMs }
                Column(
                    Modifier
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState())
                ) {
                    chapters.forEachIndexed { index, c ->
                        val active = index == current
                        Row(
                            Modifier
                                .fillMaxWidth()
                                .selectable(selected = active, role = Role.Button) { onSeek(c.startMs) }
                                .padding(horizontal = 16.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.Top
                        ) {
                            Spacer(Modifier.padding(top = 2.dp, end = 9.dp)
                                .size(3.dp, 16.dp)
                                .background(if (active) MaterialTheme.colorScheme.secondary else Color.Transparent, CircleShape))
                            Text(
                                formatTime(c.startMs.toLong()),
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                                color = MaterialTheme.colorScheme.onSurface,
                                modifier = Modifier.padding(end = 12.dp)
                            )
                            Text(
                                c.title,
                                style = MaterialTheme.typography.bodyMedium,
                                fontWeight = if (active) FontWeight.SemiBold else null,
                                color = MaterialTheme.colorScheme.onSurface,
                                modifier = Modifier.weight(1f)
                            )
                        }
                    }
                    Spacer(Modifier.height(24.dp))
                }
            }
        }
    }
}

@Composable
private fun ShownotesPage(episode: Episode) {
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(vertical = 8.dp)
    ) {
        Text(
            stringResource(R.string.shownotes),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onBackground
        )
        Spacer(Modifier.height(10.dp))
        Text(
            episode.description.ifBlank { stringResource(R.string.shownotes_empty) },
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun PlayerPageTabs(current: Int, count: Int, onSelect: (Int) -> Unit) {
    val labels = listOf(R.string.player_cover_tab, R.string.player_notes_tab, R.string.set_transcription)
    Row(
        Modifier.fillMaxWidth().selectableGroup(),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically
    ) {
        repeat(count) { page ->
            val selected = page == current
            val ink = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
            Box(
                Modifier.weight(1f).heightIn(min = 48.dp)
                    .selectable(selected, role = Role.Tab, onClick = { onSelect(page) }),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    stringResource(labels[page]), style = MaterialTheme.typography.labelLarge,
                    fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
                    color = ink, textAlign = TextAlign.Center,
                    modifier = Modifier.padding(vertical = 8.dp)
                )
                if (selected) {
                    Box(Modifier.align(Alignment.BottomCenter).padding(bottom = 4.dp)
                        .size(width = 20.dp, height = 3.dp).background(ink, CircleShape))
                }
            }
        }
    }
}

/** 播放器更多菜单。逐字稿导出只出现在有稿件的页面。 */
@Composable
internal fun PlayerMoreMenu(
    episode: Episode,
    onOpenQueue: () -> Unit,
    onClose: () -> Unit,
    segments: List<TranscribedSegment> = emptyList(),
    stampShortcut: Boolean = false,
    stamped: Boolean = false,
    onOpenStamp: (() -> Unit)? = null,
    onChangeShortcut: ((Boolean) -> Unit)? = null
) {
    var expanded by remember { mutableStateOf(false) }
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()

    fun export(format: TranscriptExport.Format) {
        expanded = false
        scope.launch {
            shareTranscript(ctx, episode, segments, format) {
                Toast.makeText(ctx, R.string.transcript_export_failed, Toast.LENGTH_SHORT).show()
            }
        }
    }

    @Composable
    fun action(label: Int, icon: androidx.compose.ui.graphics.vector.ImageVector, onClick: () -> Unit) {
        DropdownMenuItem(
            text = { Text(stringResource(label)) },
            leadingIcon = { Icon(icon, null) },
            onClick = { expanded = false; onClick() }
        )
    }

    Box {
        IconButton(onClick = { expanded = true }) {
            Icon(Icons.Rounded.MoreVert, contentDescription = stringResource(R.string.more))
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            if (onOpenStamp == null || stampShortcut) {
                action(R.string.a11y_queue, Icons.AutoMirrored.Rounded.QueueMusic, onOpenQueue)
            } else {
                action(if (stamped) R.string.stamp_edit else R.string.action_stamp, Icons.Rounded.Verified, onOpenStamp)
            }
            if (onChangeShortcut != null) {
                action(
                    if (stampShortcut) R.string.player_pin_queue else R.string.player_pin_stamp,
                    Icons.Rounded.SwapHoriz
                ) { onChangeShortcut(!stampShortcut) }
            }
            if (segments.isNotEmpty()) {
                action(R.string.transcript_export_text, Icons.Rounded.Description) { export(TranscriptExport.Format.Text) }
                action(R.string.transcript_export_markdown, Icons.Rounded.Code) { export(TranscriptExport.Format.Markdown) }
            }
            action(R.string.a11y_close_player, Icons.Rounded.Close, onClose)
        }
    }
}

@Composable
private fun SpeedChip(speed: Float) {
    var open by remember { mutableStateOf(false) }
    Box {
        Surface(
            shape = RoundedCornerShape(20.dp),
            color = MaterialTheme.colorScheme.surfaceVariant,
            modifier = Modifier
                .clip(RoundedCornerShape(20.dp))
                .clickable { open = true }
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.padding(start = 14.dp, end = 8.dp, top = 8.dp, bottom = 8.dp)
            ) {
                Text(
                    "${formatSpeed(speed)}×",
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.primary
                )
                Icon(
                    Icons.Rounded.ArrowDropDown,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(18.dp)
                )
            }
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            PlayerController.speedSteps.forEach { s ->
                DropdownMenuItem(
                    text = {
                        Text(
                            "${formatSpeed(s)}×",
                            color = if (kotlin.math.abs(s - speed) < 0.01f) MaterialTheme.colorScheme.primary
                            else MaterialTheme.colorScheme.onSurface
                        )
                    },
                    onClick = { PlayerController.setSpeed(s); open = false }
                )
            }
        }
    }
}

/**
 * 写一条批注:标题带**按下的那一刻**的时间,正文一句话。
 *
 * 空文字**直接不放进去**(`NoteStore.add` 返回 null)而不是弹个"请输入内容"——
 * 用户点了保存又什么也没写,最自然的意图是"这条不要",关掉即可;
 * 而列表里出现一条空白批注,以后无从分辨它是不是误触(且它没有可删的正文,删除确认框会显示成空)。
 */
@Composable
private fun NoteDialog(atMs: Long, onSave: (String) -> Unit, onDismiss: () -> Unit) {
    var text by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.note_title, formatTime(atMs))) },
        text = {
            Column {
                Text(
                    stringResource(R.string.note_multiple),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it },
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text(stringResource(R.string.note_hint)) },
                    minLines = 3,
                    maxLines = 6
                )
            }
        },
        confirmButton = {
            TextButton(enabled = text.isNotBlank(), onClick = { onSave(text) }) { Text(stringResource(R.string.action_save)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) }
        }
    )
}

// 以 Ekman 基本情绪为骨架、替换掉听播客用不上的「惧/厌」,凑成 3×3 情绪方阵;每枚附小字注明。
private val SEALS = listOf(
    "喜" to "开心", "暖" to "治愈", "燃" to "热血",
    "惊" to "震撼", "思" to "沉思", "悟" to "领悟",
    "悲" to "难过", "怒" to "愤怒", "疲" to "疲惫"
)

/** 盖章选择:3×3 水墨情绪印章(附小字)。点选即盖,再点同一枚即取消;点外部关闭。 */
@Composable
private fun SealDialog(current: String?, onPick: (String) -> Unit, onRemove: () -> Unit, onDismiss: () -> Unit) {
    androidx.compose.material3.AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Text(
                stringResource(R.string.stamp_title),
                modifier = Modifier.fillMaxWidth(),
                textAlign = TextAlign.Center
            )
        },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    stringResource(R.string.stamp_hint),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.fillMaxWidth(),
                    textAlign = TextAlign.Center
                )
                Spacer(Modifier.height(14.dp))
                if (current != null) {
                    Text(
                        stringResource(R.string.stamp_current, current),
                        color = MaterialTheme.colorScheme.primary,
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Spacer(Modifier.height(10.dp))
                }
                SEALS.chunked(3).forEach { row ->
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        row.forEach { (s, label) ->
                            val sel = s == current
                            Column(
                                Modifier.weight(1f),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Surface(
                                    shape = RoundedCornerShape(12.dp),
                                    color = if (sel) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surfaceVariant,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .heightIn(min = 56.dp)
                                        .clip(RoundedCornerShape(12.dp))
                                        .clickable { if (sel) onRemove() else onPick(s) } // 再点同一枚即取消
                                ) {
                                    Box(contentAlignment = Alignment.Center) {
                                        Text(
                                            s,
                                            style = MaterialTheme.typography.headlineSmall,
                                            color = if (sel) MaterialTheme.colorScheme.onPrimaryContainer else MaterialTheme.colorScheme.onSurface
                                        )
                                    }
                                }
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    label,
                                    style = MaterialTheme.typography.labelSmall,
                                    color = if (sel) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                        }
                    }
                    Spacer(Modifier.height(12.dp))
                }
            }
        },
        confirmButton = {} // 无需按钮:点选即生效,点外部关闭
    )
}

/** 预览与导出使用同一张图。退出预览即取消生成，点保存才进入相册确认。 */
@Composable
private fun MomentPreview(
    moment: Moment,
    onSave: (android.graphics.Bitmap, String) -> Unit,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var editing by remember(moment) { mutableStateOf(false) }
    var menu by remember { mutableStateOf(false) }
    var draft by remember(moment) { mutableStateOf("") }
    var includeLink by remember(moment) { mutableStateOf(false) }
    val words = remember(draft) { moment.caption(draft) }
    val tooLong = words.codePointCount(0, words.length) > 80
    var image by remember(moment, editing) { mutableStateOf<android.graphics.Bitmap?>(null) }
    var sharing by remember { mutableStateOf(false) }
    val name = remember(moment) { "reverb-moment-${System.currentTimeMillis()}.png" }

    LaunchedEffect(moment, editing) {
        if (editing) return@LaunchedEffect
        try {
            image = ShareCards.momentCard(context, moment, words, includeLink)
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            Toast.makeText(context, R.string.share_failed, Toast.LENGTH_SHORT).show()
            onDismiss()
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.clip_share)) },
        text = {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally) {
                TextButton(enabled = !sharing && !tooLong, onClick = { editing = !editing }) {
                    Text(stringResource(if (editing) R.string.post_front else R.string.post_flip))
                }
                if (editing) {
                    if (moment.notes.isNotEmpty()) Box {
                        TextButton(onClick = { menu = true }) { Text(stringResource(R.string.post_note)) }
                        DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                            moment.notes.forEach { note ->
                                DropdownMenuItem(text = { Text(note, maxLines = 2) }, onClick = {
                                    draft = note
                                    menu = false
                                })
                            }
                        }
                    }
                    OutlinedTextField(value = draft, onValueChange = { draft = it }, maxLines = 7,
                        label = { Text(stringResource(R.string.post_write)) }, isError = tooLong)
                    if (tooLong) Text(stringResource(R.string.post_excerpt), color = MaterialTheme.colorScheme.error)
                    if (moment.link != null) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            androidx.compose.material3.Checkbox(checked = includeLink, onCheckedChange = { includeLink = it })
                            Text(stringResource(R.string.post_link))
                        }
                        Text(moment.link, style = MaterialTheme.typography.bodySmall)
                    } else Text(stringResource(R.string.post_none), modifier = Modifier.padding(top = 16.dp))
                } else {
                    val bitmap = image
                    if (bitmap == null) CircularProgressIndicator()
                    else Image(
                        bitmap.asImageBitmap(),
                        contentDescription = listOf(moment.title, moment.podcastTitle, words, if (includeLink) moment.link.orEmpty() else "",
                            ShareCards.formatClock(moment.positionMs)).filter { it.isNotBlank() }.joinToString(", "),
                        modifier = Modifier.heightIn(max = 360.dp).clip(RoundedCornerShape(12.dp))
                    )
                }
            }
        },
        confirmButton = {
            if (!editing) TextButton(enabled = image != null && !sharing, onClick = {
                val bitmap = image ?: return@TextButton
                sharing = true
                scope.launch {
                    try {
                        ShareCards.share(context, bitmap, name, context.getString(R.string.moment_share_image))
                        onDismiss()
                    } catch (e: CancellationException) {
                        throw e
                    } catch (_: Exception) {
                        Toast.makeText(context, R.string.share_failed, Toast.LENGTH_SHORT).show()
                        sharing = false
                    }
                }
            }) { Text(stringResource(R.string.moment_share_image)) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) }
            if (!editing) TextButton(enabled = image != null && !sharing, onClick = {
                image?.let { onSave(it, name) }
                onDismiss()
            }) { Text(stringResource(R.string.moment_save_image)) }
        }
    )
}

@Composable
private fun PlayerAction(
    icon: ImageVector,
    label: String,
    a11yLabel: String,
    onClick: () -> Unit,
    tint: Color = MaterialTheme.colorScheme.onSurfaceVariant
) {
    Column(
        Modifier
            .sizeIn(minWidth = 48.dp, minHeight = 48.dp)
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Icon(icon, contentDescription = a11yLabel.takeUnless { it == label }, tint = tint, modifier = Modifier.size(24.dp))
        Spacer(Modifier.height(2.dp))
        Text(
            label,
            style = MaterialTheme.typography.labelSmall,
            color = tint,
            maxLines = 2,
            textAlign = TextAlign.Center
        )
    }
}

/** 收藏当前单集:填充心表示已收藏,描边心表示未收藏。 */
@Composable
private fun FavoriteButton(favorited: Boolean, onToggle: () -> Unit) {
    Surface(
        shape = CircleShape,
        color = MaterialTheme.colorScheme.surfaceVariant,
        modifier = Modifier
            .clip(CircleShape)
            .clickable(onClick = onToggle)
    ) {
        Icon(
            if (favorited) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
            contentDescription = stringResource(if (favorited) R.string.a11y_unfavorite else R.string.a11y_favorite),
            tint = if (favorited) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier
                .padding(8.dp)
                .size(20.dp)
        )
    }
}

/**
 * `"%.2f".format(...)` 用的是**设备默认 locale**,法/西环境里小数点会渲染成逗号
 * (`1.0` → `"1,00"`),所以去尾零之后还要把**逗号**也去掉 —— 原先只去 `.` 和 `0`,
 * 于是整数倍速在 fr/es 界面上念成 `1,×`(真机通读实测,见 H160)。
 * 保留 locale 的小数分隔符而不是强改成 `.`:非整数倍速(1,25)在法/西里本来就该带逗号。
 */
private fun formatSpeed(speed: Float): String =
    "%.2f".format(speed).trimEnd('0').trimEnd('.', ',')

/** 上一集 / 下一集按钮:不可用时置灰。 */
@Composable
private fun PrevNextButton(next: Boolean, enabled: Boolean, onClick: () -> Unit) {
    IconButton(onClick = onClick, enabled = enabled, modifier = Modifier.size(48.dp)) {
        Icon(
            if (next) Icons.Rounded.SkipNext else Icons.Rounded.SkipPrevious,
            contentDescription = stringResource(if (next) R.string.a11y_next else R.string.a11y_prev),
            tint = if (enabled) MaterialTheme.colorScheme.onBackground else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.35f),
            modifier = Modifier.size(25.dp)
        )
    }
}

@Composable
private fun SkipButton(seconds: Int, forward: Boolean, onClick: () -> Unit) {
    val label = stringResource(if (forward) R.string.a11y_skip_fwd else R.string.a11y_skip_back, seconds)
    IconButton(onClick = onClick, modifier = Modifier.size(48.dp)) {
        Box(Modifier.clearAndSetSemantics { contentDescription = label }, contentAlignment = Alignment.Center) {
            Icon(
                Icons.Rounded.Replay, contentDescription = null,
                tint = MaterialTheme.colorScheme.onBackground,
                modifier = Modifier.size(40.dp).then(if (forward) Modifier.graphicsLayer(scaleX = -1f) else Modifier)
            )
            // 数字是图标的一部分，只镜像箭头。放大字号时保持数字在环内。
            Text(
                seconds.toString(), color = MaterialTheme.colorScheme.onBackground,
                fontWeight = FontWeight.SemiBold, fontSize = (11f / LocalDensity.current.fontScale).sp,
                lineHeight = (13f / LocalDensity.current.fontScale).sp,
                modifier = Modifier.offset(y = 3.dp)
            )
        }
    }
}

@Composable
private fun SleepChip(remainingMs: Long, endOfEpisode: Boolean, allowEnd: Boolean) {
    var open by remember { mutableStateOf(false) }
    var night by remember { mutableStateOf(false) }
    if (night) NightPlayer(remainingMs, endOfEpisode, allowEnd) { night = false }
    val active = remainingMs > 0 || endOfEpisode
    val label = when {
        remainingMs > 0 -> formatTime(remainingMs)
        endOfEpisode -> stringResource(R.string.sleep_current)
        else -> stringResource(R.string.sleep)
    }
    val tint = if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
    Box {
        Surface(
            shape = RoundedCornerShape(20.dp),
            color = MaterialTheme.colorScheme.surfaceVariant,
            modifier = Modifier
                .clip(RoundedCornerShape(20.dp))
                .clickable { open = true }
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp)
            ) {
                Icon(Icons.Rounded.Bedtime, contentDescription = if (active) stringResource(R.string.sleep) else null, tint = tint, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(4.dp))
                Text(label, style = MaterialTheme.typography.labelLarge, color = tint, maxLines = if (remainingMs > 0) 1 else 2, textAlign = TextAlign.Center)
            }
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            if (active) DropdownMenuItem(
                text = { Text(stringResource(R.string.night_open)) },
                onClick = { open = false; night = true }
            )
            listOf(15, 30, 45, 60).forEach { m ->
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.sleep_minutes, m)) },
                    onClick = { PlayerController.setSleepTimer(m); open = false }
                )
            }
            if (allowEnd) DropdownMenuItem(
                text = { Text(stringResource(R.string.sleep_end_of_episode)) },
                onClick = { PlayerController.setSleepEndOfEpisode(); open = false }
            )
            if (active) {
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.sleep_off)) },
                    onClick = { PlayerController.cancelSleep(); open = false }
                )
            }
        }
    }
}
