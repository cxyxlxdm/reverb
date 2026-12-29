package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.ui.theme.actionButtonColors
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.selection.toggleable
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.MusicShelf
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.LocalGlassBottomPad

@Composable
internal fun MyMusic(local: List<Episode>, allowOnline: Boolean, connected: Boolean, active: Boolean, openCloud: () -> Unit) {
    val shelf = MusicShelf.get(LocalContext.current)
    val data by shelf.items.collectAsState()
    val queue by PlayerController.musicQueue.collectAsState()
    val tracks = remember(local, data.online, allowOnline) {
        local.associateBy { it.id } + if (allowOnline) data.online else emptyMap()
    }
    var chosen by rememberSaveable { mutableStateOf("*") }
    var clear by remember { mutableStateOf(false) }
    val options = listOf("*", "queue", "history") + data.names.map { "list/$it" }
    val tab = chosen.takeIf { it in options } ?: "*"
    LaunchedEffect(tab) { if (chosen != tab) chosen = tab }
    val songs = remember(data, tracks, queue, tab, allowOnline) {
        when (tab) {
            "queue" -> queue.filter { allowOnline || !it.isOnlineMusic }
            "history" -> data.recent.mapNotNull(tracks::get)
            else -> data.lists[tab.removePrefix("list/")].orEmpty().mapNotNull(tracks::get)
        }
    }
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        if (connected) {
            Surface(onClick = openCloud, color = MaterialTheme.colorScheme.primary.copy(alpha = .08f),
                shape = MaterialTheme.shapes.medium, modifier = Modifier.padding(bottom = 10.dp)) {
                Row(Modifier.fillMaxWidth().heightIn(min = 54.dp).padding(horizontal = 14.dp),
                    horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.LibraryMusic, null, tint = MaterialTheme.colorScheme.primary)
                    Text(stringResource(R.string.mod_cloudlink), Modifier.weight(1f))
                    Icon(Icons.Rounded.ChevronRight, null)
                }
            }
        }
        MusicFilters(options, tab, label = {
            when (it) {
                "*" -> stringResource(R.string.music_favorites)
                "queue" -> stringResource(R.string.music_queue)
                "history" -> stringResource(R.string.music_history)
                else -> it.removePrefix("list/")
            }
        }) { chosen = it }
        if (tab.startsWith("list/")) {
            val list = tab.removePrefix("list/")
            data.listIDs[list]?.let { uuid ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(list, Modifier.weight(1f), maxLines = 1)
                    NavigationPin("playlist:" + uuid) { name ->
                        shelf.rename(list, name).also { if (it) chosen = "list/" + name }
                    }
                }
            }
        }
        if (tab == "history" && data.recent.isNotEmpty()) {
            TextButton({ clear = true }, Modifier.align(Alignment.End)) { Text(stringResource(R.string.action_clear_confirm)) }
        }
        if (songs.isEmpty()) {
            val message = when (tab) {
                "*" -> R.string.music_no_favorites
                "history" -> R.string.music_no_history
                "queue" -> R.string.music_no_queue
                else -> R.string.lib_music_empty
            }
            Text(stringResource(message), Modifier.padding(top = 24.dp).align(Alignment.CenterHorizontally),
                color = MaterialTheme.colorScheme.onSurfaceVariant)
        } else key(tab) {
            val state = rememberLazyListState()
            OnNavReselect(active) { state.scrollToItem(0) }
            MusicRows(songs, state, source = true)
        }
    }
    if (clear) AlertDialog(onDismissRequest = { clear = false }, title = { Text(stringResource(R.string.music_clear)) },
        confirmButton = { TextButton({ shelf.clearHistory(); clear = false }) { Text(stringResource(R.string.action_clear_confirm)) } },
        dismissButton = { TextButton({ clear = false }) { Text(stringResource(R.string.lib_music_cancel)) } })
}

