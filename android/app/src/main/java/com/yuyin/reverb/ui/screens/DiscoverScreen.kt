package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import android.Manifest
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.content.pm.PackageManager
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.FormatQuote
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material.icons.rounded.Replay10
import com.yuyin.reverb.ui.components.formatTime
import com.yuyin.reverb.util.ResumeContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Mic
import androidx.compose.material.icons.rounded.Stop
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.LightMode
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.PlayCircleOutline
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.pulltorefresh.PullToRefreshContainer
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.toMutableStateList
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import kotlin.math.roundToInt
import com.yuyin.reverb.R
import android.content.Context
import androidx.compose.material3.Button
import com.yuyin.reverb.AppContainer
import com.yuyin.reverb.data.remote.BilibiliSource
import com.yuyin.reverb.data.remote.OpmlSupport
import com.yuyin.reverb.data.remote.PodcastRepository
import com.yuyin.reverb.BuildConfig
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.HistoryEntry
import com.yuyin.reverb.data.model.GuideEpisode
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.ui.Category
import com.yuyin.reverb.ui.DiscoverState
import com.yuyin.reverb.ui.DiscoverViewModel
import com.yuyin.reverb.ui.REGION_OPTIONS
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.playback.asr.AsrFactory
import com.yuyin.reverb.playback.asr.VoiceSearchController
import com.yuyin.reverb.playback.RadioStation
import com.yuyin.reverb.ui.components.EpisodeListItem
import com.yuyin.reverb.ui.components.FeedAuthDialog
import com.yuyin.reverb.ui.components.GLASS_CHIPS_TOP_PAD
import com.yuyin.reverb.ui.components.GlassChipsRow
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.ui.components.PillChip
import com.yuyin.reverb.ui.components.PodcastListItem
import com.yuyin.reverb.ui.discoverViewModel
import java.util.Locale
import com.yuyin.reverb.data.local.PopularChart
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun DiscoverScreen(onOpen: (Podcast) -> Unit, scrollTopToken: Int = 0, visible: Boolean = true) {
    val vm = discoverViewModel()
    val keyboard = LocalSoftwareKeyboardController.current
    val scope = rememberCoroutineScope()
    val container = (LocalContext.current.applicationContext as ReverbApp).container

    val regionOverride by container.regionStore.override.collectAsStateWithLifecycle()
    val thirdPartyContentEnabled by container.settingsStore.thirdPartyContentEnabled.collectAsStateWithLifecycle()
    val deviceCountry = android.content.res.Resources.getSystem().configuration.locales[0].country
    val region = remember(regionOverride, thirdPartyContentEnabled, deviceCountry) {
        PodcastRepository.catalogRegion(
            thirdPartyContentEnabled,
            regionOverride,
            deviceCountry
        )
    }
    val showRecommended = BuildConfig.CATALOG && thirdPartyContentEnabled
    LaunchedEffect(thirdPartyContentEnabled) {
        if (!thirdPartyContentEnabled) RadioStation.stop()
    }

    val categories = vm.orderedCategories
    val radioMode by PlayerController.radioMode.collectAsStateWithLifecycle()
    val radioPreparingMode by RadioStation.preparingMode.collectAsStateWithLifecycle()
    val radioKind by RadioStation.mode.collectAsStateWithLifecycle()
    val contextualRadio by container.settingsStore.contextualRadio.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val focusManager = LocalFocusManager.current
    var showReorder by remember { mutableStateOf(false) }

    // 搜索历史与语音搜索(1.1.0)
    // 1.1.8:搜索改为独立搜索页 —— 首页只留一条入口,点开才进入输入/历史/结果页;
    // 清空输入框回到搜索历史(仍在搜索页内),返回才回首页推荐,不再把首页内容顶掉。
    var searchOpen by remember { mutableStateOf(false) }
    val searchHistory by container.searchHistoryStore.items.collectAsStateWithLifecycle()
    var showClearSearchHistory by remember { mutableStateOf(false) }
    val voice = remember { VoiceSearchController(context) }
    val voiceState by voice.state.collectAsStateWithLifecycle()
    // 应用内语言(空=跟随系统)已经过 LocaleUtil.wrap,Default 就是生效语言。
    val voiceLocale = Locale.getDefault().toLanguageTag()
    val voiceSupported = AsrFactory.HAS_ENGINE && AsrFactory.supports(voiceLocale)

    val focusRequester = remember { FocusRequester() }
    var voiceIssue by remember { mutableStateOf<Int?>(null) }
    fun editSearch() {
        focusRequester.requestFocus()
        keyboard?.show()
    }
    fun hasMicrophone() = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
        PackageManager.PERMISSION_GRANTED

    fun beginVoice() {
        if (!visible || !searchOpen) return
        voiceIssue = when (voice.start()) {
            VoiceSearchController.StartResult.Started -> {
                keyboard?.hide()
                focusManager.clearFocus()
                null
            }
            VoiceSearchController.StartResult.PermissionDenied -> R.string.voice_permission_denied
            VoiceSearchController.StartResult.Unsupported -> R.string.voice_unsupported
            VoiceSearchController.StartResult.Failed -> R.string.voice_failed
        }
    }
    val settingsLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) {
        // 从设置返回只更新提示，重新录音仍需用户主动点按。
        if (hasMicrophone()) {
            container.settingsStore.microphoneDeclined = false
            voiceIssue = null
        }
    }
    val micPermLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        container.settingsStore.microphoneDeclined = !granted
        if (granted) beginVoice()
        else if (visible && searchOpen) voiceIssue = R.string.voice_permission_denied
    }
    val onMicTap: () -> Unit = {
        when (voiceState) {
            is VoiceSearchController.State.Idle -> when {
                hasMicrophone() -> beginVoice()
                container.settingsStore.microphoneDeclined -> voiceIssue = R.string.voice_permission_denied
                else -> micPermLauncher.launch(Manifest.permission.RECORD_AUDIO)
            }
            is VoiceSearchController.State.Recording -> scope.launch {
                when (val result = voice.stopAndTranscribe(voiceLocale)) {
                    null -> Unit
                    VoiceSearchController.Result.Empty -> voiceIssue = R.string.voice_empty
                    VoiceSearchController.Result.Failed -> voiceIssue = R.string.voice_failed
                    is VoiceSearchController.Result.Recognized -> {
                        vm.onQueryChange(result.text)
                        vm.search(region)
                    }
                }
            }
            is VoiceSearchController.State.Transcribing -> Unit
        }
    }
    fun switchToText() {
        if (voice.state.value != VoiceSearchController.State.Idle) voice.cancel()
        voiceIssue = null
    }
    // 离开发现页就放下麦克风;录到一半的数据不保留、也不识别。
    // 发现页在 tab 外壳里是常驻组合,切 tab 不会走 onDispose,所以可见性也必须驱动取消。
    LaunchedEffect(visible) { if (!visible) voice.cancel() }
    DisposableEffect(Unit) { onDispose { voice.cancel() } }
    fun closeSearch() {
        keyboard?.hide()
        focusManager.clearFocus()
        switchToText()
        // 清空查询同时把 DiscoverViewModel 的 state 复位到 Idle,
        // 否则首页会残留上一次的搜索结果/加载态,推荐列表回不来。
        vm.clearQuery()
        searchOpen = false
    }
    BackHandler(enabled = searchOpen && visible) { closeSearch() }
    val pagerState = rememberPagerState(pageCount = { categories.size })

    // 继续收听:进度在 10s..95% 之间且未播完的历史条目,最新在前,最多 15 条
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val inProgress = remember(history) {
        history.filter {
            !GuideEpisode.isGuide(it.episode.id) && it.durationMs > 0 &&
                it.positionMs in 10_000..(it.durationMs * 0.95).toLong() &&
                !it.played
        }.take(15)
    }

    // 全新用户(既没订阅也没听过任何东西)才展示内置引导音频入口。
    // 一旦有任何使用痕迹就不再出现 —— 它是引导,不是常驻功能。
    val subs by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()
    val guideCompleted by container.settingsStore.guideCompleted.collectAsStateWithLifecycle()
    val firstRun = !guideCompleted && subs.isEmpty() && history.isEmpty()

    if (searchOpen) {
        // 独立搜索页:返回 + 输入框(自动聚焦) + 历史/结果占满整页。
        // 进入时输入框为空,有历史就先铺历史面板;提交后原地出结果;清空回到历史面板;
        // 返回(或系统返回键)才关页,首页推荐原样还在下面。
        var focused by remember { mutableStateOf(false) }
        val radioEnabled by container.settingsStore.radioEnabled.collectAsStateWithLifecycle()
        LaunchedEffect(Unit) { runCatching { focusRequester.requestFocus() } }
        Column(Modifier.fillMaxSize()) {
            Row(
                Modifier
                    .fillMaxWidth()
                    .padding(start = 4.dp, top = 12.dp, end = 12.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(onClick = { closeSearch() }) {
                    Icon(
                        Icons.AutoMirrored.Rounded.ArrowBack,
                        contentDescription = stringResource(R.string.bili_back)
                    )
                }
                Spacer(Modifier.width(4.dp))
                OutlinedTextField(
                    value = vm.query,
                    onValueChange = {
                        switchToText()
                        vm.onQueryChange(it)
                    },
                    modifier = Modifier.weight(1f).focusRequester(focusRequester)
                        .onFocusChanged { focused = it.isFocused },
                    placeholder = {
                        Text(
                            stringResource(if (BuildConfig.CATALOG) R.string.search_hint_edit else R.string.search_hint_url),
                            style = MaterialTheme.typography.bodySmall,
                            maxLines = 1,
                            softWrap = false,
                            overflow = TextOverflow.Ellipsis
                        )
                    },
                    leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
                    trailingIcon = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            if (vm.query.isNotEmpty()) {
                                IconButton(onClick = {
                                    switchToText()
                                    vm.clearQuery()
                                }) {
                                    Icon(Icons.Rounded.Close, contentDescription = stringResource(R.string.action_clear))
                                }
                            }
                            if (voiceSupported) {
                                IconButton(onClick = onMicTap,
                                    enabled = voiceState !is VoiceSearchController.State.Transcribing) {
                                    when (voiceState) {
                                        is VoiceSearchController.State.Idle ->
                                            Icon(Icons.Rounded.Mic, contentDescription = stringResource(R.string.voice_search))
                                        is VoiceSearchController.State.Recording ->
                                            Icon(Icons.Rounded.Stop, contentDescription = stringResource(R.string.voice_stop),
                                                tint = MaterialTheme.colorScheme.error)
                                        is VoiceSearchController.State.Transcribing ->
                                            CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                                    }
                                }
                            }
                        }
                    },
                    singleLine = true,
                    shape = RoundedCornerShape(12.dp),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                    keyboardActions = KeyboardActions(onSearch = {
                        switchToText()
                        keyboard?.hide()
                        val q = vm.query.trim()
                        if (!BuildConfig.CATALOG && !q.startsWith("http://", true) &&
                            !q.startsWith("https://", true) && !BilibiliSource.looksLikeVideo(q)
                        ) {
                            if (q.isNotEmpty()) Toast.makeText(context, R.string.search_url_only, Toast.LENGTH_SHORT).show()
                        } else {
                            vm.search(region)
                        }
                    }),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = MaterialTheme.colorScheme.primary,
                        unfocusedBorderColor = MaterialTheme.colorScheme.outline,
                        cursorColor = MaterialTheme.colorScheme.primary
                    )
                )
            }

            val issue = voiceIssue
            if (issue != null) {
                Row(
                    Modifier.fillMaxWidth().padding(start = 20.dp, end = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(stringResource(issue), Modifier.weight(1f),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurface)
                    when (issue) {
                        R.string.voice_permission_denied -> TextButton(onClick = {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", context.packageName, null))
                            runCatching { settingsLauncher.launch(intent) }
                                .onFailure { voiceIssue = R.string.voice_settings_manual }
                        }) { Text(stringResource(R.string.voice_open_settings)) }
                        R.string.voice_unsupported, R.string.voice_settings_manual ->
                            TextButton(onClick = { voiceIssue = null; editSearch() }) {
                                Text(stringResource(R.string.voice_type))
                            }
                        else -> TextButton(onClick = onMicTap) {
                            Text(stringResource(R.string.voice_record_again))
                        }
                    }
                }
            } else if (focused && vm.query.isEmpty()) {
                val links = mutableListOf("RSS")
                if (radioEnabled) links += stringResource(R.string.search_link_live)
                if (thirdPartyContentEnabled) links += stringResource(R.string.search_link_video)
                Row(
                    Modifier.fillMaxWidth().padding(start = 20.dp, end = 12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        links.joinToString(" · "),
                        modifier = Modifier.weight(1f),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    TextButton(onClick = {
                        // 仅在用户点按后读取纯文本。不解析剪贴板 URI，也不自动提交。
                        val text = runCatching {
                            context.getSystemService(ClipboardManager::class.java)
                                ?.primaryClip?.getItemAt(0)?.text?.toString()?.trim()
                        }.getOrNull()
                        if (text.isNullOrBlank()) {
                            Toast.makeText(context, R.string.search_clip_empty, Toast.LENGTH_SHORT).show()
                        } else {
                            switchToText()
                            vm.onQueryChange(text)
                        }
                    }) { Text(stringResource(R.string.action_paste)) }
                }
            }

            when (val s = vm.state) {
                DiscoverState.Idle -> {
                    if (vm.query.isBlank() && searchHistory.isNotEmpty()) {
                        SearchHistoryPanel(
                            items = searchHistory,
                            onPick = { q ->
                                focusManager.clearFocus()
                                keyboard?.hide()
                                switchToText()
                                vm.onQueryChange(q)
                                vm.search(region)
                            },
                            onDelete = { container.searchHistoryStore.remove(it) },
                            onClearAll = { showClearSearchHistory = true }
                        )
                    }
                }
                DiscoverState.Loading -> LoadingBox()
                DiscoverState.Empty -> SearchMessage(R.string.search_no_match, R.string.search_edit_query, ::editSearch)
                DiscoverState.InvalidAddress -> SearchMessage(R.string.search_bad_link, R.string.search_edit_link, ::editSearch)
                DiscoverState.Unavailable -> SearchMessage(R.string.search_unavailable, R.string.action_retry) {
                    keyboard?.hide()
                    vm.search(region)
                }
                is DiscoverState.Success -> SearchResults(s = s, vm = vm, onOpen = onOpen, scrollTopToken = scrollTopToken)
                is DiscoverState.Live -> LiveResult(s.episode)
            }
        }
    } else {
    Column(Modifier.fillMaxSize()) {
        ScreenHeader(
            // 1.1.8:发现页顶部只留「发现」二字,与追更 / 音阁同形(无副标);
            // 「余音 + 余音绕梁,隽永悠长」整块挪到侧边抽屉顶部(见 ReverbRoot 抽屉头)。
            title = stringResource(R.string.nav_discover),
            titleSizeSp = 24f,
            startInset = 16.dp,
            action = {
                if (showRecommended && !radioMode) {
                    val mode = if (contextualRadio) RadioStation.Mode.CONTEXTUAL else RadioStation.Mode.RANDOM
                    val label = stringResource(if (contextualRadio) R.string.radio_contextual else R.string.radio_start)
                    Button(
                        colors = actionButtonColors(),
                        modifier = Modifier.semantics { contentDescription = label },
                        contentPadding = PaddingValues(horizontal = 14.dp),
                        onClick = {
                            if (!PlayerController.radioMode.value) {
                                RadioStation.configure(
                                    container.repository, region, categories.map { it.genreId },
                                    { container.settingsStore.thirdPartyContentEnabled.value }
                                )
                                scope.launch {
                                    RadioStation.start(mode) {
                                        Toast.makeText(context, R.string.radio_empty, Toast.LENGTH_SHORT).show()
                                    }
                                }
                            }
                        }
                    ) {
                        Icon(Icons.Rounded.PlayArrow, contentDescription = null, modifier = Modifier.size(20.dp))
                        Spacer(Modifier.width(4.dp))
                        Text(stringResource(R.string.mix_start))
                    }
                }
            }
        )
        if (showRecommended && radioMode) {
            PodcastMixControls(
                contextual = radioKind == RadioStation.Mode.CONTEXTUAL,
                preparing = radioPreparingMode != null
            )
        }

        // 1.1.8:首页只留一条不可编辑的搜索入口,点击进独立搜索页(输入/历史/结果都在那一页)。
        // 首页自身恒为分类推荐(或降级渠道的订阅首屏),不再被搜索态顶掉。
        Surface(
            onClick = { searchOpen = true },
            shape = RoundedCornerShape(14.dp),
            color = MaterialTheme.colorScheme.surfaceVariant,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp)
        ) {
            Row(
                Modifier.padding(all = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    Icons.Rounded.Search,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(Modifier.width(12.dp))
                Text(
                    stringResource(if (BuildConfig.CATALOG) R.string.search_hint else R.string.search_hint_url),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.weight(1f)
                )
            }
        }

        if (!BuildConfig.CATALOG || !thirdPartyContentEnabled) {
            // 三方内容关闭:保留搜索、继续收听、已有订阅与内置引导音频,不展示任何节目目录。
            SubscribeStarter(
                continueEntries = inProgress,
                showGuide = firstRun,
                showRecommended = showRecommended,
                scrollTopToken = scrollTopToken
            )
        } else {
            val selectedIndex = pagerState.currentPage.coerceIn(0, (categories.size - 1).coerceAtLeast(0))
            val categoryPad = with(LocalDensity.current) {
                maxOf(GLASS_CHIPS_TOP_PAD, MaterialTheme.typography.labelLarge.lineHeight.toDp() + 18.dp)
            }
            Box(Modifier.fillMaxWidth().weight(1f)) {
                HorizontalPager(
                    state = pagerState,
                    modifier = Modifier.fillMaxSize()
                ) { page ->
                    CategoryPage(
                        vm = vm,
                        category = categories[page],
                        region = region,
                        onOpen = onOpen,
                        continueEntries = inProgress,
                        showGuide = firstRun,
                        topPad = categoryPad,
                        scrollTopToken = scrollTopToken
                    )
                }
                GlassChipsRow(
                    modifier = Modifier.align(Alignment.TopCenter),
                    labels = categories.map { stringResource(it.labelRes) },
                    selected = selectedIndex,
                    progress = { pagerState.currentPage + pagerState.currentPageOffsetFraction },
                    onSelect = { i -> scope.launch { pagerState.animateScrollToPage(i) } },
                    endAction = {
                        IconButton(onClick = { showReorder = true }) {
                            Icon(
                                Icons.Rounded.ExpandMore,
                                contentDescription = stringResource(R.string.reorder_title),
                                tint = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                    }
                )
            }
        }
    }
    }

    if (showClearSearchHistory) {
        AlertDialog(
            onDismissRequest = { showClearSearchHistory = false },
            title = { Text(stringResource(R.string.search_history_clear_title)) },
            text = { Text(stringResource(R.string.search_history_clear_message)) },
            confirmButton = {
                TextButton(onClick = {
                    container.searchHistoryStore.clear()
                    showClearSearchHistory = false
                }) { Text(stringResource(R.string.action_clear_confirm)) }
            },
            dismissButton = {
                TextButton(onClick = { showClearSearchHistory = false }) {
                    Text(stringResource(R.string.action_cancel))
                }
            }
        )
    }

    if (showReorder) {
        ReorderCategoriesDialog(
            initial = categories,
            currentKey = categories[pagerState.currentPage].key,
            onDismiss = { showReorder = false },
            onSave = { order, key ->
                if (order != categories) vm.saveOrder(order)
                val target = order.indexOfFirst { it.key == key }.coerceAtLeast(0)
                showReorder = false
                scope.launch { pagerState.scrollToPage(target) }
            }
        )
    }

    // 粘进来的是私有源且被打回 401:弹一次凭据,保存后用同一地区重搜
    vm.authPrompt?.let { prompt ->
        FeedAuthDialog(
            feedUrl = prompt.feedUrl,
            failed = prompt.failed,
            onDismiss = vm::dismissAuth,
            onSubmit = vm::submitAuth
        )
    }
}

@Composable
private fun PodcastMixControls(contextual: Boolean, preparing: Boolean) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 16.dp)
            .background(MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(14.dp))
            .padding(start = 14.dp, end = 4.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(Modifier.weight(1f)) {
            Text(
                stringResource(if (contextual) R.string.radio_contextual else R.string.radio_start),
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.primary
            )
            Text(
                if (preparing) stringResource(R.string.mix_loading) else current?.title.orEmpty(),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1, overflow = TextOverflow.Ellipsis
            )
        }
        TextButton(enabled = !preparing, onClick = { RadioStation.skip() }) {
            Text(stringResource(R.string.radio_next))
        }
        TextButton(onClick = { RadioStation.stop(pauseEpisode = true) }) {
            Text(stringResource(R.string.mix_end))
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun CategoryPage(
    vm: DiscoverViewModel,
    category: Category,
    region: String,
    onOpen: (Podcast) -> Unit,
    continueEntries: List<HistoryEntry> = emptyList(),
    showGuide: Boolean = false,
    // 悬浮分类玻璃条占掉的高度:列表要能从条下滚过,首项又要从条下露出,全靠这个让位
    topPad: androidx.compose.ui.unit.Dp = androidx.compose.ui.unit.Dp.Unspecified,
    scrollTopToken: Int = 0
) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val override by container.regionStore.override.collectAsStateWithLifecycle()
    var showRegions by remember { mutableStateOf(false) }
    // 切换地区时先保留原榜单和原来源，直到新榜单或离线清单就绪。
    var chart by remember(category.key) { mutableStateOf(vm.cachedCategory(category, region)) }
    var loading by remember(category.key, region) { mutableStateOf(true) }
    val pullState = rememberPullToRefreshState()
    val pulling = pullState.isRefreshing
    LaunchedEffect(category.key, region, pulling) {
        try {
            val fresh = coroutineScope {
                val fetch = async { vm.refreshCategory(category, region) }
                if (pulling) delay(600)
                fetch.await()
            }
            ensureActive()
            val replacement = fresh ?: vm.cachedCategory(category, region)
            if (replacement.podcasts.isNotEmpty()) chart = replacement
            loading = false
        } finally {
            if (pulling) pullState.endRefresh()
        }
    }
    if (showRegions) {
        ChoiceDialog(
            title = stringResource(R.string.dlg_region_title),
            options = REGION_OPTIONS.map { stringResource(it.labelRes) },
            selectedIndex = REGION_OPTIONS.indexOfFirst { it.code == override }.coerceAtLeast(0),
            onPick = { container.regionStore.setOverride(REGION_OPTIONS[it].code); showRegions = false },
            onDismiss = { showRegions = false },
            hint = stringResource(R.string.chart_region_hint)
        )
    }
    val label = when (val origin = chart.source) {
        null -> stringResource(R.string.chart_unknown)
        PopularChart.FYYD -> "fyyd"
        else -> REGION_OPTIONS.firstOrNull { it.code == origin }?.let { stringResource(it.labelRes) }
            ?: Locale("", origin).getDisplayCountry(Locale.getDefault()).ifBlank { origin.uppercase() }
    }
    val chooser: @Composable () -> Unit = {
        TextButton(onClick = { showRegions = true }) {
            if (loading && chart.podcasts.isNotEmpty()) {
                CircularProgressIndicator(Modifier.size(14.dp), strokeWidth = 2.dp)
                Spacer(Modifier.width(6.dp))
            }
            Text(label)
            Icon(Icons.Rounded.ExpandMore, null, Modifier.size(18.dp))
        }
    }

    Box(
        Modifier
            .fillMaxSize()
            .clipToBounds() // 裁掉静止态越界露出的指示器（分类栏下方的白块）
            .nestedScroll(pullState.nestedScrollConnection)
    ) {
        when {
            chart.podcasts.isNotEmpty() -> PodcastResultList(
                header = stringResource(
                    if (chart.bundled) R.string.discover_seed_list else R.string.discover_daily_hot,
                    stringResource(category.labelRes)
                ),
                podcasts = chart.podcasts,
                headerAction = chooser,
                onOpen = onOpen,
                topPad = topPad,
                scrollTopToken = scrollTopToken,
                topContent = when {
                    continueEntries.isNotEmpty() -> { { ContinueListeningStrip(continueEntries) } }
                    showGuide -> { { GuideCard() } }
                    else -> null
                }
            )
            loading -> LoadingBox()
            else -> Column(Modifier.padding(top = topPad)) {
                Box(Modifier.align(Alignment.End)) { chooser() }
                EmptyHint(stringResource(R.string.discover_empty_category, stringResource(category.labelRes)))
            }
        }
        // 跟手下拉指示器;下移躲开悬浮的玻璃分类条,否则转圈被玻璃罩着看不清。
        // m3 1.2 的指示器静止态会留下一个半露的圆(恰从玻璃条下缘透出),所以
        // 不拉不转时干脆不参与组合 —— verticalOffset>0 即正在下拉。
        if (pullState.isRefreshing || pullState.verticalOffset > 0f) {
            PullToRefreshContainer(
                state = pullState,
                modifier = Modifier.align(Alignment.TopCenter).padding(top = topPad)
            )
        }
    }
}

@Composable
private fun ReorderCategoriesDialog(
    initial: List<Category>,
    currentKey: String,
    onDismiss: () -> Unit,
    onSave: (List<Category>, String) -> Unit
) {
    val items = remember { initial.toMutableStateList() }
    fun move(key: String, step: Int) {
        val index = items.indexOfFirst { it.key == key }
        val to = index + step
        if (index in items.indices && to in items.indices) items.add(to, items.removeAt(index))
    }
    // 拖动距离与可见高度共用一把尺，放大后仍按整行换位。
    val rowHeight = with(LocalDensity.current) {
        maxOf(48.dp, MaterialTheme.typography.bodyLarge.lineHeight.toDp() *
            (if (fontScale > 1.3f) 2 else 1) + 8.dp)
    }
    val rowPx = with(LocalDensity.current) { rowHeight.toPx() }
    var dragIndex by remember { mutableIntStateOf(-1) }
    var dragOffsetY by remember { mutableFloatStateOf(0f) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.reorder_title)) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Text(
                    stringResource(R.string.reorder_hint),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(bottom = 8.dp)
                )
                items.forEachIndexed { index, cat ->
                    key(cat.key) {
                        val dragging = index == dragIndex
                        Row(
                            Modifier
                                .fillMaxWidth()
                                .height(rowHeight)
                                .zIndex(if (dragging) 1f else 0f)
                                .graphicsLayer { translationY = if (dragging) dragOffsetY else 0f }
                                .background(
                                    if (dragging) MaterialTheme.colorScheme.surfaceVariant else Color.Transparent,
                                    RoundedCornerShape(8.dp)
                                )
                                .pointerInput(cat.key) {
                                    detectDragGesturesAfterLongPress(
                                        onDragStart = {
                                        // 按条目身份取当前真实位置，避免重排后闭包 index 过期导致抓错行
                                        dragIndex = items.indexOfFirst { it.key == cat.key }
                                        dragOffsetY = 0f
                                    },
                                        onDragEnd = { dragIndex = -1; dragOffsetY = 0f },
                                        onDragCancel = { dragIndex = -1; dragOffsetY = 0f },
                                        onDrag = { change, drag ->
                                            change.consume()
                                            dragOffsetY += drag.y
                                            val cur = dragIndex
                                            val target = cur + (dragOffsetY / rowPx).roundToInt()
                                            if (cur in items.indices && target in items.indices && target != cur) {
                                                items.add(target, items.removeAt(cur))
                                                dragOffsetY -= (target - cur) * rowPx
                                                dragIndex = target
                                            }
                                        }
                                    )
                                }
                                .padding(horizontal = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            val name = stringResource(cat.labelRes)
                            Text(
                                name, style = MaterialTheme.typography.bodyLarge,
                                color = if (cat.key == currentKey) MaterialTheme.colorScheme.primary
                                    else MaterialTheme.colorScheme.onSurface,
                                fontWeight = if (cat.key == currentKey) FontWeight.Bold else FontWeight.Normal,
                                modifier = Modifier.weight(1f).fillMaxHeight()
                                    .clickable { onSave(items.toList(), cat.key) }
                                    .wrapContentHeight(Alignment.CenterVertically)
                            )
                            IconButton(onClick = { move(cat.key, -1) }, enabled = index > 0) {
                                Icon(Icons.Rounded.KeyboardArrowUp, stringResource(R.string.category_move_up, name))
                            }
                            IconButton(onClick = { move(cat.key, 1) }, enabled = index < items.lastIndex) {
                                Icon(Icons.Rounded.KeyboardArrowDown, stringResource(R.string.category_move_down, name))
                            }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = { onSave(items.toList(), currentKey) }) { Text(stringResource(R.string.action_done)) } },
        dismissButton = { TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) } }
    )
}

