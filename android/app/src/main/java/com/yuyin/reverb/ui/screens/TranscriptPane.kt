package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.widget.Toast
import androidx.compose.foundation.clickable
import android.os.SystemClock
import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.runtime.saveable.rememberSaveable
import com.yuyin.reverb.ui.components.formatTime
import kotlinx.coroutines.delay
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import com.yuyin.reverb.data.local.TranscriptOrigin
import com.yuyin.reverb.data.local.TranscriptTiming
import com.yuyin.reverb.data.local.transcriptTiming
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.Notes
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameMillis
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.TranscriptStore
import com.yuyin.reverb.data.assets.ModelCatalog
import com.yuyin.reverb.data.local.TranslationStore
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.TranscribedSegment
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.playback.asr.AsrFactory
import com.yuyin.reverb.playback.translate.TranscriptTranslation
import com.yuyin.reverb.util.TranscriptExport
import com.yuyin.reverb.util.TranscriptSearch
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/**
 * 段落 = 连续 3 句(≈3 行),段间比行间多留 [PARA_GAP]。
 *
 * **为什么段落是"排"出来的,不是"量"出来的**:本机识别出的句子之间没有停顿可测 ——
 * 2026-11-13 拿一集 1.5 小时的稿子量过,1753 个间隔里中位数 0ms、最大 840ms,
 * ≥500ms 的只有 5 个;按停顿分段等于整篇一段。所以段落只能是一条确定的排版规则,
 * 三端必须用同一个数(鸿蒙 `TranscriptPane.ets` / Apple `TranscriptPage.swift`)。
 */
private const val PARA_LINES = 3
/** 段内行距(与 `Text` 的默认行高相加,不是总行距)。 */
private const val LINE_GAP = 4
/** 段间**额外**留白;与段内行距相加才是段距。 */
private const val PARA_GAP = 16

/**
 * 播放页第三页:逐字稿。对应 macOS `UI/TranscriptPage.swift`。
 *
 * 两种来源在界面上**不作区分** —— 用户要的是"这一集的文字",不关心是发布方给的还是本机转的。
 * 差别只体现在等待时长上(官方稿一两秒,本机识别几分钟)。
 *
 * @param active 这一页是否真的滑到眼前。自动滚动与逐帧外推都只在可见时跑 ——
 *   在看不见的页上逐帧计算纯属白烧电。
 */
