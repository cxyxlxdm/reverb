package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.share.MusicShare
import com.yuyin.reverb.ui.theme.actionButtonColors
import androidx.compose.animation.core.tween
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import com.yuyin.reverb.data.local.MusicShelf
import androidx.activity.compose.BackHandler
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.LocalMusic
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.playback.PlayMode
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

@Composable
@OptIn(ExperimentalFoundationApi::class)
fun MusicLibrary(onBack: () -> Unit, root: Boolean = false) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val container = (context.applicationContext as com.yuyin.reverb.ReverbApp).container
    val settings = container.settingsStore
    val auth by container.neteaseAuthStore.auth.collectAsState()
    val thirdParty by settings.thirdPartyContentEnabled.collectAsState()
    val browse = viewModel<MusicBrowseModel>()
    val tabs = if (thirdParty) listOf(R.string.music_tab_online, R.string.music_tab_local, R.string.music_mine)
        else listOf(R.string.music_tab_local, R.string.music_mine)
    val navigation = com.yuyin.reverb.data.local.NavigationStore.get(context)
    val active = navigation.state.value.activeScene
    val keys = if (thirdParty) listOf("online", "local", "mine") else listOf("local", "mine")
    val pager = rememberPagerState(initialPage = keys.indexOf(navigation.landing(thirdParty)).coerceAtLeast(0)) { tabs.size }
    LaunchedEffect(pager, active, keys) {
        androidx.compose.runtime.snapshotFlow { pager.settledPage }.collect {
            keys.getOrNull(it)?.let { key -> navigation.rememberPage(active, key) }
        }
    }
    // 子页独占标题栏，退回时还原标签、筛选和滚动位置。歌单数据不写入 Bundle。
    val pages = rememberSaveableStateHolder()
    var destination by key(thirdParty, auth?.savedAt) { rememberSaveable { mutableStateOf<MusicScreen?>(null) } }
    val open: (MusicScreen) -> Unit = { destination = it }
    fun close() {
        if (!root) browse.reset()
        onBack()
    }
    BackHandler(enabled = !root) { close() }
    val focus = LocalFocusManager.current
    val localList = rememberLazyListState()
    val shelf = MusicShelf.get(context)
    var files by remember { mutableStateOf(emptyList<String>()) }
    var query by rememberSaveable { mutableStateOf("") }
    var removing by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    suspend fun reload() {
        files = withContext(Dispatchers.IO) { LocalMusic.scan(context) }
    }
    LaunchedEffect(Unit) { reload() }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        scope.launch {
            busy = true
            failed = withContext(Dispatchers.IO) { uris.count { LocalMusic.copy(context, it) } != uris.size }
            reload()
            busy = false
        }
    }
    val title = stringResource(R.string.lib_music)
    val local = remember(files, title) { files.map { LocalMusic.episode(it, title) } }
    val importMusic = { picker.launch(arrayOf("*/*")) }
    val select: (Int) -> Unit = { index ->
        scope.launch {
            if (kotlin.math.abs(index - pager.currentPage) == 1) {
                pager.animateScrollToPage(index, animationSpec = tween(160))
            } else pager.scrollToPage(index)
        }
    }
    LaunchedEffect(pager) { androidx.compose.runtime.snapshotFlow { pager.currentPage }.collect { focus.clearFocus() } }
    LaunchedEffect(thirdParty) {
        if (!thirdParty) {
            browse.reset()
        }
    }
    Column(Modifier.fillMaxSize()) {
        val page = destination
        if (thirdParty && page != null) {
            val back = { destination = null }
            CompositionLocalProvider(LocalNavSettings provides false) {
                if (page is MusicScreen.Login) {
                    BackHandler(onBack = back)
                    NeteaseLogin(container.neteaseSource, back)
                } else if (page is MusicDestination) {
                    DiscoveryPage(page, container.neteaseSource, back)
                }
            }
            return@Column
        }
        pages.SaveableStateProvider("music") {
            MusicHeader(browse, ::close, tabs, pager, select, { open(MusicScreen.Login) }) {
                if (files.isNotEmpty()) TextButton(importMusic, enabled = !busy) {
                    Icon(Icons.Rounded.Add, null, Modifier.size(18.dp))
                    Text(stringResource(R.string.lib_music_add))
                }
            }
            HorizontalPager(pager, Modifier.weight(1f), verticalAlignment = Alignment.Top,
                beyondBoundsPageCount = tabs.lastIndex, key = { tabs[it] }) { index ->
                when (tabs[index]) {
                    R.string.music_tab_online -> OnlineMusicPanel(browse, pager.currentPage == index, open)
                    R.string.music_mine -> MyMusic(local, thirdParty, thirdParty && auth != null, pager.currentPage == index) { open(MusicDestination.Cloud) }
                    else -> Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
                        OnNavReselect(pager.currentPage == index) { localList.scrollToItem(0) }
                        if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
                        if (failed) Text(stringResource(R.string.lib_music_failed), color = MaterialTheme.colorScheme.error)
                        if (files.isEmpty()) {
                            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                                .padding(bottom = LocalGlassBottomPad.current + 28.dp, top = 24.dp),
                                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                                RecordArt(144)
                                Spacer(Modifier.height(24.dp))
                                Text(stringResource(R.string.music_empty), style = MaterialTheme.typography.titleLarge)
                                Text(stringResource(R.string.music_hint), Modifier.widthIn(max = 320.dp).padding(top = 8.dp),
                                    textAlign = TextAlign.Center, style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Button(importMusic, Modifier.padding(top = 24.dp).heightIn(min = 48.dp), colors = actionButtonColors(), enabled = !busy) {
                                    Icon(Icons.Rounded.Add, null, Modifier.size(20.dp))
                                    Spacer(Modifier.width(6.dp))
                                    Text(stringResource(R.string.lib_music_add))
                                }
                                Text("MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV", Modifier.padding(top = 16.dp),
                                    style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                        } else {
                            MusicSearchField(query, {
                                query = it
                                scope.launch { localList.scrollToItem(0) }
                            }, R.string.lib_music_find) { focus.clearFocus() }
                            val visible = remember(local, query) {
                                local.filter { it.id.removePrefix("local-music:").contains(query, true) }
                            }
                            if (visible.isEmpty()) Text(stringResource(R.string.lib_music_empty))
                            MusicRows(visible, localList, remove = { removing = it.id.removePrefix("local-music:") })
                        }
                    }
                }
            }
        }
    }
    if (removing.isNotEmpty()) {
        AlertDialog(onDismissRequest = { removing = "" },
            title = { Text(stringResource(R.string.lib_music_remove)) },
            text = { Text(removing + "\n" + stringResource(R.string.lib_music_confirm)) },
            dismissButton = { TextButton({ removing = "" }) { Text(stringResource(R.string.lib_music_cancel)) } },
            confirmButton = {
                TextButton({
                    val name = removing
                    val dir = LocalMusic.folder(context)
                    if (File(dir, name).delete()) {
                        PlayerController.forgetMusic(name)
                        shelf.remove("local-music:" + name)
                        if (files.none { it != name && LocalMusic.lyrics(it) == LocalMusic.lyrics(name) })
                            File(dir, LocalMusic.lyrics(name)).delete()
                        scope.launch { reload() }
                    } else failed = true
                    removing = ""
                }) { Text(stringResource(R.string.lib_music_remove)) }
            })
    }
}

