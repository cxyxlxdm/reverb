package com.yuyin.reverb.ui

import android.app.Activity
import android.net.Uri
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.data.local.NavigationStore
import com.yuyin.reverb.data.local.Destinations
import com.yuyin.reverb.ui.screens.navBarState
import com.yuyin.reverb.ui.screens.navTab
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkOut
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.Snackbar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import com.yuyin.reverb.ui.components.MINI_MORPH_SLOPE
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.DissolveLayer
import com.yuyin.reverb.ui.components.DissolveRequest
import com.yuyin.reverb.ui.components.GlassNavBar
import com.yuyin.reverb.ui.components.GLASS_BAR_H
import com.yuyin.reverb.ui.components.LocalNavLayout
import com.yuyin.reverb.ui.components.rememberNavLayout
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.ui.components.LocalOpenPodcastChannel
import com.yuyin.reverb.ui.components.LocalThirdPartyContentEnabled
import com.yuyin.reverb.ui.components.MINI_GAP
import com.yuyin.reverb.ui.components.MINI_H
import com.yuyin.reverb.ui.components.MINI_MORPH_DAMP
import com.yuyin.reverb.ui.components.MINI_MORPH_STIFFNESS
import com.yuyin.reverb.ui.components.MiniPlayer
import com.yuyin.reverb.ui.screens.AboutScreen
import com.yuyin.reverb.ui.screens.DiscoverScreen
import com.yuyin.reverb.ui.screens.LibraryScreen
import com.yuyin.reverb.ui.screens.LibrarySectionScreen
import com.yuyin.reverb.ui.screens.LicensesScreen
import com.yuyin.reverb.ui.screens.ListenStatsScreen
import com.yuyin.reverb.ui.screens.PlayerScreen
import com.yuyin.reverb.ui.screens.PodcastDetailScreen
import com.yuyin.reverb.ui.screens.QueueScreen
import com.yuyin.reverb.ui.screens.FeedScreen
import com.yuyin.reverb.ui.screens.SettingsScreen
import com.yuyin.reverb.ui.screens.StampsScreen
import com.yuyin.reverb.update.SelfUpdateHost
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withTimeoutOrNull

/**
 * 外层导航：全屏页面（tab 外壳 / 播放器 / 设置 / 关于 / 开源）互不共享底部栏，
 * 跳转这些页面时整个 tab 外壳作为一个整体转场，不存在底部栏占位变化 → 无上下闪动。
 */
