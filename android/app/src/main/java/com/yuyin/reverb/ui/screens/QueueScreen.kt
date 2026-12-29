package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.heightIn
import androidx.compose.material.icons.rounded.DragHandle
import androidx.compose.material.icons.rounded.VerticalAlignTop
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.SnackbarDuration
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import com.yuyin.reverb.playback.QueueRemoval
import kotlinx.coroutines.launch
import kotlin.math.abs
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Switch
import androidx.compose.foundation.selection.toggleable
import androidx.compose.ui.semantics.Role
import com.yuyin.reverb.playback.PlayMode
import com.yuyin.reverb.playback.QueueContinuation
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
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.Artwork
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import com.yuyin.reverb.ui.components.coverChannelJump

/**
 * 待播(up next):手动排的接下来播放列表,点击单集直接跳播,可上下移动、移除、清空。
 *
 * 标题栏里那颗「清空」**只在独立页出现**:音阁里它是内嵌的一「段」,那颗动作由
 * [QueueBody] 的调用方(分段条右端)去摆,与「历史」段同一个走法。
 */
@Composable
fun QueueScreen(onBack: () -> Unit) {
    val current by PlayerController.current.collectAsStateWithLifecycle()
    if (current?.isMusic == true) {
        MusicQueuePage(onBack)
        return
    }
    val queue by PlayerController.userQueue.collectAsStateWithLifecycle()
    // 与音阁「待播」段那颗清空同一个走法:先确认再清(一刀切没有找回办法)。
    var askClear by remember { mutableStateOf(false) }

    if (askClear) {
        AlertDialog(
            onDismissRequest = { askClear = false },
            title = { Text(stringResource(R.string.queue_title)) },
            text = { Text(stringResource(R.string.confirm_clear_queue)) },
            confirmButton = {
                TextButton(onClick = {
                    PlayerController.clearQueue()
                    askClear = false
                }) { Text(stringResource(R.string.action_clear_confirm)) }
            },
            dismissButton = {
                TextButton(onClick = { askClear = false }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
    }

    Column(Modifier.fillMaxSize()) {
        Row(
            Modifier
                .fillMaxWidth()
                .padding(start = 4.dp, top = 24.dp, end = 16.dp, bottom = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = stringResource(R.string.a11y_back))
            }
            Spacer(Modifier.width(4.dp))
            Text(
                stringResource(R.string.queue_title),
                style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onBackground,
                modifier = Modifier.weight(1f)
            )
            if (queue.isNotEmpty()) {
                TextButton(onClick = { askClear = true }) {
                    Text(stringResource(R.string.action_clear_confirm))
                }
            }
        }
        QueueBody()
    }
}

/**
 * 队列主体(不含标题栏),供音阁「待播」段内嵌复用 —— 与 [InboxBody] 同一个形状。
 *
 * ⚠️ 这里 collect 的是 `PlayerController.userQueue`(StateFlow)。它在用户增删队列时整份替换,
 * 不是逐帧变,所以挂在段这一层不会像鸿蒙那侧的睡眠倒计时一样把整页打回重建
 * (那条坑记在 H64 / H77,判据是"它多久变一次")。
 */
@Composable
fun QueueBody(topPad: Dp = Dp(0f), scrollTopToken: Int = 0) {
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    val removed = stringResource(R.string.queue_removed)
    val undo = stringResource(R.string.action_undo)
    Box(Modifier.fillMaxSize()) {
        QueueList(topPad, scrollTopToken) { removal ->
            PlayerController.removeFromQueue(removal.episode.id)
            scope.launch {
                snackbar.currentSnackbarData?.dismiss()
                if (snackbar.showSnackbar(removed, undo, duration = SnackbarDuration.Short) == SnackbarResult.ActionPerformed) {
                    PlayerController.undoRemoval(removal)
                }
            }
        }
        SnackbarHost(snackbar, Modifier.align(Alignment.BottomCenter).padding(bottom = LocalGlassBottomPad.current))
    }
}

@Composable
private fun QueueList(topPad: Dp, scrollTopToken: Int, remove: (QueueRemoval) -> Unit) {
    val queue by PlayerController.userQueue.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    var dragging by remember { mutableStateOf<String?>(null) }
    var target by remember { mutableStateOf<String?>(null) }
    val moveUp = stringResource(R.string.a11y_queue_up)
    val moveDown = stringResource(R.string.a11y_queue_down)
    val toFront = stringResource(R.string.queue_move_first)
    val openChannelLabel = stringResource(R.string.a11y_open_channel)
    val listState = rememberLazyListState()
    OnNavReselect { listState.scrollToItem(0) }

    // 双击底部 tab 回顶(音阁「待播」段传进来;独立队列页走默认 0,不参与)。
    LaunchedEffect(scrollTopToken) {
        if (scrollTopToken > 0) listState.animateScrollToItem(0)
    }

    val current by PlayerController.current.collectAsStateWithLifecycle()
    val stop by PlayerController.sleepEndOfEpisode.collectAsStateWithLifecycle()
    val mix by PlayerController.radioMode.collectAsStateWithLifecycle()
    val continuation by PlayerController.continuation.collectAsStateWithLifecycle()
    val canContinue = current?.let { !it.isLive && !it.isMusic } == true

    LazyColumn(
        state = listState,
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(
            top = topPad,
            bottom = 24.dp + LocalGlassBottomPad.current
        )
    ) {
        item {
            current?.let { episode ->
                QueueHeading(stringResource(R.string.queue_now))
                QueueTitle(episode.title)
                if (canContinue) {
                    Row(
                        Modifier.fillMaxWidth().toggleable(stop, role = Role.Switch) { enabled ->
                            if (enabled) PlayerController.setSleepEndOfEpisode() else PlayerController.cancelSleep()
                        }.padding(horizontal = 16.dp, vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(stringResource(R.string.queue_stop_end), Modifier.weight(1f),
                            style = MaterialTheme.typography.bodyMedium)
                        Switch(checked = stop, onCheckedChange = null)
                    }
                }
            }
            if (queue.isEmpty()) {
                QueueHeading(stringResource(R.string.queue_no_manual))
                Row(Modifier.padding(horizontal = 16.dp, vertical = 4.dp)) {
                    Icon(Icons.Rounded.Add, contentDescription = null,
                        modifier = Modifier.size(24.dp), tint = MaterialTheme.colorScheme.primary)
                    Text(
                        stringResource(R.string.queue_empty, stringResource(R.string.queue_add),
                            stringResource(R.string.queue_play_next)),
                        modifier = Modifier.padding(start = 8.dp),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            } else {
                QueueHeading(stringResource(R.string.queue_manual) + " · " + queue.size)
            }
        }
        itemsIndexed(queue, key = { _, ep -> ep.id }) { index, ep ->
            // 封面单独可点 → 这一集所属频道页(判据与列表行同一条,见 Components.kt coverChannelJump)。
            // 待播这一列不做批量勾选:它**就是**队列本身,再"加入待播"是空操作。
            val jump = coverChannelJump(ep)
            var menu by remember { mutableStateOf(false) }
            val tint = when (ep.id) {
                target -> MaterialTheme.colorScheme.primaryContainer
                dragging -> MaterialTheme.colorScheme.surfaceVariant
                else -> Color.Transparent
            }
            fun moveTo(position: Int) {
                val from = PlayerController.userQueue.value.indexOfFirst { it.id == ep.id }
                if (from < 0) return
                PlayerController.move(from, position)
                if (position == 0) scope.launch { listState.scrollToItem(0) }
            }
            Row(
                Modifier.fillMaxWidth().background(tint)
                    .padding(start = 16.dp, end = 4.dp, top = 6.dp, bottom = 6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box {
                    Artwork(ep.artworkUrl, size = 44, corner = 8)
                    if (jump != null) {
                        // ⚠️ 覆盖层写在包住 Artwork 的 Box 里、用 matchParentSize:
                        // 做成 Row 的兄弟节点会多占一格,把 12dp 那道缝的排布顶歪。
                        Box(
                            Modifier
                                .matchParentSize()
                                .clip(RoundedCornerShape(8.dp))
                                .clickable(onClick = jump)
                                .semantics { contentDescription = openChannelLabel }
                        )
                    }
                }
                Spacer(Modifier.width(12.dp))
                Column(
                    Modifier.weight(1f).heightIn(min = 48.dp)
                        .clickable { PlayerController.playFromQueue(ep.id) }
                        .semantics {
                            customActions = buildList {
                                if (index > 0) {
                                    add(CustomAccessibilityAction(toFront) { moveTo(0); true })
                                    add(CustomAccessibilityAction(moveUp) { moveTo(index - 1); true })
                                }
                                if (index < queue.lastIndex) {
                                    add(CustomAccessibilityAction(moveDown) { moveTo(index + 1); true })
                                }
                            }
                        },
                    verticalArrangement = Arrangement.Center
                ) {
                    Text(
                        ep.title,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onBackground,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis
                    )
                    if (ep.podcastTitle.isNotBlank()) {
                        Text(
                            ep.podcastTitle,
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }
                IconButton(onClick = { moveTo(0) }, enabled = index > 0) {
                    Icon(Icons.Rounded.VerticalAlignTop, contentDescription = toFront)
                }
                // 拖柄完全在播放热区外。按真实行中心选落点，松手时才提交一次队列变动。
                Box(
                    Modifier.size(48.dp).pointerInput(ep.id, listState) {
                        var center = 0f
                        fun reset() { dragging = null; target = null }
                        try {
                            detectDragGestures(
                                onDragStart = {
                                    val row = listState.layoutInfo.visibleItemsInfo.firstOrNull { it.key == ep.id }
                                    if (row != null) {
                                        center = row.offset + row.size / 2f
                                        dragging = ep.id
                                    }
                                },
                                onDrag = { change, delta ->
                                    change.consume()
                                    center += delta.y
                                    target = listState.layoutInfo.visibleItemsInfo
                                        .filter { it.key is String }
                                        .minByOrNull { abs(it.offset + it.size / 2f - center) }?.key as? String
                                },
                                onDragEnd = {
                                    val currentQueue = PlayerController.userQueue.value
                                    val from = currentQueue.indexOfFirst { it.id == ep.id }
                                    val to = currentQueue.indexOfFirst { it.id == target }
                                    if (dragging == ep.id) PlayerController.move(from, to)
                                    reset()
                                },
                                onDragCancel = { reset() }
                            )
                        } finally {
                            if (dragging == ep.id) reset()
                        }
                    },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.DragHandle, stringResource(R.string.queue_drag),
                        tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Box {
                    IconButton(onClick = { menu = true }) {
                        Icon(Icons.Rounded.MoreHoriz, stringResource(R.string.episode_more, ep.title))
                    }
                    DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                        DropdownMenuItem(text = { Text(toFront) }, enabled = index > 0,
                            leadingIcon = { Icon(Icons.Rounded.VerticalAlignTop, null) },
                            onClick = { menu = false; moveTo(0) })
                        DropdownMenuItem(text = { Text(moveUp) }, enabled = index > 0,
                            leadingIcon = { Icon(Icons.Rounded.KeyboardArrowUp, null) },
                            onClick = { menu = false; moveTo(index - 1) })
                        DropdownMenuItem(text = { Text(moveDown) }, enabled = index < queue.lastIndex,
                            leadingIcon = { Icon(Icons.Rounded.KeyboardArrowDown, null) },
                            onClick = { menu = false; moveTo(index + 1) })
                        DropdownMenuItem(text = { Text(stringResource(R.string.a11y_queue_remove)) },
                            leadingIcon = { Icon(Icons.Rounded.Close, null) },
                            onClick = {
                                menu = false
                                remove(QueueRemoval(ep, index, queue.getOrNull(index + 1)?.id))
                            })
                    }
                }
            }
        }
        if (canContinue && !stop) {
            item {
                QueueHeading(stringResource(R.string.queue_after))
                QueueTitle(if (mix) stringResource(R.string.queue_smart) else continuationText(continuation))
            }
        }
    }
}

@Composable
private fun QueueHeading(label: String) {
    Text(label, Modifier.padding(start = 16.dp, top = 20.dp, end = 16.dp, bottom = 8.dp),
        color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelLarge)
}

@Composable
private fun QueueTitle(label: String) {
    Text(label, Modifier.padding(horizontal = 16.dp, vertical = 4.dp),
        style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onBackground)
}

@Composable
private fun continuationText(plan: QueueContinuation): String {
    val title = plan.title ?: return stringResource(R.string.queue_end)
    val source = stringResource(when (plan.source) {
        TAG_INBOX -> R.string.nav_feed
        TAG_FAV -> R.string.lib_favorites
        TAG_DL -> R.string.lib_downloads
        else -> R.string.queue_origin
    })
    return when (plan.mode) {
        PlayMode.SHUFFLE -> "$source · " + stringResource(R.string.queue_shuffle)
        PlayMode.REPEAT_ONE -> stringResource(R.string.queue_repeat) + " · $title"
        PlayMode.SEQUENTIAL -> "$source · $title"
    }
}