@Composable
internal fun MusicModeButton() {
    val modes by PlayerController.playModes.collectAsState()
    TextButton({ PlayerController.cyclePlayMode("music") }) {
        Text(stringResource(when (modes["music"] ?: modes[""]) {
            PlayMode.SHUFFLE -> R.string.lib_music_shuffle
            PlayMode.REPEAT_ONE -> R.string.lib_music_repeat
            else -> R.string.lib_music_seq
        }))
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun MusicLyrics(ep: Episode, position: Long, active: Boolean, onShare: (MusicShare) -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as com.yuyin.reverb.ReverbApp).container
    val enabled by container.settingsStore.thirdPartyContentEnabled.collectAsState()
    val allowed = !ep.isOnlineMusic || (enabled && container.settingsStore.privacyAccepted.value)
    var lines by remember(ep.id, allowed) { mutableStateOf<List<Pair<Long, String>>?>(null) }
    var failed by remember(ep.id, allowed) { mutableStateOf(false) }
    var attempt by remember(ep.id) { mutableIntStateOf(0) }
    LaunchedEffect(ep.id, active, allowed, attempt) {
        if (!active || lines != null || failed) return@LaunchedEffect
        try {
            lines = withContext(Dispatchers.IO) {
                val name = ep.id.removePrefix("local-music:")
                val source = when {
                    !allowed -> ""
                    ep.isNeteaseMusic -> container.neteaseSource.lyrics(ep)
                    ep.isOnlineMusic || ep.audioUrl != ep.id || !LocalMusic.audio(name) -> ""
                    else -> {
                        val file = File(LocalMusic.folder(context), LocalMusic.lyrics(name))
                        if (file.isFile) file.readText() else ""
                    }
                }
                LocalMusic.parse(source).filter { it.second.isNotBlank() }
            }
        } catch (cancelled: kotlinx.coroutines.CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            failed = true
        }
    }
    val lyrics = lines
    if (lyrics == null) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            if (failed) TextButton(onClick = { failed = false; attempt++ }) { Text(stringResource(R.string.action_retry)) }
            else CircularProgressIndicator()
        }
        return
    }
    if (lyrics.isEmpty()) {
        Box(Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
            Text(stringResource(if (ep.isOnlineMusic) R.string.music_no_lyrics else R.string.music_lyrics_hint),
                color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        }
        return
    }
    val current = lyrics.indexOfLast { it.first <= position }
    val scroll = rememberLazyListState()
    var selecting by remember(ep.id) { mutableStateOf(false) }
    var selected by remember(ep.id) { mutableStateOf(emptySet<Int>()) }
    var limit by remember(ep.id) { mutableStateOf(false) }
    fun cancel() {
        selecting = false
        selected = emptySet()
        limit = false
    }
    fun toggle(index: Int) {
        selecting = true
        val next = if (index in selected) selected - index else selected + index
        limit = next.size > 6 || next.sumOf { lyrics[it].second.length } > 180
        if (!limit) selected = next
    }
    BackHandler(active && selecting) { cancel() }
    LaunchedEffect(current, active, selecting) {
        if (!active) cancel()
        else if (!selecting) scroll.animateScrollToItem(current.coerceAtLeast(0))
    }
    Column(Modifier.fillMaxSize()) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            if (selecting) {
                TextButton(onClick = { cancel() }) { Text(stringResource(R.string.action_cancel)) }
                Text("${selected.size}/6", modifier = Modifier.weight(1f), textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.labelMedium)
                TextButton(enabled = selected.isNotEmpty(), onClick = {
                    onShare(MusicShare(ep, selected.sorted().map { lyrics[it].second }))
                }) { Text(stringResource(R.string.music_share_lyrics)) }
            } else {
                Spacer(Modifier.weight(1f))
                TextButton(onClick = { selecting = true }) {
                    Icon(Icons.Rounded.FormatQuote, null, Modifier.size(18.dp))
                    Text(stringResource(R.string.music_pick_lyrics))
                }
            }
        }
        if (limit) Text(stringResource(R.string.music_lyrics_limit), color = MaterialTheme.colorScheme.error,
            style = MaterialTheme.typography.labelSmall, modifier = Modifier.align(Alignment.CenterHorizontally))
        BoxWithConstraints(Modifier.fillMaxSize()) {
            LazyColumn(state = scroll, modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(vertical = ((maxHeight - 48.dp) / 2).coerceAtLeast(0.dp))) {
                itemsIndexed(lyrics) { index, line ->
                    val picked = index in selected
                    val highlight = if (selecting) picked else index == current
                    Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(vertical = 2.dp)
                        .semantics { if (selecting) this.selected = picked }
                        .clip(androidx.compose.foundation.shape.RoundedCornerShape(12.dp))
                        .background(if (picked) MaterialTheme.colorScheme.primary.copy(alpha = .12f) else Color.Transparent)
                        .combinedClickable(
                            onLongClickLabel = stringResource(R.string.music_pick_lyrics),
                            onLongClick = { toggle(index) },
                            onClick = {
                                if (selecting) toggle(index)
                                else if (PlayerController.current.value?.id == ep.id) PlayerController.seekTo(line.first)
                            }
                        ).padding(horizontal = 12.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                        if (selecting) Checkbox(checked = picked, onCheckedChange = null)
                        Text(line.second, modifier = Modifier.weight(1f).padding(horizontal = 6.dp),
                            textAlign = TextAlign.Center, style = MaterialTheme.typography.titleMedium,
                            color = when {
                                picked -> MaterialTheme.colorScheme.onSurface
                                highlight -> MaterialTheme.colorScheme.primary
                                else -> MaterialTheme.colorScheme.onSurfaceVariant
                            },
                            fontWeight = if (highlight) FontWeight.Bold else FontWeight.Normal)
                    }
                }
            }
        }
    }
}