@Composable
fun ReverbRoot(openPlayerSignal: Int = 0, openEpisodeId: String? = null) {
    val rootNav = rememberNavController()
    val context = LocalContext.current
    val thirdPartyContentEnabled by
        (context.applicationContext as ReverbApp).container.settingsStore
            .thirdPartyContentEnabled.collectAsStateWithLifecycle()

    // 这里**不再**申请通知权限。原先是一进来就无条件弹,与隐私政策写明的
    // 「仅在你主动开启『订阅更新提醒』时征求你的同意」不符,也属于"启动即申请非必要权限"。
    // 改到设置页那个开关里申请(与「真实频谱」同一范式:授权成功才落地开关)。

    /**
     * 播放页是不是**从桌面卡片**推进来的。
     *
     * 用来决定返回语义(与鸿蒙 H269 同一个判据):卡片来的那一层,系统返回与页内折叠
     * **直接退出 App**,不再先退回首页让用户按第二次;应用内展开(迷你条 / 播放批注)
     * 照旧 pop 回首页。判据还要加上"播放页下面只剩首页"—— 用户自己从播放页进了频道页、
     * 再退回来时,栈里已经有他建的页面,不该被这一位吞掉。
     */
    var playerFromWidget by remember { mutableStateOf(false) }
    /** 等待冷启动恢复期间盖住首页那一帧;导航完成后留 320ms 再揭(与鸿蒙 widgetBootCover 同一条)。 */
    var bootCover by remember { mutableStateOf(openPlayerSignal > 0) }
    /** 深链 `library/{section}` 的段 id:只交给常驻 main 外壳,不在路由里直接画二级页。 */
    var libSectionRequest by remember { mutableStateOf<String?>(null) }

    fun exitFromWidgetCard() {
        (context as? Activity)?.finishAndRemoveTask()
    }

    // 应用内打开播放页的入口要**清掉来路位**:从卡片进来过一次之后,后面再从迷你条展开
    // 的播放页不该继续继承"返回即退出"。
    fun openPlayerInApp() {
        playerFromWidget = false
        rootNav.navigate("player")
    }

    // 通知栏 / 桌面小组件点击进来（openPlayerSignal 自增）时打开播放页
    LaunchedEffect(openPlayerSignal) {
        if (openPlayerSignal <= 0) {
            bootCover = false
            return@LaunchedEffect
        }
        if (rootNav.currentDestination?.route == "player") {
            playerFromWidget = true
            bootCover = false
            return@LaunchedEffect
        }
        bootCover = true
        if (PlayerController.current.value == null && openEpisodeId == null) {
            bootCover = false
            return@LaunchedEffect
        }
        if (PlayerController.current.value == null) {
            val container = (context.applicationContext as ReverbApp).container
            container.historyStore.history.value
                .firstOrNull { it.episode.id == openEpisodeId }
                ?.episode
                ?.let { PlayerController.prepare(it) }
        }
        val ready = PlayerController.current.value != null ||
            withTimeoutOrNull(3_000) { PlayerController.current.first { it != null } } != null
        if (ready) {
            playerFromWidget = true
            rootNav.navigate("player") { launchSingleTop = true }
            delay(320)
        }
        bootCover = false
    }

    // 「点封面/头像进频道页」的入口:在 NavHost 外层提供一次,列表行、待播那一行、
    // 迷你播放条各自按 `episode.feedUrl` 判可点不可点(见 Components.kt coverChannelJump)。
    val openPodcastChannel: (Episode) -> Unit = remember(rootNav) {
        { episode -> rootNav.openPodcast(episode.feedUrl, episode.podcastTitle, "", episode.artworkUrl) }
    }

    CompositionLocalProvider(
        LocalNavLayout provides rememberNavLayout(navBarState().first.items.map { navTab(it).label }),
        LocalOpenPodcastChannel provides openPodcastChannel,
        LocalThirdPartyContentEnabled provides thirdPartyContentEnabled
    ) {
        Box(Modifier.fillMaxSize()) {
            NavHost(navController = rootNav, startDestination = "main") {
                composable("main") {
                    MainShell(
                        rootNav,
                        onOpenPlayer = { openPlayerInApp() },
                        sectionRequest = libSectionRequest,
                        onSectionConsumed = { libSectionRequest = null }
                    )
                }
                // 频道详情作为全屏页(与播放页/设置同级),整体转场,避免进详情时底部栏收起导致的上下闪动;
                // 仍在底部保留迷你播放条,不显示 tab。
                composable("podcast/{feed}") { entry ->
                    val feed = entry.arguments?.getString("feed").orEmpty()
                    FloatingMini(
                        onExpand = { openPlayerInApp() },
                        onOpenQueue = { rootNav.navigate("queue") },
                        miniCoverOpensChannel = false
                    ) {
                        val preview = remember(entry) {
                            val saved = entry.savedStateHandle
                            Podcast(feed, saved["showTitle"] ?: "", saved["showAuthor"] ?: "",
                                saved["showArtwork"] ?: "", feed)
                        }
                        PodcastDetailScreen(preview, onBack = { rootNav.popBackStack() })
                    }
                }
                // 深链兼容:外部仍可用 `library/{section}` 直达音阁某一项。这里只做桥接 ——
                // 把段 id 交给常驻的 main 外壳,立刻回 main。原来在路由里直接画二级页,
                // 返回时 main 被 dispose 重建成三页(Pixel 3 实测 Skipped 94 帧)。
                composable("library/{section}") { entry ->
                    val section = entry.arguments?.getString("section").orEmpty()
                    LaunchedEffect(section) {
                        libSectionRequest = section
                        rootNav.navigate("main") {
                            popUpTo(entry.destination.route ?: "library/{section}") { inclusive = true }
                            launchSingleTop = true
                        }
                    }
                    // 桥接那一帧用背景色盖住,避免闪白。
                    Box(
                        Modifier
                            .fillMaxSize()
                            .background(MaterialTheme.colorScheme.background)
                    )
                }
                composable("player") { playerEntry ->
                    FullScreen {
                        val fromWidgetCard = playerFromWidget &&
                            rootNav.previousBackStackEntry?.destination?.route == "main"
                        BackHandler(enabled = fromWidgetCard) { exitFromWidgetCard() }
                        PlayerScreen(
                            onClose = {
                                playerFromWidget = false
                                rootNav.popBackStack()
                                PlayerController.closeWithUndo()
                            },
                            onBack = back@{
                                // 试听结束及用户手动关闭可能在同一帧发生。
                                if (rootNav.currentBackStackEntry != playerEntry) return@back
                                if (fromWidgetCard) {
                                    exitFromWidgetCard()
                                } else {
                                    playerFromWidget = false
                                    rootNav.popBackStack()
                                }
                            },
                            onOpenChannel = openPodcastChannel,
                            onOpenQueue = { rootNav.navigate("queue") }
                        )
                    }
                }
                composable("queue") {
                    FloatingMini(onExpand = { openPlayerInApp() }, onOpenQueue = {}) {
                        QueueScreen(onBack = { rootNav.popBackStack() })
                    }
                }
                composable("navigation-editor") {
                    com.yuyin.reverb.ui.screens.LayoutEditor { rootNav.popBackStack() }
                }
                composable("settings") {
                    FullScreen {
                        SettingsScreen(
                            editNavigation = { rootNav.navigate("navigation-editor") { launchSingleTop = true } },
                            openDestination = { libSectionRequest = "root:$it"; rootNav.popBackStack() },
                            onBack = { rootNav.popBackStack() },
                            onOpenAbout = { rootNav.navigate("about") },
                            onOpenLicenses = { rootNav.navigate("licenses") }
                        )
                    }
                }
                composable("footprint") { FullScreen { StampsScreen(onBack = { rootNav.popBackStack() }) } }
                composable("listen_stats") { FullScreen { ListenStatsScreen(onBack = { rootNav.popBackStack() }) } }
                composable("about") { FullScreen { AboutScreen(onBack = { rootNav.popBackStack() }) } }
                composable("licenses") { FullScreen { LicensesScreen(onBack = { rootNav.popBackStack() }) } }
            }
            val undoClose by PlayerController.undoClose.collectAsStateWithLifecycle()
            undoClose?.let { undo ->
                Snackbar(
                    modifier = Modifier.align(Alignment.BottomCenter).navigationBarsPadding()
                        .padding(start = 16.dp, end = 16.dp, bottom = 80.dp),
                    action = { TextButton(onClick = undo) {
                        Text(stringResource(R.string.action_undo), color = MaterialTheme.colorScheme.inversePrimary)
                    } }
                ) { Text(stringResource(R.string.player_closed)) }
            }
            // 只有自分发版显示应用更新弹窗。
            SelfUpdateHost()
            // 卡片冷启动时从「首页」到「播放页」之间那一帧必须盖住。
            if (bootCover) {
                Box(
                    Modifier
                        .fillMaxSize()
                        .background(MaterialTheme.colorScheme.background)
                )
            }
        }
    }
}

