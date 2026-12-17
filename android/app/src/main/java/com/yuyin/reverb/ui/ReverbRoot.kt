package com.yuyin.reverb.ui

import android.Manifest
import android.app.Activity
import android.net.Uri
import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.systemGestures
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Radio
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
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
import com.yuyin.reverb.ui.components.GlassTabSpec
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.ui.components.LocalOpenPodcastChannel
import com.yuyin.reverb.ui.components.LocalThirdPartyContentEnabled
import com.yuyin.reverb.ui.components.MINI_GAP
import com.yuyin.reverb.ui.components.MINI_H
import com.yuyin.reverb.ui.components.MINI_MORPH_DAMP
import com.yuyin.reverb.ui.components.MINI_MORPH_STIFFNESS
import com.yuyin.reverb.ui.components.MiniPlayer
import androidx.compose.material.icons.rounded.RssFeed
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
import kotlinx.coroutines.launch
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
    val openPodcastChannel: (String) -> Unit = remember(rootNav) {
        { feed -> rootNav.navigate("podcast/${Uri.encode(feed)}") }
    }

    CompositionLocalProvider(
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
                        PodcastDetailScreen(feedUrl = feed, onBack = { rootNav.popBackStack() })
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
                composable("player") {
                    FullScreen {
                        val fromWidgetCard = playerFromWidget &&
                            rootNav.previousBackStackEntry?.destination?.route == "main"
                        BackHandler(enabled = fromWidgetCard) { exitFromWidgetCard() }
                        PlayerScreen(
                            onBack = {
                                if (fromWidgetCard) {
                                    exitFromWidgetCard()
                                } else {
                                    playerFromWidget = false
                                    rootNav.popBackStack()
                                }
                            },
                            onOpenChannel = { feed -> rootNav.navigate("podcast/${Uri.encode(feed)}") },
                            onOpenQueue = { rootNav.navigate("queue") }
                        )
                    }
                }
                composable("queue") {
                    FloatingMini(onExpand = { openPlayerInApp() }, onOpenQueue = {}) {
                        QueueScreen(onBack = { rootNav.popBackStack() })
                    }
                }
                composable("settings") {
                    var showBiliAccount by remember { mutableStateOf(false) }
                    FullScreen {
                        SettingsScreen(
                            onBack = { rootNav.popBackStack() },
                            onOpenAbout = { rootNav.navigate("about") },
                            onOpenLicenses = { rootNav.navigate("licenses") },
                            onOpenFootprint = { rootNav.navigate("footprint") },
                            onOpenBilibiliAccount = { showBiliAccount = true }
                        )
                        if (showBiliAccount) {
                            com.yuyin.reverb.ui.screens.BilibiliFollowDialog(
                                onDismiss = { showBiliAccount = false }
                            )
                        }
                    }
                }
                composable("footprint") { FullScreen { StampsScreen(onBack = { rootNav.popBackStack() }) } }
                composable("listen_stats") { FullScreen { ListenStatsScreen(onBack = { rootNav.popBackStack() }) } }
                composable("about") { FullScreen { AboutScreen(onBack = { rootNav.popBackStack() }) } }
                composable("licenses") { FullScreen { LicensesScreen(onBack = { rootNav.popBackStack() }) } }
            }
            // 应用内更新那一个弹窗(Android 只有一份包,它对所有分发都出;合并前商店那份渲染空)。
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

