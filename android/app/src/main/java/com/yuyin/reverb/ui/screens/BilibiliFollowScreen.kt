package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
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
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.remote.BilibiliSource
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.util.QrCode
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * B 站面板(1.1.4 → 1.1.5)。
 *
 * 两种挂载形态共用同一份状态与逻辑:
 * - [embedded] = true:音阁第七段里的常驻内容,没有关闭按钮、没有固定尺寸;
 * - [embedded] = false:设置页「账号关联」点出来的全屏弹层。
 *
 * 未关联账号也有东西可看:公开热门榜 + 站内搜索(两者都匿名,不需要 Cookie / WBI);
 * 关联后换成关注动态 / 我的关注 / 搜索。登录只用于拉「我关注的人」,
 * 凭证只存本机 [com.yuyin.reverb.data.local.BilibiliAuthStore],退出登录即删文件。
 */
@Composable
fun BilibiliFollowDialog(
    onDismiss: () -> Unit,
    embedded: Boolean = false,
    onBack: () -> Unit = {},
    loginSignal: Int = 0
) {
    if (embedded) {
        BilibiliFollowBody(onDismiss = {}, embedded = true, onBack = onBack, loginSignal = loginSignal)
    } else {
        Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
            Surface(
                modifier = Modifier.fillMaxWidth(0.94f).fillMaxHeight(0.86f),
                shape = RoundedCornerShape(20.dp),
                color = MaterialTheme.colorScheme.surface
            ) {
                BilibiliFollowBody(onDismiss = onDismiss, embedded = false, loginSignal = loginSignal)
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun BilibiliFollowBody(
    onDismiss: () -> Unit,
    embedded: Boolean,
    onBack: () -> Unit = {},
    loginSignal: Int = 0
) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val authState by container.bilibiliAuthStore.auth.collectAsStateWithLifecycle()
    val a = authState
    val scope = rememberCoroutineScope()

    var qr by remember { mutableStateOf<BilibiliSource.QrLogin?>(null) }
    var qrState by remember { mutableStateOf<BilibiliSource.QrPoll.State?>(null) }
    var qrError by remember { mutableStateOf(false) }
    var feed by remember { mutableStateOf<List<Episode>>(emptyList()) }
    var following by remember(a) { mutableStateOf(BilibiliSource.FollowingList()) }
    var followQuery by remember(a) { mutableStateOf("") }
    var followingBusy by remember(a) { mutableStateOf(false) }
    var followingFailed by remember(a) { mutableStateOf(false) }
    var loading by remember { mutableStateOf(false) }
    // 1.1.9:动态流与关注列表都按页续拉。动态流用不透明 offset,关注列表用 pn(每页 50)。
    var feedOffset by remember { mutableStateOf("") }
    var feedHasMore by remember { mutableStateOf(false) }
    var feedLoadingMore by remember { mutableStateOf(false) }
    var feedMoreFailed by remember { mutableStateOf(false) }
    // 0=动态/热门,1=关注/搜索,2=登录/搜索(按登录态解释为三组标签)。
    var pane by remember { mutableIntStateOf(0) }
    // 标题栏那颗「关联 B 站账号」点一下就弹登录对话框(扫码 / 短信两个 tab),
    // 不再把登录塞进节目列表的分段里。
    var showLoginDialog by remember { mutableStateOf(false) }
    LaunchedEffect(loginSignal) {
        if (loginSignal > 0) showLoginDialog = true
    }
    var selectedUp by remember { mutableStateOf<BilibiliSource.BiliUser?>(null) }
    var upVideos by remember { mutableStateOf<List<Episode>>(emptyList()) }
    var upLoading by remember { mutableStateOf(false) }
    var upPage by remember { mutableIntStateOf(1) }
    var upHasMore by remember { mutableStateOf(false) }
    var upLoadingMore by remember { mutableStateOf(false) }
    var upMoreFailed by remember { mutableStateOf(false) }
    var upLoadFailed by remember { mutableStateOf(false) }
    var upReload by remember { mutableIntStateOf(0) }
    // 登录方式 0=扫码 1=短信。Android 是手机端,默认短信(扫码需要第二台设备)。
    var loginTab by remember { mutableIntStateOf(1) }

    var hot by remember { mutableStateOf<List<Episode>>(emptyList()) }
    var hotLoading by remember { mutableStateOf(false) }
    var hotReload by remember { mutableIntStateOf(0) }
    var query by remember { mutableStateOf("") }
    // 1.1.7:搜索改成独立页(点搜索框跳进来,输入框在顶栏、结果占满整页),
    // 不再把结果塞在分段 tab 下面盖住主页面。
    var searchOpen by remember { mutableStateOf(false) }
    var results by remember { mutableStateOf<List<Episode>>(emptyList()) }
    var searching by remember { mutableStateOf(false) }
    var searched by remember { mutableStateOf(false) }
    var page by remember { mutableIntStateOf(1) }

    // 登录态一变就重载两块数据(退出登录时清空),并把面板拨回第一格。
    LaunchedEffect(a) {
        if (a != null) showLoginDialog = false
        pane = 0
        selectedUp = null
        upVideos = emptyList()
        upPage = 1
        upHasMore = false
        upMoreFailed = false
        upLoadFailed = false
        searchOpen = false
        feedOffset = ""
        feedHasMore = false
        feedMoreFailed = false
        feed = emptyList()
        if (a != null) {
            loading = true
            val firstFeed = runCatching { container.repository.bilibili.fetchFollowingFeedPage() }.getOrNull()
            currentCoroutineContext().ensureActive()
            feed = firstFeed?.items ?: emptyList()
            feedOffset = firstFeed?.offset ?: ""
            feedHasMore = firstFeed?.hasMore ?: false
            loading = false
        }
    }

    // 1.1.9:翻页。列表底部滚到「加载更多」时自动续一页;失败保留已有条目,由底部重试。
    fun loadMoreFeed(force: Boolean = false) {
        if (feedLoadingMore || !feedHasMore) return
        if (feedMoreFailed && !force) return
        scope.launch {
            feedLoadingMore = true
            val page = runCatching {
                container.repository.bilibili.fetchFollowingFeedPage(feedOffset)
            }.getOrNull()
            if (page != null) {
                feed = BilibiliSource.appendUniqueEpisodes(feed, page.items)
                feedOffset = page.offset
                // 空页说明到底了(或接口只回了游标):停在原地,别让底部脚反复空转。
                feedHasMore = page.hasMore && page.items.isNotEmpty()
                feedMoreFailed = false
            } else {
                feedMoreFailed = true
            }
            feedLoadingMore = false
        }
    }

    fun loadFollowing(retry: Boolean = false) {
        if (a == null || followingBusy || !following.hasMore || (followingFailed && !retry)) return
        followingBusy = true
        followingFailed = false
        scope.launch {
            val next = runCatching {
                container.repository.bilibili.fetchFollowings(following.page + 1, 50)
            }.getOrNull()
            currentCoroutineContext().ensureActive()
            if (a != container.bilibiliAuthStore.auth.value) return@launch
            val updated = next?.let(following::appending)
            if (updated == null) followingFailed = true else following = updated
            followingBusy = false
        }
    }

    fun loadMoreUp(force: Boolean = false) {
        val up = selectedUp ?: return
        if (upLoadingMore || !upHasMore) return
        if (upMoreFailed && !force) return
        scope.launch {
            upLoadingMore = true
            val next = upPage + 1
            val got = runCatching {
                container.repository.bilibili.fetchUpVideos(up.mid, next)
            }.getOrNull()
            if (got != null) {
                if (got.isNotEmpty()) {
                    upVideos = BilibiliSource.appendUniqueEpisodes(upVideos, got)
                    upPage = next
                    upHasMore = got.size >= 30
                } else {
                    // 接口正常返回空页 = 真的没有更多。
                    upHasMore = false
                }
                upMoreFailed = false
            } else {
                // 失败(如 412 风控)保留已有列表并留重试,不把失败说成没有更多。
                upMoreFailed = true
            }
            upLoadingMore = false
        }
    }

    // 热门榜匿名可取;进第一格且还没拉过时拉一次。失败留空由 UI 提示,点重试再拉。
    LaunchedEffect(pane, a, hotReload) {
        if (a == null && pane == 0 && hot.isEmpty() && !hotLoading) {
            hotLoading = true
            hot = runCatching { container.repository.bilibili.fetchPopular() }.getOrDefault(emptyList())
            hotLoading = false
        }
    }

    // 轮询二维码:2 秒一次,直到成功 / 过期 / 出错。登录成功后 auth 变化会重启本效应并自然退出。
    LaunchedEffect(qr?.qrcodeKey, a) {
        val key = qr?.qrcodeKey ?: return@LaunchedEffect
        if (a != null) return@LaunchedEffect
        while (true) {
            delay(2000)
            val r = container.repository.bilibili.qrcodePoll(key)
            qrState = r.state
            if (r.state == BilibiliSource.QrPoll.State.SUCCESS) {
                qr = null
                break
            }
            if (r.state == BilibiliSource.QrPoll.State.EXPIRED ||
                r.state == BilibiliSource.QrPoll.State.ERROR
            ) break
        }
    }

    // 选中 UP 后拉第一页投稿(匿名 + WBI 签名);后续页由底部「加载更多」续。
    LaunchedEffect(selectedUp, upReload) {
        val up = selectedUp ?: return@LaunchedEffect
        upLoading = true
        upPage = 1
        upHasMore = false
        upMoreFailed = false
        upLoadFailed = false
        val first = runCatching { container.repository.bilibili.fetchUpVideos(up.mid, 1) }.getOrNull()
        upVideos = first ?: emptyList()
        upLoadFailed = first == null
        upHasMore = upVideos.size >= 30
        upLoading = false
    }

    fun doSearch(nextPage: Int) {
        val q = query.trim()
        if (q.isBlank() || searching) return
        scope.launch {
            searching = true
            val r = if (nextPage == 1) {
                runCatching { container.repository.bilibili.searchEpisodes(q, 1) }
            } else {
                runCatching { container.repository.searchMoreEpisodes(q, nextPage) }
            }
            val got = r.getOrDefault(emptyList())
            if (nextPage == 1) {
                results = got
                page = 1
            } else if (got.isNotEmpty()) {
                results = results + got
                page = nextPage
            }
            searched = true
            searching = false
        }
    }

    // 带着旧关键词重新进搜索页时直接出结果,不用再点一次搜索。
    LaunchedEffect(searchOpen) {
        if (searchOpen && query.isNotBlank() && results.isEmpty() && !searching) {
            doSearch(1)
        }
    }

    if (embedded) {
        BackHandler(enabled = searchOpen || selectedUp != null) {
            if (searchOpen) searchOpen = false else selectedUp = null
        }
    }

    val labels = if (a == null) {
        // 登录不再占一格:右上角「关联 B 站账号」弹对话框。
        listOf(
            stringResource(R.string.bili_tab_hot),
            stringResource(R.string.bili_tab_search)
        )
    } else {
        listOf(
            stringResource(R.string.bili_tab_feed),
            stringResource(R.string.bili_tab_following),
            stringResource(R.string.bili_tab_search)
        )
    }

    // 三个标签页支持横滑切换(点标签与横滑双向联动)。
    val pagerState = rememberPagerState(pageCount = { labels.size })
    LaunchedEffect(labels.size) { pagerState.scrollToPage(0) }
    LaunchedEffect(pagerState) {
        snapshotFlow { pagerState.currentPage }.collect { pane = it }
    }

    Box(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize()) {
            // 1.1.7:内嵌进音阁子页时,标题栏由面板自己按状态画:
            //   - 搜索页:返回 + 输入框(输入框里只留一颗搜索键);
            //   - UP 主页:返回 + UP 名(与「哔哩哔哩」同一只 TopBar,高度一致);
            //   - 普通页:返回 + 哔哩哔哩 + 右上角登录 / 退出。
            // 不再由父级固定画一条「哔哩哔哩」,否则进 UP 主页会出现两条标题栏。
            if (embedded) {
                when {
                    searchOpen -> BiliSearchTopBar(
                        query = query,
                        onQuery = { query = it },
                        onBack = { searchOpen = false },
                        onSearch = { doSearch(1) },
                        searching = searching
                    )
                    selectedUp != null -> androidx.compose.runtime.CompositionLocalProvider(LocalNavSettings provides false) {
                        TopBar(selectedUp?.uname.orEmpty(), { selectedUp = null }, maxLines = 1)
                    }
                    else -> TopBar(
                        title = stringResource(R.string.lib_bilibili),
                        onBack = onBack,
                        action = {
                            TextButton(onClick = {
                                if (a != null) container.bilibiliAuthStore.clear()
                                else showLoginDialog = true
                            }) {
                                Text(
                                    stringResource(if (a != null) R.string.bili_logout else R.string.bili_login_title),
                                    maxLines = 1
                                )
                            }
                        }
                    )
                }
            }
            Column(
                Modifier
                    .fillMaxSize()
                    .padding(
                        horizontal = if (embedded) 12.dp else 16.dp,
                        vertical = if (embedded) 0.dp else 16.dp
                    )
            ) {
                val user = a
                if (!embedded) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        if (selectedUp != null) {
                            IconButton(onClick = { selectedUp = null }) {
                                Icon(
                                    Icons.AutoMirrored.Rounded.ArrowBack,
                                    contentDescription = stringResource(R.string.bili_back)
                                )
                            }
                        }
                        Text(
                            text = selectedUp?.uname ?: stringResource(R.string.bili_follow_title),
                            style = MaterialTheme.typography.titleMedium,
                            modifier = Modifier.weight(1f),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        if (user == null) {
                            TextButton(onClick = { showLoginDialog = true }) {
                                Text(stringResource(R.string.bili_tab_login))
                            }
                        }
                        if (user != null && selectedUp == null) {
                            TextButton(onClick = { container.bilibiliAuthStore.clear() }) {
                                Text(stringResource(R.string.bili_logout))
                            }
                        }
                        IconButton(onClick = onDismiss) {
                            Icon(Icons.Rounded.Close, contentDescription = null)
                        }
                    }
                }

                when {
                    selectedUp != null -> {
                        if (upLoading) CenterSpinner()
                        else if (upLoadFailed && upVideos.isEmpty()) {
                            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                                TextButton(onClick = { upReload++ }) {
                                    Text(stringResource(R.string.action_retry))
                                }
                            }
                        } else if (upVideos.isEmpty()) EmptyText(stringResource(R.string.bili_up_empty))
                        else EpisodeList(
                            upVideos,
                            hasMore = upHasMore,
                            loadingMore = upLoadingMore,
                            moreFailed = upMoreFailed,
                            onLoadMore = { loadMoreUp() },
                            onRetry = { loadMoreUp(force = true) }
                        )
                    }

                    embedded && searchOpen -> SearchResultsPane(
                        results = results,
                        searching = searching,
                        searched = searched,
                        canLoadMore = results.isNotEmpty() && searched,
                        onMore = { doSearch(page + 1) },
                        modifier = Modifier.weight(1f)
                    )

                    else -> {
                        val safePane = pane.coerceIn(0, (labels.size - 1).coerceAtLeast(0))
                        // 默认 containerColor 是 surface(近白),在宣纸/水墨底上会突兀地白一条;
                        // 用透明让页面底色透上来,标签条与整页同色。
                        TabRow(selectedTabIndex = safePane, containerColor = Color.Transparent) {
                            labels.forEachIndexed { i, label ->
                                Tab(selected = safePane == i, onClick = {
                                    pane = i
                                    scope.launch { pagerState.animateScrollToPage(i) }
                                }) {
                                    Text(label, Modifier.padding(8.dp), maxLines = 1)
                                }
                            }
                        }
                        HorizontalPager(
                            state = pagerState,
                            modifier = Modifier.fillMaxWidth().weight(1f)
                        ) { pagerPage ->
                            Column(Modifier.fillMaxSize()) {
                                val searchPane = if (a == null) pagerPage == 1 else pagerPage == 2
                                when {
                                    searchPane -> if (embedded) {
                                        // 1.1.7:搜索节目页只留一个入口,点进独立搜索页;
                                        // 结果不再挤在分段条下面把主页面盖住。
                                        SearchEntry(onClick = { searchOpen = true })
                                    } else SearchPane(
                                        query = query,
                                        onQuery = { query = it },
                                        results = results,
                                        searching = searching,
                                        searched = searched,
                                        canLoadMore = results.isNotEmpty() && searched,
                                        onSearch = { doSearch(1) },
                                        onMore = { doSearch(page + 1) }
                                    )

                                    a == null -> {
                                        if (hotLoading) CenterSpinner()
                                        else if (hot.isEmpty()) Column(
                                            modifier = Modifier.fillMaxSize(),
                                            horizontalAlignment = Alignment.CenterHorizontally,
                                            verticalArrangement = Arrangement.Center
                                        ) {
                                            Text(
                                                stringResource(R.string.bili_hot_empty),
                                                style = MaterialTheme.typography.bodySmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant
                                            )
                                            TextButton(onClick = { hotReload++ }) {
                                                Text(stringResource(R.string.action_retry))
                                            }
                                        }
                                        else EpisodeList(hot, active = pane == pagerPage)
                                    }

                                    loading && pagerPage == 0 -> CenterSpinner()

                                    pagerPage == 0 -> {
                                        if (feed.isEmpty()) EmptyText(stringResource(R.string.bili_feed_empty))
                                        else EpisodeList(
                                            feed,
                                            active = pane == pagerPage,
                                            hasMore = feedHasMore,
                                            loadingMore = feedLoadingMore,
                                            moreFailed = feedMoreFailed,
                                            onLoadMore = { loadMoreFeed() },
                                            onRetry = { loadMoreFeed(force = true) }
                                        )
                                    }

                                    else -> Column(Modifier.fillMaxSize().imePadding()) {
                                        FollowingPane(
                                            following, followQuery, followingBusy, followingFailed,
                                            active = pane == 1, onQuery = { followQuery = it },
                                            load = { loadFollowing(it) }, select = { selectedUp = it }
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // 1.1.6:登录从节目分段里搬出来,改成右上角入口弹的对话框。
        if (showLoginDialog && a == null) {
            Dialog(
                onDismissRequest = { showLoginDialog = false },
                properties = DialogProperties(usePlatformDefaultWidth = false)
            ) {
                Surface(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(20.dp),
                    color = MaterialTheme.colorScheme.surface
                ) {
                    Column(Modifier.fillMaxWidth().padding(20.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                stringResource(R.string.bili_login_title),
                                style = MaterialTheme.typography.titleMedium,
                                modifier = Modifier.weight(1f)
                            )
                            IconButton(onClick = { showLoginDialog = false }) {
                                Icon(Icons.Rounded.Close, contentDescription = null)
                            }
                        }
                        Spacer(Modifier.height(12.dp))
                        TabRow(selectedTabIndex = loginTab) {
                            Tab(selected = loginTab == 0, onClick = { loginTab = 0 }) {
                                Text(stringResource(R.string.bili_login_scan_tab), Modifier.padding(8.dp))
                            }
                            Tab(selected = loginTab == 1, onClick = { loginTab = 1 }) {
                                Text(stringResource(R.string.bili_login_sms_tab), Modifier.padding(8.dp))
                            }
                        }
                        Box(Modifier.fillMaxWidth().heightIn(min = 280.dp, max = 460.dp)) {
                            if (loginTab == 0) {
                                LoginPane(
                                    qr = qr,
                                    qrState = qrState,
                                    qrError = qrError,
                                    onScan = {
                                        scope.launch {
                                            qrError = false
                                            qrState = null
                                            val g = runCatching { container.repository.bilibili.qrcodeGenerate() }.getOrNull()
                                            if (g == null) qrError = true else qr = g
                                        }
                                    }
                                )
                            } else {
                                SmsLoginPane(onSuccess = { showLoginDialog = false; loginTab = 0 })
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FollowingPane(
    following: BilibiliSource.FollowingList,
    query: String,
    busy: Boolean,
    failed: Boolean,
    active: Boolean,
    onQuery: (String) -> Unit,
    load: (Boolean) -> Unit,
    select: (BilibiliSource.BiliUser) -> Unit
) {
    val term = query.trim()
    val matches = remember(following, term) { following.matching(term) }
    val focus = LocalFocusManager.current
    val browse = rememberLazyListState()
    val filtered = rememberLazyListState()
    OnNavReselect(active) { (if (term.isEmpty()) browse else filtered).scrollToItem(0) }
    LaunchedEffect(term) { if (term.isNotEmpty()) filtered.scrollToItem(0) }
    // 搜索时续页与列表是否滚到底无关。清空、离开分页或失败即停止。
    LaunchedEffect(active, term, following.page, busy, failed) {
        if (!active || failed || busy || !following.hasMore) return@LaunchedEffect
        if (following.page == 0) load(false)
        else if (term.isNotEmpty()) {
            delay(300)
            load(false)
        }
    }
    OutlinedTextField(
        value = query, onValueChange = onQuery,
        placeholder = { Text(stringResource(R.string.bili_follow_hint), maxLines = 1, overflow = TextOverflow.Ellipsis) },
        leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
        trailingIcon = if (query.isEmpty()) null else ({
            IconButton(onClick = { onQuery("") }) {
                Icon(Icons.Rounded.Close, stringResource(R.string.action_clear))
            }
        }),
        singleLine = true, shape = RoundedCornerShape(12.dp),
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        keyboardActions = KeyboardActions(onSearch = { focus.clearFocus() }),
        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp)
    )
    when {
        matches.isEmpty() && !following.hasMore -> EmptyText(stringResource(
            if (term.isEmpty()) R.string.bili_following_empty else R.string.bili_follow_none
        ))
        matches.isEmpty() && !failed -> CenterSpinner()
        else -> LazyColumn(
            Modifier.fillMaxSize(),
            state = if (term.isEmpty()) browse else filtered,
            contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
        ) {
            items(matches, key = { it.mid }) { u ->
                Column(
                    Modifier
                        .fillMaxWidth()
                        .clickable { focus.clearFocus(); select(u) }
                        .padding(vertical = 10.dp)
                ) {
                    Text(u.uname, style = MaterialTheme.typography.bodyMedium)
                    if (u.sign.isNotBlank()) {
                        Text(
                            u.sign,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
            }
            if (following.hasMore) {
                item(key = "following-footer") {
                    LoadMoreFooter(
                        hasMore = active, loading = busy || (term.isNotEmpty() && !failed),
                        failed = failed, onLoadMore = { load(false) }, onRetry = { load(true) }
                    )
                }
            }
        }
    }
}

@Composable
private fun SearchPane(
    query: String,
    onQuery: (String) -> Unit,
    results: List<Episode>,
    searching: Boolean,
    searched: Boolean,
    canLoadMore: Boolean,
    onSearch: () -> Unit,
    onMore: () -> Unit
) {
    Column(Modifier.fillMaxSize()) {
        // 只留输入框尾端这一颗搜索键:原先前后各一颗放大镜,同一个功能画了两遍。
        OutlinedTextField(
            value = query,
            onValueChange = onQuery,
            placeholder = {
                Text(
                    stringResource(R.string.bili_search_hint),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            },
            trailingIcon = {
                IconButton(onClick = onSearch, enabled = query.isNotBlank() && !searching) {
                    Icon(Icons.Rounded.Search, contentDescription = stringResource(R.string.bili_search_action))
                }
            },
            singleLine = true,
            shape = RoundedCornerShape(12.dp),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = { onSearch() }),
            modifier = Modifier.fillMaxWidth().padding(top = 16.dp)
        )
        SearchResultsPane(
            results = results,
            searching = searching,
            searched = searched,
            canLoadMore = canLoadMore,
            onMore = onMore,
            modifier = Modifier.weight(1f)
        )
    }
}

@Composable
private fun SearchResultsPane(
    results: List<Episode>,
    searching: Boolean,
    searched: Boolean,
    canLoadMore: Boolean,
    onMore: () -> Unit,
    modifier: Modifier = Modifier
) {
    Box(modifier.fillMaxWidth()) {
        when {
            searching && results.isEmpty() -> CenterSpinner()
            searched && results.isEmpty() -> EmptyText(stringResource(R.string.bili_search_empty))
            results.isNotEmpty() -> Column(Modifier.fillMaxSize()) {
                EpisodeList(results, Modifier.weight(1f))
                if (canLoadMore) {
                    TextButton(onClick = onMore, enabled = !searching) {
                        Text(stringResource(R.string.bili_more))
                    }
                }
            }
        }
    }
}

/** 搜索节目分段里的入口:整条可点,点开进独立搜索页(输入框与结果都在那一页)。 */
@Composable
private fun SearchEntry(onClick: () -> Unit) {
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(12.dp),
        color = Color.Transparent,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = Modifier.fillMaxWidth().padding(top = 16.dp)
    ) {
        Row(
            Modifier.padding(horizontal = 14.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                stringResource(R.string.bili_search_hint),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.weight(1f),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Icon(
                Icons.Rounded.Search,
                contentDescription = stringResource(R.string.bili_search_action),
                tint = MaterialTheme.colorScheme.primary
            )
        }
    }
}

/** 独立搜索页的顶栏:返回键 + 输入框 + 尾端搜索键,高度/边距与 [TopBar] 同档。 */
@Composable
private fun BiliSearchTopBar(
    query: String,
    onQuery: (String) -> Unit,
    onBack: () -> Unit,
    onSearch: () -> Unit,
    searching: Boolean
) {
    val focusRequester = remember { FocusRequester() }
    val focusManager = LocalFocusManager.current
    LaunchedEffect(Unit) { runCatching { focusRequester.requestFocus() } }
    Row(
        Modifier
            .fillMaxWidth()
            .padding(start = 4.dp, top = 24.dp, end = 12.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        IconButton(onClick = {
            focusManager.clearFocus()
            onBack()
        }) {
            Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = stringResource(R.string.bili_back))
        }
        Spacer(Modifier.width(4.dp))
        OutlinedTextField(
            value = query,
            onValueChange = onQuery,
            placeholder = {
                Text(
                    stringResource(R.string.bili_search_hint),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            },
            trailingIcon = {
                IconButton(
                    onClick = {
                        focusManager.clearFocus()
                        onSearch()
                    },
                    enabled = query.isNotBlank() && !searching
                ) {
                    Icon(Icons.Rounded.Search, contentDescription = stringResource(R.string.bili_search_action))
                }
            },
            singleLine = true,
            shape = RoundedCornerShape(12.dp),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = {
                focusManager.clearFocus()
                onSearch()
            }),
            modifier = Modifier.weight(1f).focusRequester(focusRequester)
        )
    }
}

@Composable
private fun LoginPane(
    qr: BilibiliSource.QrLogin?,
    qrState: BilibiliSource.QrPoll.State?,
    qrError: Boolean,
    onScan: () -> Unit
) {
    Column(
        modifier = Modifier.fillMaxSize().padding(top = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Top
    ) {
        Text(stringResource(R.string.bili_login_title), style = MaterialTheme.typography.titleMedium)
        Spacer(Modifier.height(8.dp))
        Text(
            stringResource(R.string.bili_login_desc),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center
        )
        Spacer(Modifier.height(20.dp))
        val current = qr
        if (current != null) {
            QrImage(current.url)
            Spacer(Modifier.height(12.dp))
            val hint = when (qrState) {
                BilibiliSource.QrPoll.State.SCANNED -> stringResource(R.string.bili_login_scanned)
                BilibiliSource.QrPoll.State.EXPIRED -> stringResource(R.string.bili_login_expired)
                BilibiliSource.QrPoll.State.ERROR -> stringResource(R.string.bili_login_failed)
                else -> stringResource(R.string.bili_login_waiting)
            }
            Text(hint, style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center)
            TextButton(onClick = onScan) { Text(stringResource(R.string.bili_login_refresh)) }
        } else {
            Button(colors = actionButtonColors(), onClick = onScan) { Text(stringResource(R.string.bili_login_scan)) }
            if (qrError) {
                Spacer(Modifier.height(8.dp))
                Text(
                    stringResource(R.string.bili_login_failed),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.error
                )
            }
        }
    }
}

@Composable
private fun EpisodeList(
    list: List<Episode>,
    modifier: Modifier = Modifier,
    hasMore: Boolean = false,
    loadingMore: Boolean = false,
    moreFailed: Boolean = false,
    onLoadMore: (() -> Unit)? = null,
    onRetry: (() -> Unit)? = null,
    active: Boolean = true
) {
    val scroll = rememberLazyListState()
    OnNavReselect(active) { scroll.scrollToItem(0) }
    LazyColumn(
        modifier.fillMaxSize(), state = scroll,
        contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
    ) {
        // 不用 id 做 key:动态流里同一条视频可能被不同 UP 转发,id 会重复,重复 key 会崩。
        items(list) { ep ->
            Column(
                Modifier
                    .fillMaxWidth()
                    .clickable { PlayerController.playOrToggle(ep, list) }
                    .padding(vertical = 10.dp)
            ) {
                Text(ep.title, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (ep.podcastTitle.isNotBlank()) {
                        Text(
                            ep.podcastTitle,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    if (ep.pubDate.isNotBlank()) {
                        Spacer(Modifier.width(8.dp))
                        Text(
                            ep.pubDate,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
        }
        if (onLoadMore != null && (hasMore || loadingMore || moreFailed)) {
            item(key = "episode-footer") {
                LoadMoreFooter(
                    hasMore = hasMore,
                    loading = loadingMore,
                    failed = moreFailed,
                    onLoadMore = onLoadMore,
                    onRetry = onRetry ?: onLoadMore
                )
            }
        }
    }
}

/**
 * 列表底部的续页脚。`hasMore` 且未失败时,这一项只有滚到接近视口才会被 LazyColumn 组合,
 * 于是「出现即触发下一页」就是无限滚动,不需要手算可见下标。失败时停在这里给重试,
 * 否则一次网络抖动会让列表在底部反复自动重试。
 */
@Composable
private fun LoadMoreFooter(
    hasMore: Boolean,
    loading: Boolean,
    failed: Boolean,
    onLoadMore: () -> Unit,
    onRetry: () -> Unit
) {
    if (loading) {
        Box(
            Modifier.fillMaxWidth().padding(vertical = 14.dp),
            contentAlignment = Alignment.Center
        ) { CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(20.dp)) }
    } else if (failed) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            TextButton(onClick = onRetry) { Text(stringResource(R.string.action_retry)) }
        }
    } else if (hasMore) {
        LaunchedEffect(Unit) { onLoadMore() }
        Box(
            Modifier.fillMaxWidth().padding(vertical = 14.dp),
            contentAlignment = Alignment.Center
        ) { CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(20.dp)) }
    }
}

@Composable
private fun CenterSpinner() {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { CircularProgressIndicator() }
}

@Composable
private fun EmptyText(text: String) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun QrImage(text: String) {
    val bitmap = remember(text) { qrBitmap(text, 640) }
    if (bitmap != null) {
        Image(
            bitmap = bitmap.asImageBitmap(),
            contentDescription = stringResource(R.string.bili_login_scan),
            modifier = Modifier.size(220.dp)
        )
    }
}

/** 把 QR 矩阵画成白底黑块的位图,四周留 4 格静区(少了静区扫码器认不出)。 */
private fun qrBitmap(text: String, px: Int): Bitmap? {
    val m = runCatching { QrCode.encode(text) }.getOrNull() ?: return null
    val quiet = 4
    val total = m.size + quiet * 2
    val cell = (px / total).coerceAtLeast(1)
    val side = cell * total
    val bmp = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    canvas.drawColor(android.graphics.Color.WHITE)
    val paint = Paint().apply {
        color = android.graphics.Color.BLACK
        style = Paint.Style.FILL
    }
    for (y in 0 until m.size) for (x in 0 until m.size) {
        if (m.at(x, y)) {
            val left = (x + quiet) * cell.toFloat()
            val top = (y + quiet) * cell.toFloat()
            canvas.drawRect(left, top, left + cell, top + cell, paint)
        }
    }
    return bmp
}