/** 外层全屏页无 Scaffold，需自行铺主题背景并避开系统状态栏/导航栏。 */
@Composable
private fun FullScreen(content: @Composable () -> Unit) {
    Box(
        Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
    ) {
        Box(Modifier.fillMaxSize().systemBarsPadding()) {
            content()
        }
    }
}

/** 一级入口不抢占内容页手势，设置常驻音阁，隐藏音阁时由当前页提供。 */
@Composable
private fun MainShell(
    rootNav: NavHostController,
    onOpenPlayer: () -> Unit,
    /// 深链 `library/{section}` 送进来的段 id;消费后由 [onSectionConsumed] 清掉。
    sectionRequest: String? = null,
    onSectionConsumed: () -> Unit = {}
) {
    /**
     * 三个顶层 tab **不走导航栈**,叠在同一个 Box 里用 [tabKept] 切换。
     *
     * 为什么不走 NavHost:切走的那一页被整个 dispose,切回来要从零 compose,
     * 进页刷新会重跑(见 2026-09-28 差分记录:发现 → 音阁 Skipped=31 ≈ 517ms)。
     * 叠层之后每页只在**第一次被选中**时建一次,之后切换只是翻一个整数。
     */
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    // 稳定页号:发现 0 / 追更 2 / 音阁 3(电台 1 与设置 4 已从底栏移走,编号不复用)。
    // 电台挪进音阁子页后不再受 radioEnabled 影响底栏格数 —— 三格恒定。
    val localContext = LocalContext.current
    val store = NavigationStore.get(localContext)
    LaunchedEffect(store, localContext) {
        val labels = Destinations.scenes.zip(listOf(R.string.mod_daily, R.string.mod_commute, R.string.mod_sleep))
        store.removedFromScenes.collect { affected ->
            val text = labels.filter { it.first in affected }.joinToString(" · ") { localContext.getString(it.second) }
            android.widget.Toast.makeText(localContext, localContext.getString(R.string.mod_remove) + " · " + text,
                android.widget.Toast.LENGTH_LONG).show()
        }
    }
    val state by store.state.collectAsStateWithLifecycle()
    val (scene, choices) = navBarState()
    val kinds = scene.items
    val tabs = kinds.map { navTab(it) }
    var selectedKind by rememberSaveable { mutableStateOf(scene.home) }
    var activeScene by rememberSaveable { mutableStateOf(state.activeScene) }
    var temporary by rememberSaveable { mutableStateOf(false) }
    val selectedIndex = kinds.indexOf(selectedKind).coerceAtLeast(0)
    val pages = rememberSaveableStateHolder()
    var seenDiscover by rememberSaveable { mutableStateOf(false) }
    var seenFeed by rememberSaveable { mutableStateOf(false) }
    var seenLibrary by rememberSaveable { mutableStateOf(false) }
    var discoverTopToken by rememberSaveable { mutableIntStateOf(0) }
    var feedTopToken by rememberSaveable { mutableIntStateOf(0) }
    var libraryTopToken by rememberSaveable { mutableIntStateOf(0) }

    /**
     * 音阁二级页不走 NavHost:路由一切走,整个 main 就被 dispose,返回时三页从零 compose
     * (Pixel 3 实测一次返回 Skipped 94 帧 ≈ 1.5s)。改成外壳内的叠层后,返回只是清一个字符串,
     * 发现 / 追更 / 音阁三页始终留在组合里,不重新测量布局。
     */
    var openSection by rememberSaveable { mutableStateOf<String?>(null) }
    LaunchedEffect(state.revision, kinds, choices, sectionRequest) {
        if (activeScene != state.activeScene || selectedKind !in kinds && (!temporary || selectedKind !in choices)) {
            selectedKind = scene.home
            activeScene = state.activeScene
            temporary = false
            openSection = null
        }
        if (openSection in state.disabled || openSection == "radio" && "radio" !in choices) openSection = null
        if (sectionRequest != null) {
            val target = sectionRequest.removePrefix("root:")
            if (sectionRequest.startsWith("root:") && target in choices) {
                selectedKind = target
                temporary = target !in kinds
                openSection = null
            } else if (sectionRequest in choices.map(Destinations::section) || sectionRequest == "fav") {
                openSection = sectionRequest
            }
            onSectionConsumed()
        }
        if (selectedKind == "discover") seenDiscover = true
        if (selectedKind == "inbox") seenFeed = true
        if (selectedKind == "library") seenLibrary = true
    }
    val moduleReselect = remember { kotlinx.coroutines.flow.MutableSharedFlow<Unit>(extraBufferCapacity = 1) }
    fun requestScrollTop(i: Int) {
        when (kinds.getOrNull(i)) {
            "discover" -> discoverTopToken++
            "inbox" -> feedTopToken++
            "library" -> libraryTopToken++
            selectedKind -> moduleReselect.tryEmit(Unit)
        }
    }
    var discoveringForFeed by rememberSaveable { mutableStateOf(false) }
    fun select(i: Int) {
        discoveringForFeed = false
        val kind = kinds.getOrNull(i) ?: scene.home
        temporary = false
        if (kind == "discover") seenDiscover = true
        if (kind == "inbox") seenFeed = true
        if (kind == "library") seenLibrary = true
        selectedKind = kind
    }

    if (discoveringForFeed) {
        val subscriptions by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()
        LaunchedEffect(subscriptions.isNotEmpty()) {
            if (subscriptions.isNotEmpty()) select(kinds.indexOf("inbox"))
        }
    }

    val density = LocalDensity.current
    val listenStats by container.listenStatsStore.stats.collectAsStateWithLifecycle()
    val totalListenMs = listenStats.sumOf { it.listenedMs }
    fun openSettings() { rootNav.navigate("settings") }
    BackHandler(enabled = openSection == null && selectedKind != scene.home) { select(kinds.indexOf(scene.home)) }
    BackHandler(enabled = openSection != null) { openSection = null }

    var overlayPx by remember { mutableIntStateOf(0) }
    val bottomPad = remember(overlayPx, density) { with(density) { overlayPx.toDp() } + 8.dp }

    val currentEpisode by PlayerController.current.collectAsStateWithLifecycle()
    val playing = currentEpisode != null
    var collapsed by remember(playing, selectedKind, openSection) { mutableStateOf(false) }
    val threshold = with(density) { MINI_MORPH_SLOPE.toPx() }
    val scroll = remember(threshold, playing, selectedKind, openSection) {
        object : NestedScrollConnection {
            private var distance = 0f
            fun restore() {
                distance = 0f
                collapsed = false
            }
            override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource): Offset {
                if (!playing || openSection != null || source != NestedScrollSource.Drag) return Offset.Zero
                val dy = -consumed.y
                if (dy * distance < 0f) distance = 0f
                distance += dy
                if (distance >= threshold) {
                    distance = 0f
                    collapsed = true
                } else if (distance <= -threshold) restore()
                return Offset.Zero
            }
        }
    }
    /// 关闭播放条的粒子消散请求(tab 外壳一份,FloatingMini 自己另有一份 —— 两个外壳互不可见)。
    val dissolve = remember { DissolveRequest() }

    Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).statusBarsPadding()) {
        CompositionLocalProvider(
            LocalGlassBottomPad provides bottomPad,
            com.yuyin.reverb.ui.screens.LocalSettingsShortcut provides
                (if ("library" !in kinds) ::openSettings else null)
        ) {
            if (seenDiscover || selectedKind == "discover") Box(
                Modifier
                    .fillMaxSize()
                    .zIndex(if (selectedKind == "discover") Z_VISIBLE else Z_HIDDEN)
                    .tabKept(selectedKind != "discover")
                    .nestedScroll(scroll)
            ) {
                DiscoverScreen(
                    onOpen = { p -> rootNav.openPodcast(p.feedUrl, p.title, p.author, p.artworkUrl) },
                    scrollTopToken = discoverTopToken,
                    visible = selectedKind == "discover"
                )
            }
            if (seenFeed || selectedKind == "inbox") {
                Box(
                    Modifier
                        .fillMaxSize()
                        .zIndex(if (selectedKind == "inbox") Z_VISIBLE else Z_HIDDEN)
                        .tabKept(selectedKind != "inbox")
                        .nestedScroll(scroll)
                ) {
                    FeedScreen(visible = selectedKind == "inbox", scrollTopToken = feedTopToken, onDiscover = {
                        selectedKind = "discover"
                        seenDiscover = true
                        temporary = "discover" !in kinds
                        discoverTopToken++
                        discoveringForFeed = true
                    })
                }
            }
            if (seenLibrary || selectedKind == "library") {
                Box(
                    Modifier
                        .fillMaxSize()
                        .zIndex(if (selectedKind == "library") Z_VISIBLE else Z_HIDDEN)
                        .tabKept(selectedKind != "library")
                        .nestedScroll(scroll)
                ) {
                    LibraryScreen(
                        onOpenSection = { id -> openSection = id },
                        onOpenListenStats = { rootNav.navigate("listen_stats") },
                        onOpenFootprint = { rootNav.navigate("footprint") },
                        onOpenSettings = { rootNav.navigate("settings") },
                        totalListenMs = totalListenMs,
                        scrollTopToken = libraryTopToken
                    )
                }
            }
            if (selectedKind !in Destinations.classic && Destinations.module(selectedKind) in choices) {
                val target = selectedKind
                pages.SaveableStateProvider(state.activeScene + "/" + target) {
                    Box(Modifier.fillMaxSize().zIndex(Z_VISIBLE).nestedScroll(scroll).padding(bottom = bottomPad)) {
                        CompositionLocalProvider(LocalGlassBottomPad provides 0.dp,
                            com.yuyin.reverb.ui.screens.LocalNavReselect provides moduleReselect,
                            com.yuyin.reverb.ui.screens.LocalNavSettings provides true) {
                        if (':' in target) com.yuyin.reverb.ui.screens.PinnedPage(target, ::openSettings)
                        else LibrarySectionScreen(section = Destinations.section(target),
                            onBack = ::openSettings,
                            onOpen = { p -> rootNav.openPodcast(p.feedUrl, p.title, p.author, p.artworkUrl) },
                            root = true)
                        }
                    }
                }
            }
            // 吸收层:挡住隐藏页漏出来的触摸(理由见 2026-09-28 实测记录)。
            Box(
                Modifier
                    .fillMaxSize()
                    .zIndex(Z_SHIELD)
                    .pointerInput(Unit) {
                        awaitEachGesture {
                            awaitFirstDown(requireUnconsumed = false)
                            do {
                                awaitPointerEvent().changes.forEach { it.consume() }
                            } while (currentEvent.changes.any { it.pressed })
                        }
                    }
            )
        }
        // 底部常驻区:玻璃胶囊栏贴底撑满整宽(横滑可切 tab),播放条在它上方留一道缝。
        // 渐变只占列表末尾已有的 24dp 留白。栏和系统手势区始终实底，
        // 包括系统禁用模糊时。玻璃的描边、透镜和跟手动画仍由胶囊绘制。
        val backing = MaterialTheme.colorScheme.background
        val fade = 24.dp
        // 让位量恒定，收束时只把底色和遮罩跟随播放条下移。
        val fadeOffset by animateDpAsState(
            targetValue = if (collapsed) MINI_GAP + MINI_H else 0.dp,
            animationSpec = spring(dampingRatio = MINI_MORPH_DAMP, stiffness = MINI_MORPH_STIFFNESS),
            label = "miniBackdrop"
        )
        Column(
            Modifier
                .align(Alignment.BottomCenter)
                .zIndex(Z_BAR)
                .fillMaxWidth()
                .background(Brush.verticalGradient(
                    colors = listOf(backing.copy(alpha = 0f), backing),
                    startY = with(density) { fadeOffset.toPx() },
                    endY = with(density) { (fadeOffset + fade).toPx() }
                ))
                .padding(top = fade)
                .onSizeChanged { overlayPx = it.height }
                .navigationBarsPadding()
        ) {
            val bandH by animateDpAsState(
                targetValue = if (playing) GLASS_BAR_H + MINI_GAP + MINI_H else GLASS_BAR_H,
                animationSpec = spring(dampingRatio = MINI_MORPH_DAMP, stiffness = MINI_MORPH_STIFFNESS),
                label = "playerBandH"
            )
            Box(
                Modifier
                    .fillMaxWidth()
                    .height(bandH)
            ) {
                GlassNavBar(
                    tabs = tabs,
                    selected = selectedIndex,
                    onSelect = { i -> select(i) },
                    onDoubleTap = { i -> requestScrollTop(i) },
                    collapsed = collapsed,
                    modifier = Modifier.align(Alignment.BottomCenter)
                        .then(if (collapsed) Modifier.clearAndSetSemantics {} else Modifier)
                )
                MiniPlayerBar(
                    onExpand = onOpenPlayer,
                    onOpenQueue = { rootNav.navigate("queue") },
                    onDissolveRequest = { dissolve.burst(it) },
                    collapsed = collapsed,
                    ballIcon = tabs.getOrNull(selectedIndex)?.icon,
                    onRestore = { scroll.restore() },
                    collapseIntoBar = true,
                    modifier = Modifier.align(Alignment.BottomCenter)
                )
            }
        }
        // 音阁二级页:与主界面同处一个 Box,打开/关闭只翻状态,不重建三页。
        if (openSection != null) {
            Box(
                Modifier
                    .fillMaxSize()
                    .zIndex(Z_SECTION)
                    .background(MaterialTheme.colorScheme.background)
            ) {
                FloatingMini(
                    onExpand = onOpenPlayer,
                    onOpenQueue = { rootNav.navigate("queue") },
                    miniCoverOpensChannel = false
                ) {
                    LibrarySectionScreen(
                        section = openSection!!,
                        onBack = { openSection = null },
                        onOpen = { p -> rootNav.openPodcast(p.feedUrl, p.title, p.author, p.artworkUrl) }
                    )
                }
            }
        }
        DissolveLayer(
            dissolve,
            MaterialTheme.colorScheme.primary,
            Modifier.fillMaxSize()
        )
    }
}