@Composable
internal fun MusicQueuePage(onBack: () -> Unit) {
    val songs by PlayerController.musicQueue.collectAsState()
    val current by PlayerController.current.collectAsState()
    Column(Modifier.fillMaxSize()) {
        TopBar(stringResource(R.string.music_queue), onBack)
        Column(Modifier.padding(horizontal = 20.dp)) {
            MusicRows(songs, rememberLazyListState(songs.indexOfFirst { it.id == current?.id }.coerceAtLeast(0)), source = true)
        }
    }
}

@Composable
internal fun MusicHeart(ep: Episode) {
    val shelf = MusicShelf.get(LocalContext.current)
    val data by shelf.items.collectAsState()
    val liked = ep.id in data.favorites
    IconButton({ shelf.toggle(ep) }) {
        Icon(if (liked) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
            stringResource(if (liked) R.string.music_unlike else R.string.music_favorites),
            tint = if (liked) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
internal fun MusicRows(songs: List<Episode>, scroll: LazyListState?, source: Boolean = false, remove: ((Episode) -> Unit)? = null) {
    val current by PlayerController.current.collectAsState()
    val playing by PlayerController.isPlaying.collectAsState()
    var adding by remember { mutableStateOf<Episode?>(null) }
    val colors = MaterialTheme.colorScheme
    val row: @Composable (Int, Episode) -> Unit = { index, ep ->
        val active = current?.id == ep.id
        Row(verticalAlignment = Alignment.CenterVertically) {
            val status = if (active) stringResource(if (playing) R.string.queue_now else R.string.live_paused) else null
            // selected 会让无障碍服务把当前行当成已选选项，移除再次点击的动作。
            Row(Modifier.weight(1f).clickable(role = Role.Button) { PlayerController.playOrToggle(ep, songs, "music") }
                .semantics { if (status != null) stateDescription = status }
                .padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                MusicIndex(index, active, playing)
                Column(Modifier.weight(1f)) {
                    Text(ep.title, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        color = if (active) colors.primary else colors.onSurface)
                    val provider = when {
                        !source -> ""
                        ep.isNeteaseMusic -> stringResource(R.string.online_music_net)
                        ep.isOnlineMusic -> "Audius"
                        else -> stringResource(R.string.music_tab_local)
                    }
                    val time = if (ep.durationSec <= 0) "" else "%d:%02d".format(ep.durationSec / 60, ep.durationSec % 60)
                    Text(listOf(provider, ep.podcastTitle, time).filter(String::isNotBlank).joinToString(" · "),
                        color = colors.onSurfaceVariant, style = MaterialTheme.typography.bodySmall,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
            MusicHeart(ep)
            IconButton({ adding = ep }) {
                Icon(Icons.Rounded.MoreVert, stringResource(if (ep.artists.isEmpty()) R.string.music_add_playlist else R.string.mod_artist_options))
            }
        }
    }
    if (scroll == null) {
        Column { songs.forEachIndexed { index, song -> key(song.id) { row(index, song) } } }
    } else {
        LazyColumn(Modifier.fillMaxWidth(), state = scroll,
            contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 24.dp)) {
            itemsIndexed(songs, key = { _, song -> song.id }) { index, song -> row(index, song) }
        }
    }
    adding?.let { ep -> PlaylistSheet(ep, { adding = null }, remove) }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlaylistSheet(ep: Episode, close: () -> Unit, remove: ((Episode) -> Unit)?) {
    val shelf = MusicShelf.get(LocalContext.current)
    val data = remember(ep.id) { shelf.items.value }
    val names = remember(data) { data.names }
    val original = remember(data) { names.filter { ep.id in data.lists[it].orEmpty() }.toSet() }
    var chosen by remember { mutableStateOf(original) }
    var creating by remember { mutableStateOf(names.isEmpty() && ep.artists.isEmpty()) }
    var draft by remember { mutableStateOf("") }
    val focus = remember { FocusRequester() }
    val name = draft.trim()
    val duplicate = name in names
    val colors = MaterialTheme.colorScheme
    ModalBottomSheet(onDismissRequest = close, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(Modifier.fillMaxWidth().imePadding().padding(horizontal = 20.dp).padding(bottom = 16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(if (ep.artists.isEmpty()) R.string.music_add_playlist else R.string.mod_artist_options), Modifier.weight(1f),
                    style = MaterialTheme.typography.titleLarge)
                IconButton(close) { Icon(Icons.Rounded.Close, stringResource(R.string.lib_music_cancel)) }
            }
            Text(ep.title, color = colors.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
            LazyColumn(Modifier.fillMaxWidth().weight(1f, fill = false)) {
                if (ep.artists.isNotEmpty()) item {
                    val shelfState by shelf.items.collectAsState()
                    for (artist in ep.artists) {
                        val following = shelfState.artists.any { it.id == artist.id }
                        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Text(artist.name, Modifier.weight(1f), maxLines = 2, overflow = TextOverflow.Ellipsis)
                            TextButton({ shelf.follow(artist) }) {
                                Text(stringResource(if (following) R.string.mod_unfollow_artist else R.string.mod_follow_artist))
                            }
                        }
                    }
                    Text(stringResource(R.string.mod_artist_hint), style = MaterialTheme.typography.bodySmall,
                        color = colors.onSurfaceVariant)
                    HorizontalDivider(Modifier.padding(vertical = 8.dp))
                }
                item {
                    if (creating) {
                        OutlinedTextField(draft, { draft = it.take(80) },
                            Modifier.padding(vertical = 10.dp).fillMaxWidth().focusRequester(focus),
                            label = { Text(stringResource(R.string.lib_music_new)) }, singleLine = true,
                            isError = duplicate || name == "*",
                            trailingIcon = {
                                if (names.isNotEmpty() || ep.artists.isNotEmpty()) IconButton({ creating = false; draft = "" }) {
                                    Icon(Icons.Rounded.Close, stringResource(R.string.lib_music_cancel))
                                }
                            })
                        if (duplicate) Text(stringResource(R.string.music_existing_playlist), color = colors.error)
                        LaunchedEffect(Unit) { if (names.isNotEmpty() || ep.artists.isNotEmpty()) focus.requestFocus() }
                    } else TextButton({ creating = true }, Modifier.fillMaxWidth().heightIn(min = 52.dp)) {
                        Icon(Icons.Rounded.Add, null)
                        Spacer(Modifier.width(8.dp))
                        Text(stringResource(R.string.lib_music_new), Modifier.weight(1f))
                    }
                }
                items(names, key = { it }) { key ->
                    val checked = key in chosen
                    Row(Modifier.fillMaxWidth().toggleable(checked, role = Role.Checkbox) {
                        chosen = if (it) chosen + key else chosen - key
                        if (name == key) { draft = ""; creating = false }
                    }.heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.LibraryMusic, null, tint = colors.onSurfaceVariant)
                        Text(key, Modifier.padding(horizontal = 12.dp).weight(1f), maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text(data.lists[key].orEmpty().size.toString(), color = colors.onSurfaceVariant)
                        Checkbox(checked, null, Modifier.padding(start = 14.dp, end = 8.dp))
                    }
                }
                if (remove != null) item {
                    TextButton({ close(); remove(ep) }) {
                        Text(stringResource(R.string.lib_music_remove), color = colors.error)
                    }
                }
            }
            Button({
                if (name.isNotEmpty() || chosen != original) shelf.assign(ep, if (name.isEmpty()) chosen else chosen + name)
                close()
            }, Modifier.fillMaxWidth().heightIn(min = 48.dp),
                colors = actionButtonColors(), enabled = !duplicate && name != "*" && (name.isNotEmpty() || chosen != original || !creating && ep.artists.isNotEmpty())) {
                Text(stringResource(R.string.lib_music_done))
            }
        }
    }
}