@Composable
internal fun RecordArt(size: Int) {
    val colors = MaterialTheme.colorScheme
    Canvas(Modifier.size(size.dp)) {
        val r = this.size.minDimension / 2
        drawCircle(colors.primary.copy(alpha = .08f), r)
        val black = Color(0xff17181d)
        val shine = Color(0xff44464e)
        drawCircle(Brush.sweepGradient(listOf(black, shine, black, black, shine, black, black)), r * .87f)
        for (i in 4..9) drawCircle(Color.White.copy(alpha = .12f), r * (.12f + .075f * i), style = Stroke(1.dp.toPx()))
        drawCircle(colors.primary, r * .35f)
        drawCircle(black, r * .075f)
    }
}

@Composable
internal fun MusicFilters(options: List<String>, selected: String,
                          label: @Composable (String) -> String = { it }, choose: (String) -> Unit) {
    val state = rememberLazyListState()
    val index = options.indexOf(selected)
    LaunchedEffect(index) {
        if (index >= 0) {
            val layout = state.layoutInfo
            val item = layout.visibleItemsInfo.find { it.index == index }
            if (item == null || item.offset < 0 || item.offset + item.size > layout.viewportEndOffset) {
                state.scrollToItem((index - 1).coerceAtLeast(0))
            }
        }
    }
    LazyRow(Modifier.fillMaxWidth().padding(vertical = 6.dp), state = state,
        horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        itemsIndexed(options, key = { _, key -> key }) { _, key ->
            FilterChip(selected == key, { choose(key) },
                { Text(label(key), Modifier.widthIn(max = 180.dp), maxLines = 1, overflow = TextOverflow.Ellipsis) },
                shape = CircleShape, colors = FilterChipDefaults.filterChipColors(
                    selectedContainerColor = MaterialTheme.colorScheme.primary.copy(alpha = .14f),
                    selectedLabelColor = MaterialTheme.colorScheme.primary))
        }
    }
}