/**
 * tab 外壳这一层的命中/绘制次序(数值本身没有意义,只要大小关系成立)。
 * [Z_BAR] 必须高于 [Z_VISIBLE]:底部栏是后声明的兄弟节点,可见页一旦带上 zIndex,
 * 不给栏一个更大的数就会被可见页整块压住。
 */
private const val Z_HIDDEN = 0f
private const val Z_SHIELD = 1f
private const val Z_VISIBLE = 2f
private const val Z_BAR = 3f
/// 音阁二级页叠层:盖住底栏。
private const val Z_SECTION = 4f

/**
 * 「留着但看不见」的 Modifier —— 隐藏页**照做测量与布局**,只是不画、不进无障碍树。
 */
private fun Modifier.tabKept(hidden: Boolean): Modifier = if (!hidden) this else this
    .drawWithContent { }
    .clearAndSetSemantics { }

/**
 * 底部迷你播放条(有正在播放的内容才显示)。供 tab 外壳与频道详情全屏页共用。
 */
@Composable
private fun MiniPlayerBar(
    onExpand: () -> Unit,
    onOpenQueue: () -> Unit = {},
    onDissolveRequest: (Rect) -> Unit = {},
    collapsed: Boolean = false,
    ballIcon: ImageVector? = null,
    onRestore: () -> Unit = {},
    collapseIntoBar: Boolean = false,
    coverOpensChannel: Boolean = true,
    modifier: Modifier = Modifier
) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val buffering by PlayerController.buffering.collectAsStateWithLifecycle()
    val position by PlayerController.position.collectAsStateWithLifecycle()
    val duration by PlayerController.duration.collectAsStateWithLifecycle()
    val hasNext by PlayerController.hasNext.collectAsStateWithLifecycle()
    val cur = current
    AnimatedVisibility(
        visible = cur != null,
        modifier = modifier,
        enter = fadeIn() + expandVertically(expandFrom = Alignment.Bottom),
        exit = fadeOut() + shrinkOut(shrinkTowards = Alignment.BottomCenter)
    ) {
        if (cur != null) {
            val bounds = remember { mutableStateOf(Rect.Zero) }
            val capsule = remember { mutableStateOf(Rect.Zero) }
            Box(
                Modifier.onGloballyPositioned { bounds.value = it.boundsInRoot() }
            ) {
                val progress = if (duration > 0) position.toFloat() / duration else 0f
                MiniPlayer(
                    episode = cur,
                    isPlaying = isPlaying,
                    buffering = buffering,
                    progress = progress,
                    hasNext = hasNext,
                    onToggle = { PlayerController.togglePlayPause() },
                    onNext = { PlayerController.next() },
                    onExpand = onExpand,
                    onClose = {
                        onDissolveRequest(capsule.value.takeIf { it.width > 0f } ?: bounds.value)
                        PlayerController.closeWithUndo()
                    },
                    onOpenQueue = onOpenQueue,
                    collapsed = collapsed,
                    ballIcon = ballIcon,
                    onRestore = onRestore,
                    collapseIntoBar = collapseIntoBar,
                    coverOpensChannel = coverOpensChannel,
                    capsuleModifier = Modifier.onGloballyPositioned { capsule.value = it.boundsInRoot() }
                )
            }
        }
    }
}