/**
 * `CATALOG=false` 时的纯 RSS 首屏,**按有没有订阅分成两种布局**。
 *
 * 这条降级路径为合规要求纯 RSS 工具口径时保留:推荐清单是一份挂在官网的 OPML,
 * 点一下**整份导入**,不做“列出来让你挑”的中间页 —— 那等于把目录又搬回应用。
 *
 * 为什么按订阅数分叉:原先不论有 0 个还是几十个订阅,首屏都顶着一大块
 * 「从添加订阅开始 + 导入推荐订阅」。那是给零订阅新用户看的引导,已有一堆订阅的人
 * 每次打开先看它很怪,而且首屏没有任何“我的订阅有什么新的”——那恰恰是播客应用首屏最该有的。
 *
 * 「最新更新」直接用已有的 InboxStore,与顶层「追更」页(`InboxScreen.kt`)是**同一个 store**:
 * 首屏只看最新一截([HOME_LATEST_MAX]),全量管理在那一格。
 */
@Composable
private fun SubscribeStarter(
    continueEntries: List<HistoryEntry>,
    showGuide: Boolean,
    showRecommended: Boolean,
    scrollTopToken: Int = 0
) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val subs by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()

    if (subs.isEmpty()) StarterOnboarding(continueEntries, showGuide, showRecommended, scrollTopToken)
    else HomeFeed(continueEntries, showRecommended, scrollTopToken)
}