/**
 * 带底部栏的 tab 外壳：顶层 tab 常驻叠层(不走导航栈),详情 / 播放 / 设置由外层承载。
 *
 * 1.1.6 结构调整:
 * - 底栏三格(发现 / 追更 / 音阁):电台挪进音阁菜单「哔哩哔哩」下面,设置挪进左侧抽屉;
 * - 玻璃胶囊栏贴底撑满整宽,横滑切 tab 保留;
 * - 左缘往右滑拉出侧边抽屉(设置 / 听觉足迹 / 关于余音),主界面同时轻微缩小与模糊。
 */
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
    val kinds = listOf(0, 2, 3)
    val tabs = kinds.map { kind ->
        when (kind) {
            2 -> GlassTabSpec(stringResource(R.string.nav_feed), Icons.Rounded.RssFeed)
            3 -> GlassTabSpec(stringResource(R.string.nav_library), Icons.Rounded.LibraryMusic)
            else -> GlassTabSpec(stringResource(R.string.nav_discover), Icons.Rounded.Explore)
        }
    }
    var selectedKind by rememberSaveable { mutableIntStateOf(0) }
    val selectedIndex = kinds.indexOf(selectedKind).coerceAtLeast(0)
    LaunchedEffect(kinds) {
        if (selectedKind !in kinds) selectedKind = 0
    }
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
    LaunchedEffect(sectionRequest) {
        if (sectionRequest != null) {
            openSection = sectionRequest
            onSectionConsumed()
        }
    }

    fun kindAt(i: Int): Int = kinds.getOrElse(i) { kinds.first() }

    fun requestScrollTop(i: Int) {
        when (kindAt(i)) {
            0 -> discoverTopToken++
            2 -> feedTopToken++
            3 -> libraryTopToken++
        }
    }

    fun select(i: Int) {
        val kind = kindAt(i)
        if (kind == 2) seenFeed = true
        if (kind == 3) seenLibrary = true
        selectedKind = kind
    }

    // ── 侧边抽屉(左缘往右滑拉出)──
    val density = LocalDensity.current
    val screenWidthDp = LocalConfiguration.current.screenWidthDp
    val drawerWidthDp = minOf(300.dp, (screenWidthDp * 0.78f).dp)
    val drawerWidthPx = with(density) { drawerWidthDp.toPx() }
    // 手势导航下,系统会抢占最靠边的触摸(返回手势)。所以触发带取 [系统手势边距, 64dp] 这一段:
    // 靠外一点起手,既像"从左边滑",又不会被系统抢走。
    val gestureInsetLeftPx = WindowInsets.systemGestures.getLeft(density, LayoutDirection.Ltr).toFloat()
    val edgePx = with(density) { 64.dp.toPx() }
    // 抽屉进度 0..1:拖动时直接跟手写状态,松手/点按后用 animate() 弹簧补齐。
    var drawerFraction by remember { mutableFloatStateOf(0f) }
    var drawerMounted by remember { mutableStateOf(false) }
    val drawerScope = rememberCoroutineScope()

    fun slideDrawer(target: Float, onEnd: () -> Unit = {}) {
        drawerScope.launch {
            animate(
                initialValue = drawerFraction,
                targetValue = target,
                animationSpec = spring(
                    dampingRatio = if (target == 1f) 0.86f else 0.9f,
                    stiffness = if (target == 1f) 420f else 480f
                )
            ) { value, _ -> drawerFraction = value }
            onEnd()
        }
    }

    fun openDrawer() {
        drawerMounted = true
        slideDrawer(1f)
    }

    fun closeDrawer() {
        slideDrawer(0f) { drawerMounted = false }
    }

    // 抽屉打开时系统返回先关抽屉;抽屉关着才走「非首页先回首页」。
    BackHandler(enabled = drawerMounted) { closeDrawer() }
    BackHandler(enabled = !drawerMounted && openSection == null && selectedKind != 0) { select(0) }
    BackHandler(enabled = openSection != null) { openSection = null }

    var overlayPx by remember { mutableIntStateOf(0) }
    val bottomPad = remember(overlayPx) { with(density) { overlayPx.toFloat().toDp() } + 8.dp }

    val currentEpisode by PlayerController.current.collectAsStateWithLifecycle()
    val playing = currentEpisode != null
    /// 点 X 的粒子消散请求(tab 外壳一份,FloatingMini 自己另有一份 —— 两个外壳互不可见)。
    val dissolve = remember { DissolveRequest() }
    val blurDp by animateDpAsState(
        targetValue = if (drawerMounted) 6.dp else 0.dp,
        animationSpec = spring(dampingRatio = 0.86f, stiffness = 420f),
        label = "drawerBlur"
    )

    Box(
        Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            // 左缘 28dp 内按下并右滑 → 拉出抽屉;抽屉已打开时交给抽屉里的关闭手势/返回键。
            .pointerInput(Unit) {
                awaitEachGesture {
                    val down = awaitFirstDown(requireUnconsumed = false)
                    // 二级页打开时不响应抽屉手势(它在最上层,左滑属于它自己)。
                    if (drawerMounted || openSection != null || down.position.x < gestureInsetLeftPx || down.position.x > edgePx) return@awaitEachGesture
                    var dragging = false
                    var dx = 0f
                    while (true) {
                        val event = awaitPointerEvent()
                        val change = event.changes.firstOrNull { it.id == down.id } ?: break
                        if (!change.pressed) break
                        dx = change.position.x - down.position.x
                        if (!dragging && dx > viewConfiguration.touchSlop) {
                            dragging = true
                            drawerMounted = true
                        }
                        if (dragging) {
                            change.consume()
                            drawerFraction = (dx / drawerWidthPx).coerceIn(0f, 1f)
                        }
                    }
                    if (dragging) {
                        if (drawerFraction > 0.35f) {
                            slideDrawer(1f)
                        } else {
                            slideDrawer(0f) { drawerMounted = false }
                        }
                    }
                }
            }
    ) {
        // 主界面:抽屉拉出时轻微缩小(6%)+ 模糊(Android 12+ 才有 RenderEffect 模糊)。
        Box(
            Modifier
                .fillMaxSize()
                .graphicsLayer {
                    val p = drawerFraction.coerceIn(0f, 1f)
                    scaleX = 1f - 0.06f * p
                    scaleY = 1f - 0.06f * p
                }
                .then(
                    if (blurDp > 0.dp && Build.VERSION.SDK_INT >= 31) Modifier.blur(blurDp)
                    else Modifier
                )
                .statusBarsPadding()
        ) {
            CompositionLocalProvider(LocalGlassBottomPad provides bottomPad) {
                Box(
                    Modifier
                        .fillMaxSize()
                        .zIndex(if (selectedKind == 0) Z_VISIBLE else Z_HIDDEN)
                        .tabKept(selectedKind != 0)
                ) {
                    DiscoverScreen(
                        onOpen = { p -> rootNav.navigate("podcast/${Uri.encode(p.feedUrl)}") },
                        scrollTopToken = discoverTopToken,
                        visible = selectedKind == 0
                    )
                }
                if (seenFeed) {
                    Box(
                        Modifier
                            .fillMaxSize()
                            .zIndex(if (selectedKind == 2) Z_VISIBLE else Z_HIDDEN)
                            .tabKept(selectedKind != 2)
                    ) {
                        FeedScreen(scrollTopToken = feedTopToken)
                    }
                }
                if (seenLibrary) {
                    Box(
                        Modifier
                            .fillMaxSize()
                            .zIndex(if (selectedKind == 3) Z_VISIBLE else Z_HIDDEN)
                            .tabKept(selectedKind != 3)
                    ) {
                        LibraryScreen(
                            onOpenSection = { id -> openSection = id },
                            onOpenListenStats = { rootNav.navigate("listen_stats") },
                            scrollTopToken = libraryTopToken
                        )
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
            // 整体高度注入 LocalGlassBottomPad 让列表让位。
            Column(
                Modifier
                    .align(Alignment.BottomCenter)
                    .zIndex(Z_BAR)
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .onSizeChanged { overlayPx = it.height }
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
                        collapsed = false,
                        modifier = Modifier.align(Alignment.BottomCenter)
                    )
                    MiniPlayerBar(
                        onExpand = onOpenPlayer,
                        onOpenQueue = { rootNav.navigate("queue") },
                        onDissolveRequest = { dissolve.burst(it) },
                        collapsed = false,
                        collapseIntoBar = false,
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .padding(bottom = GLASS_BAR_H + MINI_GAP)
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
                            onOpen = { p -> rootNav.navigate("podcast/${Uri.encode(p.feedUrl)}") }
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

        // ── 侧边抽屉层 ──
        if (drawerMounted) {
            val p = drawerFraction.coerceIn(0f, 1f)
            // 遮罩:点一下关闭;随进度淡入。
            Box(
                Modifier
                    .fillMaxSize()
                    .zIndex(Z_DRAWER)
                    .background(Color.Black.copy(alpha = 0.45f * p))
                    .pointerInput(Unit) { detectTapGestures { closeDrawer() } }
            )
            Row(
                Modifier
                    .fillMaxSize()
                    .zIndex(Z_DRAWER + 0.1f)
            ) {
                // 外层 Box 不位移,指针坐标即屏幕坐标;位移放到内层 Column 上,
                // 否则拖动过程中坐标跟着层平移,dx 会失真。
                Box(
                    Modifier
                        .width(drawerWidthDp)
                        .fillMaxHeight()
                        // 面板内:轻点不穿透到遮罩;向左拖动跟手收起抽屉。
                        .pointerInput(Unit) {
                            awaitEachGesture {
                                val down = awaitFirstDown(requireUnconsumed = false)
                                var dragging = false
                                while (true) {
                                    val event = awaitPointerEvent()
                                    val change = event.changes.firstOrNull { it.id == down.id } ?: break
                                    if (!change.pressed) break
                                    val dx = change.position.x - down.position.x
                                    if (!dragging && dx < -viewConfiguration.touchSlop) dragging = true
                                    if (dragging) {
                                        change.consume()
                                        drawerFraction = (1f - (-dx) / drawerWidthPx).coerceIn(0f, 1f)
                                    }
                                }
                                if (dragging) {
                                    if (drawerFraction < 0.65f) slideDrawer(0f) { drawerMounted = false }
                                    else slideDrawer(1f)
                                }
                            }
                        }
                ) {
                    Column(
                        Modifier
                            .fillMaxSize()
                            .graphicsLayer { translationX = -drawerWidthPx * (1f - p) }
                            .background(MaterialTheme.colorScheme.surface)
                            .statusBarsPadding()
                            .navigationBarsPadding()
                    ) {
                    Column(Modifier.padding(start = 24.dp, end = 24.dp, top = 28.dp, bottom = 18.dp)) {
                        Text(
                            stringResource(R.string.app_name),
                            style = MaterialTheme.typography.headlineMedium,
                            fontWeight = FontWeight.SemiBold,
                            color = MaterialTheme.colorScheme.onSurface
                        )
                        Spacer(Modifier.height(6.dp))
                        Text(
                            stringResource(R.string.slogan),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    HorizontalDivider(
                        modifier = Modifier.padding(horizontal = 20.dp),
                        color = MaterialTheme.colorScheme.outline.copy(alpha = 0.5f)
                    )
                    Spacer(Modifier.height(8.dp))
                    DrawerItem(
                        icon = Icons.Rounded.Settings,
                        label = stringResource(R.string.nav_settings)
                    ) {
                        closeDrawer()
                        rootNav.navigate("settings")
                    }
                    DrawerItem(
                        icon = Icons.Rounded.BarChart,
                        label = stringResource(R.string.footprint_title)
                    ) {
                        closeDrawer()
                        rootNav.navigate("footprint")
                    }
                    DrawerItem(
                        icon = Icons.Rounded.Info,
                        label = stringResource(R.string.set_about)
                    ) {
                        closeDrawer()
                        rootNav.navigate("about")
                    }
                    }
                }
            }
        }
    }
}

/** 抽屉里的一行:图标圆角底 + 文字 + 右箭头。 */
@Composable
private fun DrawerItem(icon: ImageVector, label: String, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 20.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.12f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(20.dp)
            )
        }
        Spacer(Modifier.width(14.dp))
        Text(
            label,
            style = MaterialTheme.typography.bodyLarge,
            color = MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.weight(1f)
        )
        Icon(
            Icons.Rounded.ChevronRight,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

/**
 * tab 外壳这一层的命中/绘制次序(数值本身没有意义,只要大小关系成立)。
 * [Z_BAR] 必须高于 [Z_VISIBLE]:底部栏是后声明的兄弟节点,可见页一旦带上 zIndex,
 * 不给栏一个更大的数就会被可见页整块压住;抽屉层压过底部栏。
 */
private const val Z_HIDDEN = 0f
private const val Z_SHIELD = 1f
private const val Z_VISIBLE = 2f
private const val Z_BAR = 3f
/// 音阁二级页叠层:盖住底栏,但仍让抽屉压在它上面。
private const val Z_SECTION = 4f
private const val Z_DRAWER = 5f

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
            var ghost by remember { mutableStateOf(false) }
            val bounds = remember { mutableStateOf(Rect.Zero) }
            val capsule = remember { mutableStateOf(Rect.Zero) }
            val scope = rememberCoroutineScope()
            Box(
                Modifier
                    .onGloballyPositioned { bounds.value = it.boundsInRoot() }
                    .graphicsLayer { alpha = if (ghost) 0f else 1f }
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
                        ghost = true
                        onDissolveRequest(capsule.value.takeIf { it.width > 0f } ?: bounds.value)
                        scope.launch {
                            delay(650)
                            PlayerController.close()
                        }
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
