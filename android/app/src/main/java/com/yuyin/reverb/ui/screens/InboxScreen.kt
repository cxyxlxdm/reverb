package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.TextButton
import androidx.compose.ui.platform.LocalConfiguration
import com.yuyin.reverb.data.local.InboxRefresh
import java.text.DateFormat
import java.util.Date
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.clickable
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.ui.text.style.TextOverflow
import com.yuyin.reverb.data.local.InboxReading
import com.yuyin.reverb.data.local.inboxPrefixCount
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.util.ShortHash
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.pulltorefresh.PullToRefreshContainer
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.EpisodeBatchBar
import com.yuyin.reverb.ui.components.EpisodeListItem
import com.yuyin.reverb.ui.components.PlayModeButton
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.ui.components.SELECTION_BAR_SLOT
import kotlinx.coroutines.launch

/**
 * 「追更」列表主体:合并所有订阅的**全部单集**(2026-10-10 起不再只留每源最新几集)。
 * 缓存秒显 + 进入即后台刷新 + 下拉刷新。
 * 不含标题栏(留给 [FeedScreen] 包;提升成顶层页之后没有第二个内嵌方了)。
 *
 * 顺序固定「最新发布在前」(InboxStore 的口径,发现首页那一节是同一份列表的**最新 20 条**);
 * 想按别的走法连着听,是播放模式的事(见 `playback.PlayMode`)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun InboxBody(scrollTopToken: Int, visible: Boolean) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val subs by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()
    val all by container.inboxStore.episodes.collectAsStateWithLifecycle()
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val pullState = rememberPullToRefreshState()
    val listState = rememberLazyListState()

    // 双击底部 tab 回顶(见 `ReverbRoot.MainShell` 的三颗 token)。
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("inbox_reading", 0) }
    val baseline = remember(visible) { prefs.all.mapValues { it.value.toString() } }
    val reading = remember(all, baseline) { InboxReading(all, baseline) }
    var unheard by remember { mutableStateOf(false) }
    var feed by remember { mutableStateOf("") }
    val points by container.historyStore.points.collectAsStateWithLifecycle()
    val heard = remember(history, unheard) {
        if (unheard) history.filter { it.played || it.positionMs > 0 }.mapTo(hashSetOf()) { it.episode.id }
        else emptySet()
    }
    val saved = if (unheard) points.keys else emptySet()
    val incoming = remember(reading, feed, heard, saved) { reading.filter(all, feed, heard, saved) }
    // 只在数据到达时采样滚动位置，不在每帧滚动时改列表。LazyColumn 的单集 id
    // 让首个可见项连同像素偏移一起保留。补齐尾部历史不计入顶部提示。
    var accepted by remember(visible, feed, unheard) { mutableStateOf(incoming) }
    val pending = remember(incoming, accepted) {
        if (visible && listState.canScrollBackward) inboxPrefixCount(accepted, incoming) else 0
    }
    val episodes = remember(incoming, pending) { if (pending == 0) incoming else incoming.drop(pending) }
    LaunchedEffect(incoming, pending) {
        if (pending == 0) accepted = incoming
    }
    val boundary = remember(episodes, reading) { episodes.takeWhile { it.id in reading.added }.size }
    LaunchedEffect(visible, reading, subs, pending) {
        if (!visible || pending > 0) return@LaunchedEffect
        val keys = subs.mapTo(hashSetOf()) { ShortHash.hex16(it.feedUrl) }
        val edit = prefs.edit()
        (prefs.all.keys - keys).forEach { edit.remove(it) }
        reading.heads.forEach { (key, value) -> if (key in keys) edit.putString(key, value) }
        edit.apply()
    }
    LaunchedEffect(subs) { if (subs.none { it.feedUrl == feed }) feed = "" }

    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) {
            accepted = incoming
            listState.scrollToItem(0)
        }
    }

    // 多选(批量加入待播)的已选集合。放在这一层而不是行里:行会被 LazyColumn 回收,
    // 且「全选」要一次改整列。空集 = 不在选择模式。
    var picked by remember { mutableStateOf(emptySet<String>()) }

    val status by container.inboxStore.status.collectAsStateWithLifecycle()
    LaunchedEffect(subs) { container.inboxStore.refresh(subs, container.repository) }
    val scope = rememberCoroutineScope()
    if (pullState.isRefreshing) {
        LaunchedEffect(subs) {
            try {
                container.inboxStore.refresh(subs, container.repository)
            } finally {
                pullState.endRefresh()
            }
        }
    }
    ScreenHeader(
        title = stringResource(R.string.nav_feed),
        notice = if (pending > 0 && picked.isEmpty()) stringResource(R.string.inbox_new_above, pending) else null,
        onNotice = {
            accepted = incoming
            scope.launch { listState.scrollToItem(0) }
        },
        action = if (all.isEmpty()) null else ({ PlayModeButton(TAG_INBOX) })
    )
    if (picked.isEmpty()) TimeBudgetButton()
    Box(
        Modifier
            .fillMaxSize()
            .clipToBounds() // 裁掉静止态越界露出的指示器(圆圈常驻的根因)
            .nestedScroll(pullState.nestedScrollConnection)
    ) {
        when {
            subs.isEmpty() -> Unit
            else -> LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(
                    bottom = 24.dp + LocalGlassBottomPad.current +
                        if (picked.isNotEmpty()) SELECTION_BAR_SLOT else 0.dp
                )
            ) {
                if (all.isNotEmpty() && picked.isEmpty()) {
                    item(key = "inbox:filters") {
                        InboxFilters(subs, feed, unheard) { url, onlyUnheard ->
                            feed = url
                            unheard = onlyUnheard
                            scope.launch { listState.scrollToItem(0) }
                        }
                    }
                }
                item(key = "inbox:refresh") {
                    InboxRefreshSummary(status, subs.filter { it.feedUrl in status.failed }.map { it.title }) {
                        scope.launch { container.inboxStore.refresh(subs, container.repository, retryOnly = true) }
                    }
                }
                if (all.isNotEmpty() && episodes.isEmpty()) {
                    item {
                        Column(Modifier.fillMaxWidth().padding(24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(stringResource(R.string.inbox_filter_empty))
                            TextButton(onClick = { feed = ""; unheard = false }) {
                                Text(stringResource(R.string.inbox_show_all))
                            }
                        }
                    }
                } else if (all.isEmpty() && status.failed.isEmpty()) {
                    item {
                        Box(Modifier.fillParentMaxHeight(0.65f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                            if (status.running || status.successful == 0) LoadingBox()
                            else EmptyHint(stringResource(R.string.inbox_empty_no_updates))
                        }
                    }
                }
                itemsIndexed(episodes, key = { _, ep -> ep.id }) { index, ep ->
                    val played = history.firstOrNull { it.episode.id == ep.id }?.played ?: false
                    EpisodeListItem(
                        episode = ep,
                        isCurrent = current?.id == ep.id,
                        isPlaying = isPlaying,
                        onPlay = { PlayerController.playOrToggle(ep, episodes, TAG_INBOX) },
                        showPodcastTitle = true,
                        played = played,
                        // 不给「标记已播完」:这一列的语义是"订阅的最新更新",标完在这里
                        // 既看不出变化也没处撤 —— 而且这些集大多没有历史条目,markPlayed 对它们是
                        // **静默空操作**(见 HistoryStore.markPlayed 的入口判断)。规则见 Components.kt。
                        onPlayNext = { PlayerController.playNext(ep) },
                        onEnqueue = { PlayerController.enqueue(ep) },
                        selectionMode = picked.isNotEmpty(),
                        selected = ep.id in picked,
                        onToggleSelect = {
                            picked = if (ep.id in picked) picked - ep.id else picked + ep.id
                        },
                        onEnterSelection = { picked = setOf(ep.id) }
                    )
                    if (index + 1 == boundary) {
                        Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                            HorizontalDivider(Modifier.weight(1f))
                            Text(stringResource(R.string.inbox_boundary), Modifier.padding(horizontal = 12.dp),
                                style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
                            HorizontalDivider(Modifier.weight(1f))
                        }
                    }
                }
            }
        }
        // 同 CategoryPage:指示器下移躲开玻璃分类条,且不拉不转时不组合,
        // 免得 m3 1.2 静止态的圆从玻璃条下缘半露出来。
        if (pullState.isRefreshing || pullState.verticalOffset > 0f) {
            PullToRefreshContainer(
                state = pullState,
                modifier = Modifier.align(Alignment.TopCenter)
            )
        }
        EpisodeBatchBar(
            picked = picked,
            episodes = episodes,
            onPicked = { picked = it },
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(horizontal = 16.dp)
                .padding(bottom = LocalGlassBottomPad.current + 4.dp)
        )
    }
}

/**
 * 「最新」这一列的身份串。用在**两处**,两边必须是同一个值:
 * 标题栏那颗播放模式按钮按它读写自己那一格,列表里某一行起播时把它随 `playQueue` 传下去
 * (装机日志里 `tag='…'` 读到的就是它)。否则「在这一列设的模式」和「这一列起播时用的模式」
 * 各走各的,而且不报错,只表现成"设了没生效"。
 *
 * 它原先与 `TAG_FAV`/`TAG_DL` 一起写在 `LibraryScreen.kt`(那时这一列是音阁的第 2 段);
 * 2026-10-08 这一列提升成顶层「追更」页,串跟着搬到这里来。**值没变** ——
 * 播放模式是按这个串存盘的,改值会让用户设备上已设的那一格失效。
 */
