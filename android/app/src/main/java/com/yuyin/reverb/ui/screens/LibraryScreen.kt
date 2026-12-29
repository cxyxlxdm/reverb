package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.background
import com.yuyin.reverb.data.model.Episode
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.automirrored.rounded.ViewList
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.EditNote
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Radio
import androidx.compose.material.icons.rounded.SmartDisplay
import androidx.compose.material.icons.rounded.CollectionsBookmark
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.local.EpisodeNote
import com.yuyin.reverb.data.model.DownloadStatus
import com.yuyin.reverb.data.model.DownloadedEpisode
import com.yuyin.reverb.data.model.Podcast
import com.yuyin.reverb.playback.DownloadManager
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.Artwork
import com.yuyin.reverb.ui.components.EpisodeBatchBar
import com.yuyin.reverb.ui.components.EpisodeListItem
import com.yuyin.reverb.ui.components.GLASS_CHIPS_TOP_PAD
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.ui.components.PlayModeButton
import com.yuyin.reverb.ui.components.PodcastGridItem
import com.yuyin.reverb.ui.components.PodcastListItem
import com.yuyin.reverb.ui.components.SELECTION_BAR_SLOT
import com.yuyin.reverb.ui.components.formatTime

/**
 * 音阁各子页的「列身份」。同一个串用在**两处**:列内某一行起播时把它随 `playQueue` 传下去,
 * 以及播放模式按它存盘。改值会让用户设备上已设的那一格静默失效。
 */
const val TAG_FAV = "fav"
const val TAG_DL = "dl"

/** 音阁菜单项标识(也是路由 `library/{section}` 的 section 参数)。 */
const val LIB_SEC_SUBS = "subs"
const val LIB_SEC_FAV = "fav"
const val LIB_SEC_DL = "dl"
const val LIB_SEC_QUEUE = "queue"
const val LIB_SEC_HISTORY = "history"
const val LIB_SEC_NOTES = "notes"
const val LIB_SEC_MUSIC = "music"
const val LIB_SEC_BILIBILI = "bilibili"
const val LIB_SEC_RADIO = "radio"

private data class LibraryEntry(val id: String, val label: String, val icon: ImageVector)

/**
 * 音阁(1.1.6):从「横滑分段 + 玻璃 chips」改成微信发现页式的**竖向图标菜单**。
 *
 * 每一行一个功能:订阅 / 收藏 / 下载 / 待播 / 历史 / 批注 / 哔哩哔哩 / 电台。
 * 点进去是各自的全屏子页(带返回顶栏,见 [LibrarySectionScreen]),列表不再挤在同一个
 * Swiper 里靠横滑切换。电台从底部 tab 挪到「哔哩哔哩」下面,追更回到底栏第二格,
 * 底栏三格为发现 / 追更 / 音阁。关闭电台设置时菜单不显示这一行。
 */