/** 零订阅时的引导：说明 + 通栏导入按钮 + 内置引导音频卡。 */
@Composable
private fun StarterOnboarding(
    continueEntries: List<HistoryEntry>,
    showGuide: Boolean,
    showRecommended: Boolean,
    scrollTopToken: Int = 0
) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val scope = rememberCoroutineScope()
    var importing by remember { mutableStateOf(false) }
    val listState = rememberLazyListState()
    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) listState.animateScrollToItem(0)
    }

    LazyColumn(
        state = listState,
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
    ) {
        item {
            Column(Modifier.padding(horizontal = 20.dp, vertical = 8.dp)) {
                Text(
                    stringResource(R.string.starter_title),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Medium
                )
                Spacer(Modifier.height(6.dp))
                Text(
                    stringResource(
                        if (showRecommended) R.string.starter_desc else R.string.starter_desc_local
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(Modifier.height(14.dp))
                if (showRecommended) {
                    Button(
                        colors = actionButtonColors(),
                        onClick = {
                            if (importing) return@Button
                            importing = true
                            scope.launch {
                                val n = importRecommended(context, container)
                                importing = false
                                Toast.makeText(context, importMessage(context, n), Toast.LENGTH_SHORT).show()
                            }
                        },
                        enabled = !importing,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        if (importing) {
                            CircularProgressIndicator(
                                Modifier.size(18.dp),
                                strokeWidth = 2.dp,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                            Spacer(Modifier.width(10.dp))
                            Text(stringResource(R.string.importing))
                        } else {
                            Text(stringResource(R.string.import_recommended))
                        }
                    }
                }
            }
        }
        if (showGuide) item { GuideCard() }
        if (continueEntries.isNotEmpty()) item { ContinueListeningStrip(continueEntries) }
    }
}

/**
 * 首屏「最新更新」这一节的条数上限。见 [HomeFeed] 注释里那两条理由
 * (底部导入入口要够得着 + 这一节是预览,全量在「追更」)。
 */
private const val HOME_LATEST_MAX = 20

/**
 * 有订阅时的首屏：继续收听 + 最新更新 + 底部一行不显眼的导入入口。
 *
 * 整屏是**一个 LazyColumn**（继续收听横条与底部入口都是列表项），不做"固定头 + 可滚列表"
 * —— 那会在小屏上把最新更新压成一条缝。
 *
 * 刷新与「追更」共用 InboxStore：进页 LaunchedEffect(subs) 触发一次，
 * InboxStore 自带防重入，两处同时进入不会重复抓。
 *
 * 这一节读的是 store 的**前 [HOME_LATEST_MAX] 条**而不是全量(2026-10-10 起 store 内存侧不截断了)。
 * 两条理由:① 这一节下面还挂着「导入更多」那一行,全量之后它被顶到几千行以下,再也够不着;
 * ② 这一节的定位是"打开就看到有新内容"的预览,列表管理在底部中间那一格(「追更」)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun HomeFeed(continueEntries: List<HistoryEntry>, showRecommended: Boolean, scrollTopToken: Int = 0) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val scope = rememberCoroutineScope()
    var importing by remember { mutableStateOf(false) }
    val listState = rememberLazyListState()
    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) listState.animateScrollToItem(0)
    }

    val subs by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()
    val episodes by container.inboxStore.episodes.collectAsStateWithLifecycle()
    // 首屏只铺前 HOME_LATEST_MAX 条(理由见函数注释)。store 的列表已按发布时间倒序,
    // 所以 take 拿到的就是最新的那一截;起播传这一截,队列口径与屏上看到的保持一致。
    val homeEpisodes = remember(episodes) { episodes.take(HOME_LATEST_MAX) }
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val pullState = rememberPullToRefreshState()

    // 首刷标记：仅在「有订阅但缓存为空」时显示有界的转圈，刷新结束（成功/失败）即收起，
    // 避免无内容时无限转圈。与 InboxBody 同一策略。
    var firstLoading by remember { mutableStateOf(episodes.isEmpty()) }
    LaunchedEffect(subs) {
        if (subs.isNotEmpty() && episodes.isEmpty()) firstLoading = true
        try {
            container.inboxStore.refresh(subs, container.repository)
        } finally {
            firstLoading = false
        }
    }
    // 下拉刷新：多源刷新可能耗时数秒，不 await 到完成（否则指示器挂很久），
    // 丢到后台跑、指示器只短暂示意。理由同 InboxBody。
    if (pullState.isRefreshing) {
        LaunchedEffect(true) {
            scope.launch { container.inboxStore.refresh(subs, container.repository) }
            delay(600)
            pullState.endRefresh()
        }
    }

    Box(
        Modifier
            .fillMaxSize()
            .clipToBounds() // 裁掉静止态越界露出的指示器（圆圈常驻的根因）
            .nestedScroll(pullState.nestedScrollConnection)
    ) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
        ) {
            if (continueEntries.isNotEmpty()) item { ContinueListeningStrip(continueEntries) }
            item {
                Text(
                    stringResource(R.string.home_latest),
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.Medium,
                    modifier = Modifier.padding(start = 16.dp, top = 4.dp, bottom = 6.dp)
                )
            }
            if (episodes.isNotEmpty()) {
                items(homeEpisodes, key = { it.id }) { ep ->
                    val played = history.firstOrNull { it.episode.id == ep.id }?.played ?: false
                    EpisodeListItem(
                        episode = ep,
                        isCurrent = current?.id == ep.id,
                        isPlaying = isPlaying,
                        onPlay = { PlayerController.playOrToggle(ep, homeEpisodes) },
                        showPodcastTitle = true,
                        played = played,
                        // 不给「标记已播完」:首页这一列是"最新更新",没播过的集在这里标完
                        // 没有任何可见变化(且多数没有历史条目,markPlayed 直接 return)。
                        // 规则与端口径见 Components.kt 的 onTogglePlayed。
                        onPlayNext = { PlayerController.playNext(ep) },
                        onEnqueue = { PlayerController.enqueue(ep) }
                    )
                }
            } else item {
                if (firstLoading) LoadingBox()
                else EmptyHint(stringResource(R.string.inbox_empty_no_updates))
            }
            if (showRecommended) item {
                // 底部导入入口：刻意是文字按钮而非通栏大按钮 —— 对已有订阅的人，
                // 这是个偶尔才用一次的东西。
                Column(
                    Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 6.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    HorizontalDivider(
                        Modifier.padding(bottom = 4.dp),
                        color = MaterialTheme.colorScheme.outline.copy(alpha = 0.6f)
                    )
                    TextButton(
                        onClick = {
                            if (importing) return@TextButton
                            importing = true
                            scope.launch {
                                val n = importRecommended(context, container)
                                importing = false
                                Toast.makeText(context, importMessage(context, n), Toast.LENGTH_SHORT).show()
                                // 订阅集变了，「最新」要跟着重聚合 —— 否则刚导入完首屏还是旧的，
                                // 得等用户去一趟音阁才刷。
                                if (n > 0) {
                                    container.inboxStore.refresh(
                                        container.subscriptionStore.subscriptions.value,
                                        container.repository
                                    )
                                }
                            }
                        },
                        enabled = !importing
                    ) {
                        Text(stringResource(if (importing) R.string.importing else R.string.import_recommended))
                    }
                    Text(
                        stringResource(R.string.starter_have_subs, subs.size),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
        PullToRefreshContainer(state = pullState, modifier = Modifier.align(Alignment.TopCenter))
    }
}

/** 导入结果的提示文案（成功条数 / 清单为空 / 失败）。两处入口共用。 */
private fun importMessage(context: Context, n: Int): String = when {
    n > 0 -> context.getString(R.string.import_done, n)
    n == 0 -> context.getString(R.string.import_none)
    else -> context.getString(R.string.import_failed)
}

/**
 * 拉官网那份推荐 OPML 并整份订阅。返回订阅成功的条数；网络/解析失败返回 -1。
 *
 * 逐个解析 RSS 是为了拿到完整的频道信息（封面 / 作者 / 简介）——OPML 里只有标题与地址，
 * 少了封面订阅列表会是一排占位图。15 条量级顺序请求，配合按钮上的转圈可以接受。
 * 与设置页的 importOpml 是同一套流程，只是来源从本地文件换成官网 URL。
 */
private suspend fun importRecommended(context: Context, container: AppContainer): Int {
    val token = container.repository.directoryToken() ?: return -1
    val url = context.getString(R.string.recommended_opml_url)
    val text = container.repository.httpText(url) ?: return -1
    if (!container.repository.directoryCurrent(token)) return -1
    val urls = OpmlSupport.extractFeedUrls(text)
    if (urls.isEmpty()) return -1
    val podcasts = ArrayList<Podcast>()
    for (u in urls) {
        if (!container.repository.directoryCurrent(token)) return -1
        val fr = runCatching { container.repository.feed(u, token) }.getOrNull()
        if (!container.repository.directoryCurrent(token)) return -1
        if (fr != null) podcasts.add(fr.podcast)
    }
    if (!container.repository.directoryCurrent(token)) return -1
    if (podcasts.isNotEmpty()) container.subscriptionStore.addAll(podcasts)
    com.yuyin.reverb.util.Logger.i("Starter", "导入推荐订阅 ${podcasts.size}/${urls.size}")
    return podcasts.size
}

/**
 * 首次使用时的引导卡：点一下播放随包内置的 30 秒音频。
 *
 * 存在意义是让「全新安装 + 没网」也能走通完整播放链路（播放条/进度/倍速/后台/锁屏），
 * 而不是对着一片空白猜是 App 坏了还是网不通。有任何订阅或收听记录后即不再出现。
 */
@Composable
private fun GuideCard() {
    val context = LocalContext.current
    Row(
        Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 4.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.08f))
            .clickable { PlayerController.play(GuideEpisode.get(context)) }
            .padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(
            Icons.Rounded.PlayCircleOutline,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary
        )
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(
                stringResource(R.string.guide_title),
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.Medium
            )
            Text(
                stringResource(R.string.guide_card_sub),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

/** 继续收听:未听完的历史横滑卡片。封面 + 标题(2 行) + 进度条,点按续播、长按出菜单。 */
@Composable
private fun ContinueListeningStrip(entries: List<HistoryEntry>) {
    if (entries.isEmpty()) return
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val settings = container.settingsStore
    val preview by settings.resumePreview.collectAsStateWithLifecycle()
    val speech by settings.transcriptLanguage.collectAsStateWithLifecycle()
    val language by settings.language.collectAsStateWithLifecycle()
    val playing by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    Column {
        Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.continue_listening), style = MaterialTheme.typography.titleSmall,
                modifier = Modifier.weight(1f))
            IconButton(onClick = { settings.setResumePreview(!preview) }) {
                Icon(if (preview) Icons.Rounded.FormatQuote else Icons.Rounded.VisibilityOff,
                    contentDescription = stringResource(if (preview) R.string.resume_hide else R.string.resume_show),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        LazyRow(
            contentPadding = PaddingValues(horizontal = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            items(entries, key = { it.episode.id }) { h ->
                val ep = h.episode
                val enabled = preview && !(playing && current?.id == ep.id)
                val locale = speech.ifEmpty { language }
                var snippet by remember(h, enabled, locale) { mutableStateOf<String?>(null) }
                LaunchedEffect(h, enabled, locale) {
                    if (!enabled) return@LaunchedEffect
                    snippet = withContext(Dispatchers.IO) {
                        if (!ResumeContext.permits(ep) { container.feedAuthStore.headerForUrl(it) != null }) return@withContext null
                        container.transcriptStore.resumeSentence(ep, locale, h.positionMs)?.let { "“$it”" }
                            ?: container.chapterStore.alignedChapters(ep).lastOrNull { it.startMs <= h.positionMs }?.title
                    }
                }
                ContinueCard(
                    entry = h,
                    snippet = snippet,
                    onClick = { PlayerController.playAt(ep, h.positionMs) },
                    onPlayNext = { PlayerController.playNext(h.episode) },
                    onEnqueue = { PlayerController.enqueue(h.episode) },
                    // 「删除」这一条就是标记已播完:横条的数据源**是历史列表**
                    // (进度 10s..95% 且未播完),markPlayed 一置它当场从横条消失,
                    // 而进度仍留在音阁 · 历史里,从那里「标记未播完」即可复原。
                    // 所以这里不叫"删除"、也不给 HistoryStore 加 remove —— 见 ContinueCard 注释。
                    onMarkPlayed = { container.historyStore.markPlayed(h.episode.id, true) }
                )
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ContinueCard(
    entry: HistoryEntry,
    snippet: String?,
    onClick: () -> Unit,
    onPlayNext: () -> Unit,
    onEnqueue: () -> Unit,
    onMarkPlayed: () -> Unit
) {
    val progress = if (entry.durationMs > 0)
        (entry.positionMs.toFloat() / entry.durationMs).coerceIn(0f, 1f) else 0f
    val context = LocalContext.current
    var menuOpen by remember { mutableStateOf(false) }
    /**
     * 按下点(相对卡片左上角),菜单以它为锚点。与 `EpisodeListItem` 同一套理由:
     * 锚点若挂在卡片外的容器上,Material 会把菜单左边缘对齐容器左边缘,
     * 于是无论按在哪张卡,菜单都贴屏幕最左弹出,跟手指没关系。
     */
    var pressPoint by remember { mutableStateOf(Offset.Zero) }
    Box {
        Column(
            Modifier
                .width(270.dp)
                .clip(RoundedCornerShape(16.dp))
                .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.07f))
                .pointerInput(Unit) {
                    // Initial 阶段只「偷看」按下位置、不消费事件 —— 否则和 combinedClickable
                    // 抢同一个指针,点击/长按都会失效。
                    awaitEachGesture {
                        val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                        pressPoint = down.position
                    }
                }
                .combinedClickable(onClick = onClick, onLongClick = { menuOpen = true })
                .padding(start = 14.dp, end = 14.dp, top = 14.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                com.yuyin.reverb.ui.components.Artwork(entry.episode.artworkUrl, size = 52, corner = 10)
                Spacer(Modifier.width(12.dp))
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(entry.episode.title, style = MaterialTheme.typography.titleSmall, maxLines = 2,
                        overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
                    Text(entry.episode.podcastTitle, style = MaterialTheme.typography.bodySmall, maxLines = 1,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
                }
            }
            if (!snippet.isNullOrBlank()) {
                Spacer(Modifier.height(10.dp))
                Text(snippet, style = MaterialTheme.typography.bodyMedium, maxLines = 2,
                    overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
            }
            Spacer(Modifier.height(10.dp))
            LinearProgressIndicator(
                progress = { progress },
                modifier = Modifier.fillMaxWidth().height(3.dp),
                color = MaterialTheme.colorScheme.primary,
                trackColor = MaterialTheme.colorScheme.surfaceVariant
            )
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                val clock = formatTime(entry.positionMs)
                val label = stringResource(R.string.resume_at, clock)
                Icon(Icons.Rounded.PlayArrow, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(18.dp))
                Text(clock, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.weight(1f).semantics { contentDescription = label })
                TextButton(onClick = { PlayerController.playAt(entry.episode, (entry.positionMs - 10_000L).coerceAtLeast(0)) }) {
                    Icon(Icons.Rounded.Replay10, null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(stringResource(R.string.resume_back), style = MaterialTheme.typography.labelMedium)
                }
            }
        }
        // 零尺寸锚点:自身不占布局,只把菜单原点挪到手指按下处(贴边由 Compose 自行翻转)
        Box(Modifier.offset { IntOffset(pressPoint.x.roundToInt(), pressPoint.y.roundToInt()) }) {
            DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.queue_play_next)) },
                    onClick = { menuOpen = false; onPlayNext() }
                )
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.queue_add)) },
                    onClick = {
                        menuOpen = false
                        onEnqueue()
                        // 入队结果在别页,这里界面上没有任何变化 —— 不提示等于没按上
                        Toast.makeText(context, R.string.queue_added, Toast.LENGTH_SHORT).show()
                    }
                )
                // 卡片能出现在这条横里就说明它未播完(过滤条件如此),所以只给单向的
                // 「标记已播完」,不做行组件那个 已播/未播 切换。
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.mark_played)) },
                    onClick = { menuOpen = false; onMarkPlayed() }
                )
            }
        }
    }
}