const val TAG_INBOX = "inbox"

/**
 * 顶层「追更」页 = 标题栏 + [InboxBody]。
 *
 * 为什么提上来:内容是"我订阅的频道播过的全部单集",是每天打开 App 要看的第一眼,
 * 而它原先埋在音阁六个分段里、要靠横滑才够得着。
 *
 * ⚠️ [DiscoverScreen] 首屏那一节「最新更新」读的是**同一个 inboxStore**,但**不是同一份列表**:
 * 这一页是全量(可一直往下翻到最早的集),那一节只是最新 `HOME_LATEST_MAX` 条。
 * 两个入口指向同一个数据源是有意保留的 —— 那一节是给「降级首屏」(无目录时打开就看到
 * 新内容)用的,且它的下面还挂着导入入口,不能顶到几千行以下;这一页才是这一列自己的管理入口
 * (标题栏那颗按钮按 `TAG_INBOX` 存这一列的播放模式;那一节起播走不带 tag 的重载,因此读不到这个模式)。
 *
 * 标题栏右端那颗是**本列的播放模式按钮**,与频道主页、收藏、下载用的是同一颗
 * (`Components.kt PlayModeButton`)。位置从分段条右端搬到标题栏,功能不能因为搬家而丢。
 */
@Composable
fun FeedScreen(visible: Boolean, scrollTopToken: Int, onDiscover: () -> Unit) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val subs by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()
    val episodes by container.inboxStore.episodes.collectAsStateWithLifecycle()
    // 导入完成时订阅列表会立即变化，选择器和结果对话框必须留在空态分支外。
    val context = LocalContext.current
    val launchImport = rememberOpmlImport()
    Column(Modifier.fillMaxSize()) {
        if (subs.isEmpty()) {
            ScreenHeader(title = stringResource(R.string.nav_feed))
            TimeBudgetButton()
            LaunchedEffect(Unit) {
                context.getSharedPreferences("inbox_reading", 0).edit().clear().apply()
            }
            LaunchedEffect(episodes) {
                if (episodes.isNotEmpty() && container.subscriptionStore.subscriptions.value.isEmpty()) {
                    container.inboxStore.refresh(emptyList(), container.repository)
                }
            }
            Column(
                modifier = Modifier.fillMaxSize()
                    .padding(bottom = LocalGlassBottomPad.current)
                    .verticalScroll(rememberScrollState()).padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp, Alignment.CenterVertically)
            ) {
                Text(stringResource(R.string.inbox_start), style = MaterialTheme.typography.titleLarge,
                    textAlign = TextAlign.Center)
                Text(stringResource(R.string.inbox_empty_no_subs), textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(bottom = 12.dp))
                Button(colors = actionButtonColors(), onClick = onDiscover, modifier = Modifier.heightIn(min = 48.dp)) {
                    Text(stringResource(R.string.inbox_discover))
                }
                OutlinedButton(onClick = launchImport, modifier = Modifier.heightIn(min = 48.dp)) {
                    Text(stringResource(R.string.inbox_import))
                }
            }
        } else {
            InboxBody(scrollTopToken, visible)
        }
    }
}