@Composable
fun LibraryScreen(
    onOpenSection: (String) -> Unit,
    onOpenListenStats: () -> Unit,
    onOpenFootprint: () -> Unit,
    onOpenSettings: () -> Unit,
    totalListenMs: Long,
    scrollTopToken: Int = 0
) {
    val listState = rememberLazyListState()
    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) listState.animateScrollToItem(0)
    }
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val radioEnabled by container.settingsStore.radioEnabled.collectAsStateWithLifecycle()
    val navigation by com.yuyin.reverb.data.local.NavigationStore.get(LocalContext.current).state.collectAsStateWithLifecycle()
    val entries = buildList {
        add(LibraryEntry(LIB_SEC_SUBS, stringResource(R.string.lib_subscriptions), Icons.Rounded.CollectionsBookmark))
        add(LibraryEntry(LIB_SEC_FAV, stringResource(R.string.lib_favorites), Icons.Rounded.FavoriteBorder))
        add(LibraryEntry(LIB_SEC_DL, stringResource(R.string.lib_downloads), Icons.Rounded.Download))
        add(LibraryEntry(LIB_SEC_QUEUE, stringResource(R.string.lib_queue), Icons.AutoMirrored.Rounded.QueueMusic))
        add(LibraryEntry(LIB_SEC_HISTORY, stringResource(R.string.lib_history), Icons.Rounded.History))
        add(LibraryEntry(LIB_SEC_NOTES, stringResource(R.string.lib_notes), Icons.Rounded.EditNote))
        if ("bilibili" !in navigation.disabled) add(LibraryEntry(LIB_SEC_BILIBILI, stringResource(R.string.lib_bilibili), Icons.Rounded.SmartDisplay))
        if ("music" !in navigation.disabled) add(LibraryEntry(LIB_SEC_MUSIC, stringResource(R.string.lib_music), Icons.AutoMirrored.Rounded.QueueMusic))
        // 电台从底栏搬进来后仍受「启用电台」设置控制:关掉时整行不出现(原来也是整格消失)。
        if (radioEnabled) {
            add(LibraryEntry(LIB_SEC_RADIO, stringResource(R.string.nav_radio), Icons.Rounded.Radio))
        }
    }
    Column(Modifier.fillMaxSize()) {
        ScreenHeader(
            title = stringResource(R.string.nav_library),
            titleSizeSp = 24f,
            action = {
                IconButton(onClick = onOpenSettings) {
                    Icon(
                        Icons.Rounded.Settings,
                        contentDescription = stringResource(R.string.nav_settings),
                        tint = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        )
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 24.dp)
        ) {
            item(key = "library_summary") {
                val stamps by container.stampStore.stamps.collectAsStateWithLifecycle()
                LibrarySummary(totalListenMs, stamps.size, onOpenListenStats, onOpenFootprint)
            }
            items(entries, key = { it.id }) { e ->
                val count = when (e.id) {
                    LIB_SEC_DL -> container.downloadStore.downloads.collectAsStateWithLifecycle().value.size
                    LIB_SEC_QUEUE -> PlayerController.userQueue.collectAsStateWithLifecycle().value.size
                    LIB_SEC_NOTES -> container.noteStore.notes.collectAsStateWithLifecycle().value.size
                    else -> 0
                }
                Column {
                    if (e.id == LIB_SEC_BILIBILI) {
                        Spacer(Modifier.height(16.dp))
                    } else if (e.id != LIB_SEC_SUBS) {
                        HorizontalDivider(
                            modifier = Modifier.padding(start = 68.dp, end = 16.dp),
                            thickness = 0.5.dp,
                            color = MaterialTheme.colorScheme.outline.copy(alpha = 0.4f)
                        )
                    }
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clickable { onOpenSection(e.id) }
                            .padding(horizontal = 16.dp, vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            Modifier
                                .size(38.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.12f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                e.icon,
                                contentDescription = null,
                                tint = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.size(21.dp)
                            )
                        }
                        Spacer(Modifier.width(14.dp))
                        Text(
                            e.label,
                            style = MaterialTheme.typography.bodyLarge,
                            color = MaterialTheme.colorScheme.onBackground,
                            modifier = Modifier.weight(1f)
                        )
                        if (count > 0) {
                            Text(
                                count.toString(),
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.padding(start = 12.dp)
                            )
                        }
                        Spacer(Modifier.width(8.dp))
                        Icon(
                            Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null,
                            tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
                            modifier = Modifier.size(18.dp)
                        )
                    }
                }
            }
        }
    }
}

/**
 * 音阁子页:返回顶栏 + 该功能的完整列表。电台直接复用 [RadioScreen] 的子页形态;
 * 哔哩哔哩复用 [BilibiliFollowDialog] 的内嵌形态;其余分段与旧版音阁各段是同一份 composable。
 */