/**
 * 频道详情 / 待播队列 / 音阁子页这些全屏页的外壳:**悬浮播放条 + 底部直通屏底**。
 */
@Composable
private fun FloatingMini(
    onExpand: () -> Unit,
    onOpenQueue: () -> Unit = {},
    miniCoverOpensChannel: Boolean = true,
    content: @Composable () -> Unit
) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val dissolve = remember { DissolveRequest() }
    val navInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val bottomPad by animateDpAsState(
        targetValue = if (current == null) navInset else navInset + MINI_H + MINI_GAP,
        animationSpec = spring(dampingRatio = MINI_MORPH_DAMP, stiffness = MINI_MORPH_STIFFNESS),
        label = "floatingMiniPad"
    )
    CompositionLocalProvider(LocalGlassBottomPad provides bottomPad) {
        Box(
            Modifier
                .fillMaxSize()
                .background(MaterialTheme.colorScheme.background)
                .statusBarsPadding()
        ) {
            content()
            MiniPlayerBar(
                onExpand = onExpand,
                onOpenQueue = onOpenQueue,
                onDissolveRequest = { dissolve.burst(it) },
                coverOpensChannel = miniCoverOpensChannel,
                modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = navInset + MINI_GAP)
            )
            DissolveLayer(
                dissolve,
                MaterialTheme.colorScheme.primary,
                Modifier.matchParentSize()
            )
        }
    }
}

// 头部跟随本次导航项，返回上一个节目时不会被后一个节目的资料覆盖。
private fun NavHostController.openPodcast(feed: String, title: String, author: String, artwork: String) {
    if (feed.isBlank()) return
    navigate("podcast/${Uri.encode(feed)}")
    currentBackStackEntry?.savedStateHandle?.apply {
        set("showTitle", title)
        set("showAuthor", author)
        set("showArtwork", artwork)
    }
}