@Composable
internal fun MusicIndex(index: Int, active: Boolean, playing: Boolean) {
    val colors = MaterialTheme.colorScheme
    Box(Modifier.width(36.dp), contentAlignment = Alignment.CenterStart) {
        if (active) Icon(if (playing) Icons.Rounded.Equalizer else Icons.Rounded.Pause,
            null, Modifier.size(20.dp), tint = colors.primary)
        else Text((index + 1).toString().padStart(2, '0'), style = MaterialTheme.typography.labelMedium,
            color = colors.onSurfaceVariant)
    }
}

@Composable
internal fun MusicTabs(tabs: List<Int>, selected: Int, progress: () -> Float, select: (Int) -> Unit, action: @Composable () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 12.dp, bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically) {
        val centers = remember(tabs) { mutableStateMapOf<Int, Float>() }
        Row(Modifier.weight(1f).selectableGroup().horizontalScroll(rememberScrollState()).drawBehind {
            val page = progress().coerceIn(0f, tabs.lastIndex.toFloat())
            val index = page.toInt()
            val start = centers[index] ?: return@drawBehind
            val center = start + ((centers[index + 1] ?: start) - start) * (page - index)
            val y = size.height - 7.dp.toPx()
            drawLine(colors.primary, Offset(center - 11.dp.toPx(), y), Offset(center + 11.dp.toPx(), y),
                3.dp.toPx(), StrokeCap.Round)
        },
            horizontalArrangement = Arrangement.spacedBy(18.dp)) {
            for (tab in tabs.indices) {
                val active = selected == tab
                Column(Modifier.onPlaced { centers[tab] = it.positionInParent().x + it.size.width / 2f }
                    .selectable(active, role = Role.Tab) { select(tab) }.heightIn(min = 48.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                    Text(stringResource(tabs[tab]),
                        style = MaterialTheme.typography.titleMedium, maxLines = 1,
                        color = if (active) colors.primary else colors.onSurfaceVariant)
                    Spacer(Modifier.height(10.dp).width(26.dp))
                }
            }
        }
        action()
    }
}