@Composable
fun LibrarySectionScreen(
    section: String,
    onBack: () -> Unit,
    onOpen: (Podcast) -> Unit,
    root: Boolean = false
) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    if (section == LIB_SEC_RADIO) {
        val enabled by container.settingsStore.radioEnabled.collectAsStateWithLifecycle()
        if (enabled) RadioScreen(onBack = onBack)
        else LaunchedEffect(Unit) { onBack() }
        return
    }
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val points by container.historyStore.points.collectAsStateWithLifecycle()
    val subsGrid by container.settingsStore.subsGrid.collectAsStateWithLifecycle()
    val queue by PlayerController.userQueue.collectAsStateWithLifecycle()
    var pendingClear by remember { mutableStateOf<String?>(null) }

    val title = when (section) {
        LIB_SEC_SUBS -> stringResource(R.string.lib_subscriptions)
        LIB_SEC_FAV -> stringResource(R.string.lib_favorites)
        LIB_SEC_DL -> stringResource(R.string.lib_downloads)
        LIB_SEC_QUEUE -> stringResource(R.string.lib_queue)
        LIB_SEC_HISTORY -> stringResource(R.string.lib_history)
        LIB_SEC_NOTES -> stringResource(R.string.lib_notes)
        LIB_SEC_MUSIC -> stringResource(R.string.lib_music)
        LIB_SEC_BILIBILI -> stringResource(R.string.lib_bilibili)
        else -> stringResource(R.string.nav_library)
    }

    if (pendingClear == LIB_SEC_HISTORY) ManageHistoryDialog(container.historyStore) { pendingClear = null }
    if (pendingClear == LIB_SEC_QUEUE) {
        AlertDialog(
            onDismissRequest = { pendingClear = null },
            title = { Text(stringResource(R.string.queue_title)) },
            text = { Text(stringResource(R.string.confirm_clear_queue)) },
            confirmButton = {
                TextButton(onClick = {
                    PlayerController.clearQueue()
                    pendingClear = null
                }) { Text(stringResource(R.string.action_clear_confirm)) }
            },
            dismissButton = {
                TextButton(onClick = { pendingClear = null }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
    }

    if (section == LIB_SEC_MUSIC) {
        MusicLibrary(onBack, root)
        return
    }
    if (section == LIB_SEC_BILIBILI) {
        // 1.1.7:标题栏交给内嵌面板自己画 —— 普通页 / UP 主页 / 搜索页三种状态共用同一只
        // TopBar,进 UP 主页不会再多出一条「哔哩哔哩」标题栏;登录 / 退出仍在标题栏右上角。
        BilibiliFollowDialog(onDismiss = {}, embedded = true, onBack = onBack)
        return
    }

    Column(Modifier.fillMaxSize()) {
        TopBar(
            title = title,
            onBack = onBack,
            action = {
                when (section) {
                    LIB_SEC_SUBS -> IconButton(onClick = { container.settingsStore.setSubsGrid(!subsGrid) }) {
                        Icon(
                            if (subsGrid) Icons.AutoMirrored.Rounded.ViewList else Icons.Rounded.GridView,
                            contentDescription = stringResource(R.string.subs_layout_toggle),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    LIB_SEC_FAV -> PlayModeButton(TAG_FAV)
                    LIB_SEC_DL -> PlayModeButton(TAG_DL)
                    LIB_SEC_QUEUE -> if (queue.isNotEmpty()) {
                        TextButton(onClick = { pendingClear = LIB_SEC_QUEUE }) {
                            Text(stringResource(R.string.action_clear_confirm))
                        }
                    }
                    LIB_SEC_HISTORY -> if (history.isNotEmpty() || points.isNotEmpty()) {
                        IconButton(onClick = { pendingClear = LIB_SEC_HISTORY }) {
                            Icon(Icons.Rounded.Tune, contentDescription = stringResource(R.string.set_clear_history))
                        }
                    }
                }
            }
        )
        when (section) {
            LIB_SEC_SUBS -> SubscriptionsSection(subsGrid, onOpen, topPad = 0.dp)
            LIB_SEC_FAV -> FavoritesSection(topPad = 0.dp)
            LIB_SEC_DL -> DownloadsSection(topPad = 0.dp)
            LIB_SEC_QUEUE -> QueueBody(topPad = 4.dp)
            LIB_SEC_HISTORY -> HistorySection(history, topPad = 0.dp)
            LIB_SEC_NOTES -> NotesSection(topPad = 0.dp)
        }
    }
}

@Composable
private fun SubscriptionsSection(
    gridLayout: Boolean,
    onOpen: (Podcast) -> Unit,
    topPad: Dp = GLASS_CHIPS_TOP_PAD
) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val subs by container.subscriptionStore.subscriptions.collectAsStateWithLifecycle()
    val gridState = rememberLazyGridState()
    val listState = rememberLazyListState()
    OnNavReselect { listState.scrollToItem(0) }

    if (subs.isEmpty()) {
        EmptyHint(stringResource(R.string.empty_library))
        return
    }

    if (gridLayout) {
        LazyVerticalGrid(
            columns = GridCells.Adaptive(minSize = 104.dp),
            state = gridState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                start = 16.dp, end = 16.dp,
                top = 4.dp + topPad,
                bottom = 24.dp + LocalGlassBottomPad.current
            ),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            items(subs, key = { it.id }) { p -> PodcastGridItem(p) { onOpen(p) } }
        }
    } else {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                top = topPad,
                bottom = 24.dp + LocalGlassBottomPad.current
            )
        ) {
            items(subs, key = { it.id }) { p -> PodcastListItem(p) { onOpen(p) } }
        }
    }
}