@Composable
fun TranscriptPane(
    episode: Episode,
    store: TranscriptStore,
    speechLanguage: String,
    localPath: String?,
    engine: com.yuyin.reverb.playback.asr.AsrEngine?,
    active: Boolean,
    searching: Boolean,
    onSearchingChange: (Boolean) -> Unit
) {
    val state by store.state.collectAsStateWithLifecycle()
    val segments by store.segments.collectAsStateWithLifecycle()
    val origin by store.origin.collectAsStateWithLifecycle()
    val timing = remember(segments) { transcriptTiming(segments) }
    val tail by store.volatileTail.collectAsStateWithLifecycle()
    val position by PlayerController.position.collectAsStateWithLifecycle()
    val container = (LocalContext.current.applicationContext as com.yuyin.reverb.ReverbApp).container
    // 逐字高亮开关。关掉时即使稿里带词级时间也只做整句高亮 —— 用户要的就是"别闪"
    val wordHighlight by container.settingsStore.wordHighlight.collectAsStateWithLifecycle()
    // 当前稿件的阅读选择不改设置页的默认值，也不改变下一次本机转写保留的时间信息。
    var followWords by rememberSaveable(episode.id, speechLanguage, wordHighlight) { mutableStateOf(wordHighlight) }
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    // 切集/切语言:交给 store 决定是命中缓存秒显,还是等用户点「生成」
    LaunchedEffect(episode.id, speechLanguage) {
        store.prepare(
            episode,
            speechLanguage,
            AsrFactory.HAS_ENGINE,
            AsrFactory.supports(TranscriptStore.localeFor(speechLanguage))
        )
    }

    // 逐字稿翻译（1.1.7）。状态与译文按「集 × 稿子」同步：换集或重转时在途任务作废、旧译文清空，
    // 磁盘缓存不动（与 Apple 端 `TranscriptTranslator.reset()` 同口径）。
    val translationStore = container.translationStore
    val translationState by translationStore.state.collectAsStateWithLifecycle()
    val translationLines by translationStore.lines.collectAsStateWithLifecycle()
    val translationShows by translationStore.showsTranslation.collectAsStateWithLifecycle()
    val translationSource by translationStore.sourceLanguage.collectAsStateWithLifecycle()
    LaunchedEffect(episode.id, segments) { translationStore.sync(episode.id, segments) }
    // 按钮文案要提前知道"译成英文还是中文"：点之前 store 还没判过语言，这里按同一口径预判一次
    val detectedSource = remember(segments) { TranscriptTranslation.sourceLanguage(segments) }
    val onTranslate: () -> Unit = {
        when {
            translationShows -> translationStore.toggleVisible()
            translationState is TranslationStore.State.Done -> translationStore.toggleVisible()
            // 进行中 / 不支持：点按不做事（按钮本身也禁用）
            translationState is TranslationStore.State.Preparing ||
                translationState is TranslationStore.State.DownloadingModel ||
                translationState is TranslationStore.State.LoadingModel ||
                translationState is TranslationStore.State.Translating ||
                translationState is TranslationStore.State.Unsupported -> Unit
            else -> {
                val confirmed = (translationState as? TranslationStore.State.NeedsModel)?.direction
                translationStore.begin(episode, segments, container.translationEngine) { direction ->
                    confirmed == direction || container.translationEngine.store(direction).availableOffline()
                }
            }
        }
    }

    val nowMs = rememberExtrapolatedPosition(position, isPlaying, active)
    /**
     * 当前是第几句。**按 100ms 一档重算**,不跟着每一帧 —— 句子最短也有一两秒,
     * 换行的时机差 100ms 人眼分辨不出来,而每帧扫一遍上千行的列表是白烧电。
     * (词级高亮那层仍按 80ms 走,见 `karaokeLine` 的调用处。)
     *
     * `indexOfLast` 的正确性依赖**句子起点单调不减**:官方稿本来按时间排,本机识别那条
     * 由 `SenseVoiceEngine.wordsFrom` 保证(1.0.8 前在 C++ 侧)。见那里的注释 ——
     * 队尾一个异常小的值就会把高亮钉死。
     */
    val currentIndex = remember(segments, nowMs / 100) {
        segments.indexOfLast { it.startMs <= nowMs }
    }

    val enabled by container.settingsStore.transcriptionEnabled.collectAsStateWithLifecycle()
    val start: () -> Unit = {
        val confirmed = state == TranscriptStore.State.NeedsModel
        store.start(episode, speechLanguage, localPath, engine.takeIf { enabled }, wordHighlight) {
            confirmed || container.modelStore.availableOffline()
        }
    }

    /**
     * 搜索与导出。状态放在这一层而不是 `TranscriptList` 里,因为搜索要**跨列表**做事:
     * 找命中句子、把某一句滚进视线、按命中起点跳播放位置。列表只负责画出来。
     */
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()
    var reading by rememberSaveable(episode.id) { mutableStateOf(false) }
    var jump by remember(episode.id) { mutableStateOf<TranscriptJump?>(null) }
    var query by remember(episode.id) { mutableStateOf("") }
    LaunchedEffect(searching, episode.id) {
        if (searching) reading = true else query = ""
    }
    // animateScrollToItem 也产生滚动，只用手指拖动判断用户正在翻阅。
    LaunchedEffect(listState, episode.id) {
        listState.interactionSource.interactions.collect {
            if (it is DragInteraction.Start) reading = true
        }
    }
    LaunchedEffect(jump) {
        val pending = jump ?: return@LaunchedEffect
        delay((pending.expiresAt - SystemClock.elapsedRealtime()).coerceAtLeast(0))
        if (jump == pending) jump = null
    }

    fun seekLine(index: Int) {
        val target = segments.getOrNull(index)?.startMs?.toLong() ?: return
        val before = PlayerController.currentPositionMs()
        if (PlayerController.current.value?.id == episode.id && PlayerController.seekTo(target)) {
            jump = TranscriptJump.record(jump, before, target, SystemClock.elapsedRealtime(), index)
        }
    }

    fun resumeFollow() {
        onSearchingChange(false)
        query = ""
        reading = false
    }

    var cursor by remember { mutableIntStateOf(0) }
    val trimmedQuery = query.trim()
    val search = remember(segments, trimmedQuery) { TranscriptSearch.find(segments, trimmedQuery) }
    // 命中集合随识别推进变化时,光标可能越界 —— 展示与跳转都用夹住后的值
    val safeCursor = cursor.coerceIn(0, (search.hits.size - 1).coerceAtLeast(0))

    fun showLine(index: Int, seek: Boolean) {
        if (index !in segments.indices) return
        if (seek) seekLine(index)
        scope.launch { runCatching { listState.animateScrollToItem((index - 2).coerceAtLeast(0)) } }
    }

    // 查询一变就回到第一处并滚进视线;但**不打字就跳音频** —— 打字过程中播放位置乱跳比找不到更糟
    LaunchedEffect(trimmedQuery) {
        cursor = 0
        search.hits.firstOrNull()?.let { showLine(it.index, seek = false) }
    }

    fun step(delta: Int) {
        if (search.hits.isEmpty()) return
        cursor = Math.floorMod(safeCursor + delta, search.hits.size)
        showLine(search.hits[cursor].index, seek = true)
    }

    Column(Modifier.fillMaxSize()) {
        when (val s = state) {
            // 已经有句子就显示列表(识别中也边出边看)。**还没有第一句时要给进度**,
            // 否则 `Running` 状态下渲染的是一个空 LazyColumn —— 用户看见的是一整片空白,
            // 不知道是在算还是坏了(首块要算十几秒,这段空白很显眼)。
            is TranscriptStore.State.Done, is TranscriptStore.State.Running ->
                if (segments.isEmpty() && tail.isBlank()) {
                    Progress(stringResource(R.string.transcript_running))
                } else {
                    Column(Modifier.fillMaxSize()) {
                        if (segments.isNotEmpty() && searching) {
                            TranscriptToolbar(
                                query = query,
                                onQueryChange = { query = it },
                                onSearchingChange = { on ->
                                    onSearchingChange(on)
                                    if (!on) query = ""
                                },
                                matchCount = search.hits.size,
                                cursor = safeCursor,
                                onPrev = { step(-1) },
                                onNext = { step(1) }
                            )
                        }
                        if (segments.isEmpty() || !searching) {
                            // 共用行高和留白，避免分开换算 dp 时产生像素取整偏差。
                            Row(
                                Modifier.fillMaxWidth().padding(vertical = 2.dp).heightIn(min = 48.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                // 首句定稿时让搜索按钮接替占位，正文起点保持不变。
                                if (segments.isNotEmpty()) {
                                    IconButton(onClick = { onSearchingChange(true) }) {
                                        Icon(Icons.Rounded.Search, stringResource(R.string.transcript_search))
                                    }
                                } else {
                                    Spacer(Modifier.size(48.dp))
                                }
                                if (state is TranscriptStore.State.Running) {
                                    Text(
                                        stringResource(R.string.transcript_recognizing),
                                        style = MaterialTheme.typography.labelMedium,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                // 识别结束后才允许翻译，避免每新增一句都重译整篇。
                                if (state is TranscriptStore.State.Done) {
                                    TranslationBar(
                                        state = translationState,
                                        shows = translationShows,
                                        source = translationSource ?: detectedSource,
                                        origin = origin,
                                        timing = timing,
                                        wordHighlight = followWords,
                                        onHighlight = { followWords = it },
                                        onTap = onTranslate
                                    )
                                }
                            }
                        }
                        TranscriptList(
                            segments, tail, currentIndex, nowMs,
                            autoScroll = active && !reading && !searching,
                            followWords && timing != TranscriptTiming.LINES,
                            listState,
                            search.rangesByIndex,
                            selectedHit = search.hits.getOrNull(safeCursor)?.index,
                            hitNumber = safeCursor + 1,
                            hitCount = search.hits.size,
                            translations = translationLines,
                            showTranslation = translationShows,
                            jump = jump,
                            onSeek = ::seekLine,
                            modifier = Modifier.weight(1f)
                        )
                        val pending = jump
                        if (pending != null) {
                            Row(
                                Modifier.fillMaxWidth().padding(horizontal = 12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    stringResource(R.string.transcript_jumped, formatTime(pending.targetMs)),
                                    style = MaterialTheme.typography.bodySmall,
                                    modifier = Modifier.weight(1f)
                                )
                                TextButton(onClick = {
                                    if (PlayerController.current.value?.id == episode.id &&
                                        PlayerController.seekTo(pending.originMs)) {
                                        jump = null
                                        resumeFollow()
                                    }
                                }) { Text(stringResource(R.string.transcript_return, formatTime(pending.originMs))) }
                            }
                        } else if (reading || searching) {
                            TextButton(
                                onClick = ::resumeFollow,
                                modifier = Modifier.align(Alignment.CenterHorizontally)
                            ) { Text(stringResource(R.string.transcript_resume, formatTime(position))) }
                        }
                    }
                }

            // 有官方稿与没有官方稿,**要说不同的话**:前者只是下载一个文件(一两秒),
            // 后者是本机满载算几分钟。都写成「离线转成文字」是不诚实的。
            is TranscriptStore.State.Idle -> {
                val official = episode.transcriptUrl.isNotBlank()
                Hint(
                    icon = Icons.Rounded.Notes,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    text = stringResource(
                        if (official) R.string.transcript_prompt_official else R.string.transcript_prompt
                    ),
                    actionLabel = stringResource(
                        if (official) R.string.transcript_show else R.string.transcript_start
                    ),
                    onAction = start
                )
            }

            TranscriptStore.State.NeedsModel -> Hint(
                icon = Icons.Rounded.Notes,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                text = modelPreview(ModelCatalog.asr),
                actionLabel = stringResource(R.string.model_transcribe),
                onAction = start
            )
            is TranscriptStore.State.FetchingOfficial -> Progress(stringResource(R.string.transcript_fetching))
            is TranscriptStore.State.DownloadingAudio -> Progress(stringResource(R.string.transcript_preparing_audio))
            // 1.1.2:模型按需下载。**要有进度条**,不能只给一个转圈的圈 —— 这一步是几百 MB、
            // 几分钟,用户唯一的疑问是"还要多久",一个不动的圈回答不了。
            is TranscriptStore.State.DownloadingModel -> ModelProgress(s.done, s.total)
            is TranscriptStore.State.LoadingModel -> Progress(stringResource(R.string.transcript_loading_model))

            /**
             * 识别前要下的整集音频被计费链路拦下了(REVIEW-2026-10-25 中-3)。
             *
             * 文案**复用设置里那条既有的** `set_wifi_only_sub`(「关闭后蜂窝网络也允许下载与缓存」,
             * 五语都已翻)—— 本轮约束是不往 strings.xml 塞没翻译的新串,而这一屏要说的事实正好就是
             * 那条设置管的事。留一颗「重试」:切到 Wi-Fi 后再点就能走通(不点它,用户只能杀 App)。
             * 想要一句更贴"逐字稿"这个场景的话,得五语一起补 —— 那是另一件事。
             */
            is TranscriptStore.State.NeedUnmetered -> Hint(
                icon = Icons.Rounded.WarningAmber,
                tint = MaterialTheme.colorScheme.error,
                text = stringResource(R.string.set_wifi_only_sub),
                actionLabel = stringResource(R.string.action_retry),
                onAction = start
            )

            is TranscriptStore.State.Failed -> Hint(
                icon = Icons.Rounded.WarningAmber,
                tint = MaterialTheme.colorScheme.error,
                text = s.message.ifBlank { stringResource(R.string.transcript_failed) },
                actionLabel = stringResource(R.string.action_retry),
                onAction = start
            )

            // 这个包没有识别引擎(HAS_ENGINE 被降成 false,或引擎加载失败),且这一集发布方也没给稿
            // —— 如实说,不给一个点了没用的按钮
            is TranscriptStore.State.NoEngine -> Hint(
                icon = Icons.Rounded.Notes,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                text = stringResource(R.string.transcript_none),
                actionLabel = if (episode.transcriptUrl.isNotBlank()) stringResource(R.string.action_retry) else null,
                onAction = start
            )

            // 引擎在,但不认这种语言(法语 / 西语界面),而这一集也没有官方稿 ——
            // 同样如实说,不摆一个点了必然失败的重试按钮
            is TranscriptStore.State.UnsupportedLocale -> Hint(
                icon = Icons.Rounded.Notes,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                text = stringResource(R.string.transcript_lang_unsupported),
                actionLabel = null,
                onAction = {}
            )
        }
    }
}

/**
 * 播放位置的**逐帧外推**。
 *
 * `PlayerController.position` 每约 0.5 秒才更新一次,直接拿它找当前句会让高亮一跳一跳
 * (短句尤其明显 —— 一句只有一两秒,采样误差就占了一半)。这里记住"上一次采样值 +
 * 采样时的帧时刻",两次采样之间按真实流逝时间往前推,与 macOS `TranscriptPage.swift`
 * 的 anchorMs / anchorAt 同一手法。
 *
 * 暂停时不再逐帧唤醒(位置不会变),页面不可见时也不跑。
 */
@Composable
private fun rememberExtrapolatedPosition(position: Long, isPlaying: Boolean, active: Boolean): Long {
    var anchorMs by remember { mutableStateOf(position) }
    var anchorFrame by remember { mutableStateOf(0L) }
    var now by remember { mutableStateOf(position) }

    LaunchedEffect(position) {
        anchorMs = position
        anchorFrame = withFrameMillis { it }
        now = position
    }
    LaunchedEffect(active, isPlaying, anchorMs) {
        if (!active || !isPlaying) {
            now = anchorMs
            return@LaunchedEffect
        }
        while (true) {
            withFrameMillis { frame ->
                if (anchorFrame > 0) now = anchorMs + (frame - anchorFrame)
            }
        }
    }
    return now
}

@Composable
private fun TranscriptList(
    segments: List<TranscribedSegment>,
    tail: String,
    currentIndex: Int,
    nowMs: Long,
    autoScroll: Boolean,
    wordHighlight: Boolean,
    listState: LazyListState,
    searchRanges: Map<Int, List<IntRange>>,
    selectedHit: Int?,
    hitNumber: Int,
    hitCount: Int,
    translations: List<String>,
    showTranslation: Boolean,
    jump: TranscriptJump?,
    onSeek: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    LaunchedEffect(currentIndex, autoScroll) {
        if (!autoScroll || currentIndex < 0) return@LaunchedEffect
        // 往上留两行:当前句落在偏上的位置,下面还没读到的文字能多看见几行
        runCatching { listState.animateScrollToItem((currentIndex - 2).coerceAtLeast(0)) }
    }

    // 搜索命中的底色。半透明强调色叠在正文之上:词级高亮那层仍在,两种信息不互相盖掉
    // 列表共用一个动画，离屏重入不会重播，连续定位只突出最后点到的一行。
    val pulse = remember { Animatable(0f) }
    LaunchedEffect(jump) {
        val remaining = jump?.remainingHighlight(SystemClock.elapsedRealtime()) ?: 0L
        if (remaining == 0L) {
            pulse.snapTo(0f)
        } else {
            pulse.snapTo(0.16f)
            delay((remaining - 700L).coerceAtLeast(0L))
            pulse.animateTo(0f, tween(minOf(remaining, 700L).toInt()))
        }
    }
    val dark = MaterialTheme.colorScheme.surface.luminance() < 0.5f
    val mark = remember(dark) { searchHighlight(dark) }

    LazyColumn(state = listState, modifier = modifier.fillMaxWidth()) {
        itemsIndexed(segments) { i, seg ->
            val isCurrent = i == currentIndex
            // 点一句跳到那儿 —— 逐字稿最实用的一点。不要涟漪:密排文字上那一片水波很吵
            val interaction = remember { MutableInteractionSource() }
            val accent = MaterialTheme.colorScheme.primary
            val dim = MaterialTheme.colorScheme.onSurfaceVariant
            /**
             * 当前句**逐词高亮**,其余句整句一个颜色。
             *
             * 词级时间只有一种来源:发布方的 Podcast Index JSON 稿(那种稿本来就是一词一条,
             * 合并成行时把原始条目留在了 `words` 里,见 `TranscriptFetcher`)。
             * 未存词时间的本机识别与 SRT/VTT 稿没有词级时间 ⇒ `words` 为 null ⇒ 自动退化成整句高亮,
             * 调用方不用分辨(macOS 侧同样的回退设计)。
             *
             * 搜索区间由 `TranscriptSearch` **一次算好**传进来(见硬规矩 6):
             * 当前句每 80ms 重建一次这段文本,匹配区间不该跟着重找一遍。
             */
            val marks = searchRanges[i] ?: emptyList()
            val rendered = remember(seg, isCurrent, wordHighlight, if (isCurrent && wordHighlight) nowMs / 80 else 0L, marks, mark, accent, dim) {
                karaokeLine(seg, isCurrent, nowMs, accent, dim, wordHighlight, marks, mark)
            }
            val translated = if (showTranslation) translations.getOrNull(i).orEmpty() else ""
            Column(
                Modifier
                    .fillMaxWidth()
                    .clickable(interactionSource = interaction, indication = null) {
                        onSeek(i)
                    }
                    // 段首多留一块(见文件头 PARA_LINES 那条注释);段内只留 LINE_GAP
                    .transcriptSpacing(i)
                    .drawBehind {
                        if (jump?.line == i && jump.targetMs == seg.startMs.toLong()) {
                            drawRoundRect(accent.copy(alpha = pulse.value), cornerRadius = CornerRadius(6.dp.toPx()))
                        }
                        if (isCurrent) {
                            val x = 2.dp.toPx()
                            drawLine(accent, Offset(x, 2.dp.toPx()), Offset(x, minOf(size.height, 20.dp.toPx())), 3.dp.toPx())
                        }
                    }
                    .padding(start = 10.dp)
            ) {
                Row(verticalAlignment = Alignment.Top) {
                    Text(rendered, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
                    if (selectedHit == i) {
                        Text(
                            stringResource(R.string.transcript_search_position, hitNumber, hitCount),
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurface,
                            modifier = Modifier.padding(start = 6.dp, top = 3.dp)
                        )
                    }
                }
                // 译文是**正文的第二行**，不是另开一页：对照着读才是这个功能的意义（与 Apple 端同布局）。
                if (translated.isNotEmpty()) {
                    Text(
                        translated,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(top = 2.dp)
                    )
                }
            }
        }
        if (tail.isNotBlank()) {
            item { PendingLine(tail, segments.size) }
        }
    }
}

private fun Modifier.transcriptSpacing(index: Int) = padding(
    top = (if (index > 0 && index % PARA_LINES == 0) PARA_GAP else 0).dp,
    bottom = LINE_GAP.dp
)

/// 部分引擎只返回定稿。收到临时文本时，逐行画点线，标记不占正文宽度。
@Composable
private fun PendingLine(text: String, index: Int) {
    val status = stringResource(R.string.transcript_recognizing)
    val ink = MaterialTheme.colorScheme.onSurfaceVariant
    var layout by remember { mutableStateOf<TextLayoutResult?>(null) }
    Text(
        text,
        style = MaterialTheme.typography.bodyLarge,
        color = ink,
        onTextLayout = { layout = it },
        modifier = Modifier.fillMaxWidth().transcriptSpacing(index).padding(start = 10.dp)
            .semantics { stateDescription = status }
            .drawBehind {
                val lines = layout ?: return@drawBehind
                val dot = 1.dp.toPx()
                val pattern = PathEffect.dashPathEffect(floatArrayOf(dot * 0.25f, dot * 3.5f))
                for (line in 0 until lines.lineCount) {
                    val y = lines.getLineBottom(line) - dot
                    drawLine(ink, Offset(lines.getLineLeft(line), y), Offset(lines.getLineRight(line), y),
                        strokeWidth = dot, cap = StrokeCap.Round, pathEffect = pattern)
                }
            }
    )
}

/**
 * 把一句渲染成带样式的文本。
 *
 * - 不是当前句:整句暗色常规体;
 * - 是当前句但没有词级时间:整句强调色 + 半粗(与之前的行为一致);
 * - 是当前句且有词级时间:**正在读的词**用强调色粗体，同句其余部分为半粗体 ——
 *   这样"这一句在读"和"读到这儿了"两层信息同时看得见,而不是只有其中一层。
 *
 * 文本**由 words 原样拼**而不是拿 seg.text 去找子串:`TranscribedWord` 那边立了不变式
 * ——各条 text 直接拼起来就等于整句(该带的空格已折在 text 里)。所以这里既不用补空格
 * (补了会把英文子词 "prog"+"rammatic" 拼成两个词),也不用按子串定位
 * (重复词上会错位)。
 */
internal fun karaokeLine(
    seg: TranscribedSegment,
    isCurrent: Boolean,
    nowMs: Long,
    accent: androidx.compose.ui.graphics.Color,
    dim: androidx.compose.ui.graphics.Color,
    wordHighlight: Boolean,
    marks: List<IntRange>,
    highlight: SpanStyle
): AnnotatedString {
    val words = if (wordHighlight) seg.words else null
    if (!isCurrent || words.isNullOrEmpty()) {
        return buildAnnotatedString {
            withStyle(
                SpanStyle(
                    color = if (isCurrent) accent else dim,
                    fontWeight = if (isCurrent) FontWeight.SemiBold else FontWeight.Normal
                )
            ) { append(seg.text) }
            addSearchMarks(marks, highlight)
        }
    }
    val spoken = words.indexOfLast { it.startMs <= nowMs }
    val read = SpanStyle(color = dim, fontWeight = FontWeight.SemiBold)
    val at = SpanStyle(color = accent, fontWeight = FontWeight.Bold)
    return buildAnnotatedString {
        for ((idx, w) in words.withIndex()) {
            withStyle(if (idx == spoken) at else read) { append(w.text) }
        }
        addSearchMarks(marks, highlight)
    }
}

internal fun searchHighlight(dark: Boolean) = SpanStyle(
    color = if (dark) Color(0xFFFFEABB) else Color(0xFF48320C),
    background = if (dark) Color(0xFF594522) else Color(0xFFFFEBB3),
    textDecoration = TextDecoration.Underline
)

/**
 * 命中区间贴底色。下标直接来自 `seg.text` —— 与 `words` 拼接等于整句那条不变式
 * (见 `TranscribedWord` 的注释)是这里能这么写的前提。
 */
private fun AnnotatedString.Builder.addSearchMarks(ranges: List<IntRange>, highlight: SpanStyle) {
    if (ranges.isEmpty()) return
    for (r in ranges) {
        val start = r.first.coerceIn(0, length)
        val end = (r.last + 1).coerceIn(start, length)
        if (end > start) addStyle(highlight, start, end)
    }
}

@Composable
private fun TranscriptInfo(origin: TranscriptOrigin, timing: TranscriptTiming, highlight: Boolean, change: (Boolean) -> Unit) {
    val source = stringResource(when (origin) {
        TranscriptOrigin.PUBLISHER -> R.string.transcript_publisher
        TranscriptOrigin.DEVICE -> R.string.transcript_device
        TranscriptOrigin.UNKNOWN -> R.string.transcript_cached
    })
    val line = stringResource(R.string.transcript_line_mode)
    val words = stringResource(if (timing == TranscriptTiming.MIXED) R.string.transcript_mixed else R.string.transcript_word_mode)
    val style = MaterialTheme.typography.labelMedium
    if (timing == TranscriptTiming.LINES) {
        Text("$source · $line", style = style, color = MaterialTheme.colorScheme.onSurfaceVariant)
        return
    }
    var open by remember { mutableStateOf(false) }
    Box {
        Row(Modifier.heightIn(min = 48.dp).clickable { open = true }, verticalAlignment = Alignment.CenterVertically) {
            Text("$source · " + if (highlight) words else line, style = style, color = MaterialTheme.colorScheme.primary,
                modifier = Modifier.weight(1f, fill = false))
            Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            DropdownMenuItem(text = { Text(line) }, onClick = { open = false; change(false) })
            DropdownMenuItem(text = { Text(words) }, onClick = { open = false; change(true) })
        }
    }
}

/**
 * 逐字稿页顶部的翻译条（1.1.7）：左边是状态，右边是动作。
 *
 * 语义与 Apple 端 `TranslateButton` 一致：进行中不给按，失败/被蜂窝闸门拦下时按钮变成「重试」，
 * 稿子不是中英时如实说「暂不支持」并且不摆按钮。
 */
@Composable
private fun TranslationBar(
    origin: TranscriptOrigin,
    timing: TranscriptTiming,
    wordHighlight: Boolean,
    onHighlight: (Boolean) -> Unit,
    state: TranslationStore.State,
    shows: Boolean,
    source: String?,
    onTap: () -> Unit
) {
    val busy = state is TranslationStore.State.Preparing ||
        state is TranslationStore.State.DownloadingModel ||
        state is TranslationStore.State.LoadingModel ||
        state is TranslationStore.State.Translating
    val status: String? = when (state) {
        is TranslationStore.State.NeedsModel -> modelPreview(state.direction.model)
        is TranslationStore.State.Preparing -> stringResource(R.string.translate_preparing)
        is TranslationStore.State.DownloadingModel -> stringResource(
            R.string.translate_downloading,
            ((state.done * 100) / state.total.coerceAtLeast(1)).toInt(),
            com.yuyin.reverb.util.Bytes.human(state.done),
            com.yuyin.reverb.util.Bytes.human(state.total)
        )
        is TranslationStore.State.LoadingModel -> stringResource(R.string.translate_loading_model)
        is TranslationStore.State.Translating ->
            stringResource(R.string.translate_progress, state.done, state.total)
        is TranslationStore.State.Failed -> stringResource(R.string.translate_failed)
        is TranslationStore.State.NeedUnmetered -> stringResource(R.string.set_wifi_only_sub)
        is TranslationStore.State.Unsupported -> stringResource(R.string.translate_unsupported)
        else -> null
    }
    val label: String? = when {
        state is TranslationStore.State.NeedsModel -> stringResource(R.string.model_translate)
        state is TranslationStore.State.Unsupported -> null
        shows -> stringResource(R.string.translate_hide)
        state is TranslationStore.State.Done -> stringResource(R.string.translate_show)
        state is TranslationStore.State.Failed || state is TranslationStore.State.NeedUnmetered ->
            stringResource(R.string.action_retry)
        source == null -> stringResource(R.string.translate_button)
        TranscriptTranslation.isChinese(source) -> stringResource(R.string.translate_to_en)
        else -> stringResource(R.string.translate_to_zh)
    }
    val error = state is TranslationStore.State.Failed || state is TranslationStore.State.NeedUnmetered
    Row(
        Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (busy) {
            CircularProgressIndicator(Modifier.size(14.dp), strokeWidth = 2.dp)
            Spacer(Modifier.size(8.dp))
        }
        Column(Modifier.weight(1f)) {
            TranscriptInfo(origin, timing, wordHighlight, onHighlight)
            if (status != null) {
                Text(status, style = MaterialTheme.typography.bodySmall,
                    color = if (error) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        if (label != null) {
            TextButton(onClick = onTap, enabled = !busy) { Text(label) }
        }
    }
}

/**
 * 搜索展开后的输入条:搜索词 / 命中数 / 上一处 / 下一处 / 关闭。
 *
 */
@Composable
private fun TranscriptToolbar(
    query: String,
    onQueryChange: (String) -> Unit,
    onSearchingChange: (Boolean) -> Unit,
    matchCount: Int,
    cursor: Int,
    onPrev: () -> Unit,
    onNext: () -> Unit
) {
    val keyboard = LocalSoftwareKeyboardController.current
        val focus = remember { FocusRequester() }
        // 点开搜索就聚焦并弹出键盘 —— 否则用户还得再点一下输入框
        LaunchedEffect(Unit) {
            focus.requestFocus()
            keyboard?.show()
        }
        Row(
            Modifier
                .fillMaxWidth()
                .padding(start = 12.dp, end = 2.dp, top = 4.dp, bottom = 2.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            OutlinedTextField(
                value = query,
                onValueChange = onQueryChange,
                modifier = Modifier
                    .weight(1f)
                    .focusRequester(focus),
                placeholder = {
                    Text(
                        stringResource(R.string.transcript_search),
                        style = MaterialTheme.typography.bodySmall,
                        maxLines = 1,
                        softWrap = false,
                        overflow = TextOverflow.Ellipsis
                    )
                },
                leadingIcon = {
                    Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp))
                },
                trailingIcon = if (query.isNotEmpty()) {
                    {
                        IconButton(onClick = { onQueryChange("") }, modifier = Modifier.size(36.dp)) {
                            Icon(
                                Icons.Rounded.Close,
                                contentDescription = stringResource(R.string.action_clear),
                                modifier = Modifier.size(18.dp)
                            )
                        }
                    }
                } else null,
                singleLine = true,
                textStyle = MaterialTheme.typography.bodyMedium,
                shape = RoundedCornerShape(16.dp),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = { keyboard?.hide() })
            )
            val label = when {
                query.isBlank() -> ""
                matchCount == 0 -> stringResource(R.string.transcript_search_none)
                else -> stringResource(R.string.transcript_search_position, cursor + 1, matchCount)
            }
            if (label.isNotEmpty()) {
                Text(
                    label,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    modifier = Modifier.padding(horizontal = 6.dp)
                )
            }
            IconButton(onClick = onPrev, enabled = matchCount > 0, modifier = Modifier.size(36.dp)) {
                Icon(
                    Icons.Rounded.KeyboardArrowUp,
                    contentDescription = stringResource(R.string.transcript_search_prev),
                    modifier = Modifier.size(20.dp)
                )
            }
            IconButton(onClick = onNext, enabled = matchCount > 0, modifier = Modifier.size(36.dp)) {
                Icon(
                    Icons.Rounded.KeyboardArrowDown,
                    contentDescription = stringResource(R.string.transcript_search_next),
                    modifier = Modifier.size(20.dp)
                )
            }
            IconButton(
                onClick = {
                    onSearchingChange(false)
                    keyboard?.hide()
                },
                modifier = Modifier.size(36.dp)
            ) {
                Icon(
                    Icons.Rounded.Close,
                    contentDescription = stringResource(R.string.action_cancel),
                    modifier = Modifier.size(20.dp)
                )
            }
    }
}

/**
 * 导出逐字稿并经系统分享面板发出(与设置页「分享日志」同一个形状)。
 *
 * **失败必须出声**:面板没弹、界面也没提示,用户看到的就是"点了没反应"(H142 的同一族)。
 * 拼装与落盘都放在 IO 线程 —— 一集几千行的文本拼起来不该占着 UI 线程。
 */
internal suspend fun shareTranscript(
    context: Context,
    episode: Episode,
    segments: List<TranscribedSegment>,
    format: TranscriptExport.Format,
    onFailed: () -> Unit
) {
    try {
        val uri = withContext(Dispatchers.IO) {
            val text = TranscriptExport.build(episode, segments, format)
            val dir = File(context.cacheDir, "shares").apply { mkdirs() }
            val file = File(dir, TranscriptExport.fileName(episode, format))
            file.writeText(text)
            FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        }
        val send = Intent(Intent.ACTION_SEND).apply {
            type = format.mime
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, episode.title)
            clipData = ClipData.newRawUri("transcript", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val chooser = Intent.createChooser(send, context.getString(R.string.transcript_share_title))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(chooser)
    } catch (e: Exception) {
        com.yuyin.reverb.util.Logger.e("Transcript", "share transcript failed", e)
        onFailed()
    }
}

@Composable
private fun Progress(text: String) {
    Column(
        Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        CircularProgressIndicator(Modifier.size(28.dp), strokeWidth = 3.dp)
        Text(
            text,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(top = 12.dp)
        )
    }
}

/**
 * 首次使用时的模型下载进度。
 *
 * 与 [Progress] 的区别只有一处:这里是**确定进度**(线性条 + 百分比 + 已下/总量),
 * 因为 228 MB 在移动网络上是分钟级的,"一个转圈的圈"在这里等于没有信息。
 * 下面那行说明只在下载时出现 —— 它回答的是"为什么要下这么多",下完之后就不该再占屏。
 */
@Composable
private fun ModelProgress(done: Long, total: Long) {
    val fraction = if (total > 0) (done.toFloat() / total).coerceIn(0f, 1f) else 0f
    val pct = (fraction * 100).toInt()
    Column(
        Modifier
            .fillMaxSize()
            .padding(horizontal = 40.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(
            stringResource(
                R.string.model_downloading,
                pct,
                com.yuyin.reverb.util.Bytes.human(done),
                com.yuyin.reverb.util.Bytes.human(total)
            ),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurface,
            textAlign = TextAlign.Center
        )
        LinearProgressIndicator(
            progress = fraction,
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 14.dp)
        )
        Text(
            stringResource(R.string.model_download_hint),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = 14.dp)
        )
    }
}

@Composable
private fun Hint(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    tint: androidx.compose.ui.graphics.Color,
    text: String,
    actionLabel: String?,
    onAction: () -> Unit
) {
    Column(
        Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Icon(icon, contentDescription = null, Modifier.size(38.dp), tint = tint)
        Text(
            text,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = 12.dp, start = 24.dp, end = 24.dp)
        )
        if (actionLabel != null) {
            Button(colors = actionButtonColors(), onClick = onAction, modifier = Modifier.padding(top = 14.dp)) { Text(actionLabel) }
        }
    }
}