/** 搜索结果只有一条直播流时的形态。 */
@Composable
private fun LiveResult(ep: Episode) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    // 不复用 [SearchResults]:那一页的两个分段是「节目 / 单集」的目录语义,而直播流既不是节目
    // 也不是单集 —— 没有信息页可进、没有下载、没有进度。这里只给一行 + 一句说明:点即播,停即停。
    Column(Modifier.fillMaxSize()) {
        Text(
            stringResource(R.string.live_result_header),
            style = MaterialTheme.typography.titleSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)
        )
        EpisodeListItem(
            episode = ep,
            isCurrent = current?.id == ep.id,
            isPlaying = isPlaying,
            onPlay = { PlayerController.playOrToggle(ep) },
            // 直播流没有"整集"可存,下载给了也是一个永远下不完的条目
            downloadDisabled = true,
            sourceTag = stringResource(R.string.live_tag),
        )
        Text(
            stringResource(R.string.live_result_hint),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp)
        )
    }
}

/** 搜索结果：单集 / 节目 两个分段。单集点击即播，节目点进详情。 */
@Composable
private fun SearchResults(
    s: DiscoverState.Success,
    vm: DiscoverViewModel,
    onOpen: (Podcast) -> Unit,
    scrollTopToken: Int = 0
) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val episodeListState = rememberLazyListState()
    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) episodeListState.animateScrollToItem(0)
    }
    // 默认停在「单集」；若本次无单集则落到「节目」，避免进来一片空白
    var tab by remember(s) { mutableIntStateOf(if (s.episodes.isNotEmpty()) 0 else 1) }
    // 单集这一列是两路拼起来的(Apple 在前、B 站在后),一个表头装不下两个来源,
    // 所以来源落在每一行上 —— 滚到哪一条都看得见它来自哪儿。
    val videoTag = stringResource(R.string.search_source_video)
    val appleTag = stringResource(R.string.search_source_apple)

    Column(Modifier.fillMaxSize()) {
        Row(
            Modifier.padding(horizontal = 16.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            SearchTabChip(
                selected = tab == 0,
                text = "${stringResource(R.string.search_tab_episodes)} (${s.episodes.size})",
                onClick = { tab = 0 }
            )
            SearchTabChip(
                selected = tab == 1,
                text = "${stringResource(R.string.search_tab_shows)} (${s.podcasts.size})",
                onClick = { tab = 1 }
            )
        }
        if (tab == 0) {
            if (s.episodes.isEmpty()) {
                SearchMessage(R.string.search_empty_episodes, R.string.search_reset_filter) { tab = 1 }
            } else {
                LazyColumn(
                    state = episodeListState,
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
                ) {
                    items(s.episodes) { ep ->
                        val played = history.firstOrNull { it.episode.id == ep.id }?.played ?: false
                        EpisodeListItem(
                            episode = ep,
                            isCurrent = current?.id == ep.id,
                            isPlaying = isPlaying,
                            onPlay = { PlayerController.playOrToggle(ep, s.episodes) },
                            showPodcastTitle = true,
                            // 视频来源的行内伪地址是 `bilibili://…`,其余都是 Apple 那一路的单集
                            sourceTag = if (BilibiliSource.isPseudo(ep.feedUrl)) videoTag else appleTag,
                            played = played,
                            // 同样不给「标记已播完」(2026-10-17 两端口径统一):搜索结果是一堆
                            // 不相干的集,标完这一列不重排、行内只把标题压暗,而没播过的集压根
                            // 没有历史条目可改。已播过的照常显示压暗 + 打勾。
                            onPlayNext = { PlayerController.playNext(ep) },
                            onEnqueue = { PlayerController.enqueue(ep) }
                        )
                    }
                    // 1.1.4:视频搜索结果支持翻页(单页 20 条,「加载更多」追加 B 站下一页)。
                    if (s.episodes.any { BilibiliSource.isPseudo(it.feedUrl) } && !vm.noMoreEpisodes) {
                        item {
                            Box(
                                Modifier.fillMaxWidth().padding(vertical = 16.dp),
                                contentAlignment = Alignment.Center
                            ) {
                                if (vm.loadingMoreEpisodes) {
                                    CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                                } else {
                                    TextButton(onClick = { vm.loadMoreEpisodes() }) {
                                        Text(stringResource(R.string.search_load_more))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } else {
            if (s.podcasts.isEmpty()) {
                SearchMessage(R.string.search_empty_shows, R.string.search_reset_filter) { tab = 0 }
            } else {
                PodcastResultList(
                    // 表头也走同一套短名:同一个屏幕上「B 站」与「Bilibili」两种写法会显得像两个源
                    header = stringResource(
                        R.string.discover_source,
                        when {
                            s.source.startsWith("Bilibili") -> videoTag
                            s.source.startsWith("Apple") -> appleTag
                            else -> s.source
                        }
                    ),
                    podcasts = s.podcasts,
                    onOpen = onOpen,
                    scrollTopToken = scrollTopToken
                )
            }
        }
    }
}

@Composable
private fun SearchMessage(message: Int, action: Int, onAction: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp, vertical = 28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text(stringResource(message), style = MaterialTheme.typography.bodyLarge)
        TextButton(onClick = onAction) { Text(stringResource(action)) }
    }
}

@Composable
private fun SearchTabChip(selected: Boolean, text: String, onClick: () -> Unit) {
    PillChip(selected = selected, text = text, onClick = onClick)
}

@Composable
private fun PodcastResultList(
    header: String,
    podcasts: List<Podcast>,
    onOpen: (Podcast) -> Unit,
    headerAction: (@Composable () -> Unit)? = null,
    topContent: (@Composable () -> Unit)? = null, // 列表首项(如“继续收听”横条),随列表一起滚动
    // 悬浮分类玻璃条的让位:列表视口从条下开始,首项要滚出条上方
    topPad: androidx.compose.ui.unit.Dp = androidx.compose.ui.unit.Dp(0f),
    /**
     * 双击底部 tab 回顶的触发器(见 `ReverbRoot.MainShell`)。只认"变没变",
     * 0 是初始值 —— `LaunchedEffect` 首次挂载也会跑一次,`> 0` 把那一趟挡掉。
     */
    scrollTopToken: Int = 0
) {
    val listState = rememberLazyListState()
    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) listState.animateScrollToItem(0)
    }
    LazyColumn(
        state = listState,
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(
            top = topPad,
            bottom = 24.dp + LocalGlassBottomPad.current
        )
    ) {
        if (topContent != null) {
            item {
                topContent()
                Spacer(Modifier.height(24.dp))
            }
        }
        item {
            Row(
                Modifier.fillMaxWidth().padding(start = 16.dp, end = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    header, style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.weight(1f).padding(vertical = 4.dp)
                )
                headerAction?.invoke()
            }
        }
        items(podcasts) { p ->
            PodcastListItem(p) { onOpen(p) }
        }
    }
}

/** 「最近搜索」面板:点一条直接检索,右侧 × 单条删除,顶部「清空」走确认对话框。 */
@Composable
private fun SearchHistoryPanel(
    items: List<String>,
    onPick: (String) -> Unit,
    onDelete: (String) -> Unit,
    onClearAll: () -> Unit
) {
    Column(Modifier.fillMaxSize().padding(horizontal = 16.dp)) {
        Row(
            Modifier.fillMaxWidth().padding(vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                stringResource(R.string.search_history_title),
                style = MaterialTheme.typography.titleSmall,
                modifier = Modifier.weight(1f)
            )
            TextButton(onClick = onClearAll) {
                Text(stringResource(R.string.action_clear_confirm))
            }
        }
        LazyColumn(Modifier.fillMaxSize()) {
            items(items, key = { it }) { q ->
                Row(
                    Modifier.fillMaxWidth().clickable { onPick(q) }.padding(vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        Icons.Rounded.History, contentDescription = null,
                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(Modifier.width(10.dp))
                    Text(
                        q, style = MaterialTheme.typography.bodyMedium,
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f)
                    )
                    IconButton(onClick = { onDelete(q) }) {
                        Icon(
                            Icons.Rounded.Close,
                            contentDescription = stringResource(R.string.action_delete),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.size(16.dp)
                        )
                    }
                }
                HorizontalDivider()
            }
        }
    }
}