@Composable
private fun FavoritesSection(topPad: Dp = GLASS_CHIPS_TOP_PAD) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val favorites by container.favoriteStore.favorites.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val listState = rememberLazyListState()
    OnNavReselect { listState.scrollToItem(0) }
    var picked by remember { mutableStateOf(emptySet<String>()) }

    if (favorites.isEmpty()) {
        EmptyHint(stringResource(R.string.empty_favorites))
        return
    }
    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                top = topPad,
                bottom = 24.dp + LocalGlassBottomPad.current +
                    if (picked.isNotEmpty()) SELECTION_BAR_SLOT else 0.dp
            )
        ) {
            items(favorites, key = { it.id }) { ep ->
                val played = history.firstOrNull { it.episode.id == ep.id }?.played ?: false
                EpisodeListItem(
                    episode = ep,
                    isCurrent = current?.id == ep.id,
                    isPlaying = isPlaying,
                    onPlay = { PlayerController.playOrToggle(ep, favorites, TAG_FAV) },
                    showPodcastTitle = true,
                    isFavorite = true,
                    onToggleFavorite = { container.favoriteStore.toggle(ep) },
                    played = played,
                    onPlayNext = { PlayerController.playNext(ep) },
                    onEnqueue = { PlayerController.enqueue(ep) },
                    selectionMode = picked.isNotEmpty(),
                    selected = ep.id in picked,
                    onToggleSelect = {
                        picked = if (ep.id in picked) picked - ep.id else picked + ep.id
                    },
                    onEnterSelection = { picked = setOf(ep.id) }
                )
            }
        }
        EpisodeBatchBar(
            picked = picked,
            episodes = favorites,
            onPicked = { picked = it },
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(horizontal = 16.dp)
                .padding(bottom = LocalGlassBottomPad.current + 4.dp)
        )
    }
}