@Composable
private fun InboxRefreshSummary(status: InboxRefresh, failedTitles: List<String>, retry: () -> Unit) {
    val locale = LocalConfiguration.current.locales[0]
    val last = remember(status.lastSuccess, locale) {
        DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT, locale)
            .format(Date(status.lastSuccess))
    }
    val busy = status.running || (status.successful == 0 && status.failed.isEmpty())
    val count = stringResource(R.string.inbox_updated, status.successful)
    val summary = when {
        busy -> stringResource(R.string.inbox_refreshing)
        status.failed.isEmpty() -> count
        else -> count + " · " + stringResource(R.string.inbox_failed, status.failed.size)
    }
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(Modifier.weight(1f)) {
            Text(summary, style = MaterialTheme.typography.labelMedium,
                color = if (!busy && status.failed.isNotEmpty()) MaterialTheme.colorScheme.error
                    else MaterialTheme.colorScheme.onSurfaceVariant)
            if (!busy && failedTitles.isNotEmpty()) {
                Text(failedTitles.joinToString(" · "), style = MaterialTheme.typography.bodySmall,
                    maxLines = 2, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
            }
            if (status.lastSuccess > 0) {
                Text(stringResource(R.string.inbox_last_success, last),
                    style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        if (!busy && failedTitles.isNotEmpty()) {
            TextButton(onClick = retry) { Text(stringResource(R.string.inbox_retry_failed)) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
private fun InboxFilters(subs: List<Podcast>, feed: String, unheard: Boolean, change: (String, Boolean) -> Unit) {
    var selecting by remember { mutableStateOf(false) }
    val selected = subs.firstOrNull { it.feedUrl == feed }
    FlowRow(Modifier.fillMaxWidth().padding(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        FilterChip(!unheard && selected == null, { change("", false) }, { Text(stringResource(R.string.filter_all)) })
        FilterChip(unheard, { change(feed, !unheard) }, { Text(stringResource(R.string.inbox_unheard)) })
        FilterChip(selected != null, { selecting = true }, {
            Text(selected?.title ?: stringResource(R.string.inbox_filter), maxLines = if (selected == null) Int.MAX_VALUE else 2,
                overflow = TextOverflow.Ellipsis)
        })
    }
    if (selecting) AlertDialog(
        onDismissRequest = { selecting = false },
        title = { Text(stringResource(R.string.inbox_filter)) },
        text = {
            LazyColumn(Modifier.heightIn(max = 380.dp)) {
                items(subs, key = { it.feedUrl }) { sub ->
                    Text(sub.title, Modifier.fillMaxWidth().clickable {
                        change(sub.feedUrl, unheard)
                        selecting = false
                    }.padding(vertical = 14.dp),
                        color = if (feed == sub.feedUrl) MaterialTheme.colorScheme.primary
                            else MaterialTheme.colorScheme.onSurface)
                }
            }
        },
        confirmButton = {
            TextButton(onClick = { change("", false); selecting = false }) {
                Text(stringResource(R.string.inbox_show_all))
            }
        }
    )
}