@Composable
internal fun DownloadsSection(topPad: Dp = GLASS_CHIPS_TOP_PAD) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val downloads by container.downloadStore.downloads.collectAsStateWithLifecycle()
    val links by container.downloadStore.links.collectAsStateWithLifecycle()
    val statuses by DownloadManager.states.collectAsStateWithLifecycle()
    var removeLink by remember { mutableStateOf<Episode?>(null) }
    val history by container.historyStore.history.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    var pendingDelete by remember { mutableStateOf<DownloadedEpisode?>(null) }
    var picked by remember { mutableStateOf(emptySet<String>()) }
    val listState = rememberLazyListState()
    OnNavReselect { listState.scrollToItem(0) }
    val episodes = remember(downloads) { downloads.map { it.episode } }

    if (downloads.isEmpty() && links.isEmpty()) {
        EmptyHint(stringResource(R.string.empty_downloads))
        return
    }
    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                top = topPad,
                bottom = 24.dp + LocalGlassBottomPad.current +
                    if (picked.isNotEmpty()) SELECTION_BAR_SLOT else 0.dp
            )
        ) {
            if (links.isNotEmpty()) {
                item {
                    Text(stringResource(R.string.backup_download_count, links.size),
                        style = MaterialTheme.typography.titleSmall,
                        modifier = Modifier.padding(horizontal = 20.dp, vertical = 12.dp))
                }
                items(links, key = { "link:${it.id}" }) { episode ->
                    DownloadLinkRow(episode, statuses[episode.id], onRemove = { removeLink = episode })
                }
                if (downloads.isNotEmpty()) item {
                    Text(stringResource(R.string.backup_offline),
                        style = MaterialTheme.typography.titleSmall,
                        modifier = Modifier.padding(horizontal = 20.dp, vertical = 12.dp))
                }
            }
            items(downloads) { d ->
                val played = history.firstOrNull { it.episode.id == d.episode.id }?.played ?: false
                EpisodeListItem(
                    episode = d.episode,
                    isCurrent = current?.id == d.episode.id,
                    isPlaying = isPlaying,
                    onPlay = { PlayerController.playOrToggle(d.episode, episodes, TAG_DL) },
                    showPodcastTitle = true,
                    downloadStatus = DownloadStatus.Completed,
                    onDeleteDownload = { pendingDelete = d },
                    downloadedPath = d.localPath,
                    played = played,
                    onPlayNext = { PlayerController.playNext(d.episode) },
                    onEnqueue = { PlayerController.enqueue(d.episode) },
                    selectionMode = picked.isNotEmpty(),
                    selected = d.episode.id in picked,
                    onToggleSelect = {
                        picked = if (d.episode.id in picked) picked - d.episode.id
                        else picked + d.episode.id
                    },
                    onEnterSelection = { picked = setOf(d.episode.id) }
                )
            }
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

    removeLink?.let { episode ->
        AlertDialog(
            onDismissRequest = { removeLink = null },
            title = { Text(stringResource(R.string.backup_remove_link)) },
            text = { Text(episode.title) },
            confirmButton = {
                TextButton(onClick = {
                    container.downloadStore.removeLink(episode.id)
                    removeLink = null
                }) { Text(stringResource(R.string.action_delete)) }
            },
            dismissButton = {
                TextButton(onClick = { removeLink = null }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
    }

    pendingDelete?.let { d ->
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = { Text(stringResource(R.string.download_delete_title)) },
            text = { Text(stringResource(R.string.download_delete_message, d.episode.title)) },
            confirmButton = {
                TextButton(onClick = {
                    DownloadManager.delete(d.episode.id)
                    pendingDelete = null
                }) { Text(stringResource(R.string.action_delete)) }
            },
            dismissButton = {
                TextButton(onClick = { pendingDelete = null }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
    }
}

@Composable
private fun DownloadLinkRow(episode: Episode, status: DownloadStatus?, onRemove: () -> Unit) {
    val busy = status is DownloadStatus.Downloading || status == DownloadStatus.Queued
    val failed = status == DownloadStatus.Failed || episode.audioUrl.isBlank()
    Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(episode.title.ifBlank { episode.podcastTitle }, maxLines = 2, overflow = TextOverflow.Ellipsis)
            if (failed) Text(stringResource(R.string.backup_unavailable),
                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
            else if (episode.podcastTitle.isNotBlank()) Text(episode.podcastTitle,
                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        when {
            busy -> androidx.compose.material3.CircularProgressIndicator(
                modifier = Modifier.padding(12.dp).size(24.dp), strokeWidth = 2.dp)
            episode.audioUrl.isNotBlank() -> TextButton(onClick = { DownloadManager.download(episode) }) {
                Text(stringResource(if (failed) R.string.action_retry else R.string.action_download))
            }
        }
        IconButton(enabled = !busy, onClick = onRemove) {
            Icon(Icons.Rounded.DeleteOutline, contentDescription = stringResource(R.string.backup_remove_link))
        }
    }
}

@Composable
private fun HistorySection(
    history: List<com.yuyin.reverb.data.model.HistoryEntry>,
    topPad: Dp = GLASS_CHIPS_TOP_PAD
) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    var picked by remember { mutableStateOf(emptySet<String>()) }
    val episodes = remember(history) { history.map { it.episode } }
    val listState = rememberLazyListState()
    OnNavReselect { listState.scrollToItem(0) }

    if (history.isEmpty()) {
        EmptyHint(stringResource(R.string.empty_history))
        return
    }
    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                top = topPad,
                bottom = 24.dp + LocalGlassBottomPad.current +
                    if (picked.isNotEmpty()) SELECTION_BAR_SLOT else 0.dp
            )
        ) {
            items(history) { h ->
                EpisodeListItem(
                    episode = h.episode,
                    isCurrent = current?.id == h.episode.id,
                    isPlaying = isPlaying,
                    onPlay = { PlayerController.playOrToggle(h.episode, episodes) },
                    showPodcastTitle = true,
                    played = h.played,
                    onTogglePlayed = if (h.played) {
                        { container.historyStore.markPlayed(h.episode.id, false) }
                    } else null,
                    onPlayNext = { PlayerController.playNext(h.episode) },
                    onEnqueue = { PlayerController.enqueue(h.episode) },
                    selectionMode = picked.isNotEmpty(),
                    selected = h.episode.id in picked,
                    onToggleSelect = {
                        picked = if (h.episode.id in picked) picked - h.episode.id
                        else picked + h.episode.id
                    },
                    onEnterSelection = { picked = setOf(h.episode.id) }
                )
            }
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

@Composable
private fun NotesSection(topPad: Dp = GLASS_CHIPS_TOP_PAD) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val notes by container.noteStore.notes.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val isPlaying by PlayerController.isPlaying.collectAsStateWithLifecycle()
    var pendingDelete by remember { mutableStateOf<EpisodeNote?>(null) }
    val listState = rememberLazyListState()
    OnNavReselect { listState.scrollToItem(0) }

    if (notes.isEmpty()) {
        EmptyHint(stringResource(R.string.note_empty, stringResource(R.string.action_note)))
        return
    }
    LazyColumn(
        state = listState,
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(
            top = topPad,
            bottom = 24.dp + LocalGlassBottomPad.current
        )
    ) {
        item { NoteReplayEntry(notes) }
        items(notes, key = { it.id }) { n ->
            NoteRowItem(
                note = n,
                isCurrent = current?.id == n.episode.id,
                isPlaying = isPlaying,
                onPlay = { PlayerController.playAt(n.episode, n.positionMs) },
                onDelete = { pendingDelete = n }
            )
        }
    }

    pendingDelete?.let { n ->
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = { Text(stringResource(R.string.note_delete_title)) },
            text = { Text(stringResource(R.string.note_delete_message, n.text)) },
            confirmButton = {
                TextButton(onClick = {
                    container.noteStore.remove(n.id)
                    pendingDelete = null
                }) { Text(stringResource(R.string.action_delete)) }
            },
            dismissButton = {
                TextButton(onClick = { pendingDelete = null }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
    }
}

/**
 * 一行批注。沿用 [EpisodeListItem] 的行视觉语言(封面 52dp → 14dp 缝 → 双行文本列 → 尾部动作),
 * 换掉的只有主次:**主行是自己写的那句话**,次行才是「哪一秒 · 哪一集」。
 */
@Composable
private fun NoteRowItem(
    note: EpisodeNote,
    isCurrent: Boolean,
    isPlaying: Boolean,
    onPlay: () -> Unit,
    onDelete: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onPlay)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(Modifier.size(52.dp), contentAlignment = Alignment.Center) {
            Artwork(note.episode.artworkUrl, size = 52, corner = 10)
            Box(
                Modifier
                    .matchParentSize()
                    .clip(RoundedCornerShape(10.dp))
                    .background(Color.Black.copy(alpha = if (isCurrent) 0.42f else 0.28f))
            )
            Icon(
                if (isCurrent && isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                contentDescription = stringResource(if (isCurrent && isPlaying) R.string.a11y_pause else R.string.a11y_play),
                tint = Color.White,
                modifier = Modifier.size(24.dp)
            )
        }
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(
                note.text,
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onBackground,
                maxLines = 3,
                overflow = TextOverflow.Ellipsis
            )
            Spacer(Modifier.height(4.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier
                        .clip(RoundedCornerShape(6.dp))
                        .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.12f))
                        .padding(horizontal = 6.dp, vertical = 2.dp)
                ) {
                    Text(
                        formatTime(note.positionMs),
                        style = MaterialTheme.typography.labelSmall,
                        fontWeight = FontWeight.SemiBold,
                        color = MaterialTheme.colorScheme.primary
                    )
                }
                Spacer(Modifier.width(8.dp))
                Text(
                    note.episode.title,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
            }
        }
        IconButton(onClick = onDelete) {
            Icon(
                Icons.Rounded.DeleteOutline,
                contentDescription = stringResource(R.string.a11y_note_delete),
                tint = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}
