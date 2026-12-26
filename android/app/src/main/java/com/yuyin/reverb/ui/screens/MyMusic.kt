package com.yuyin.reverb.ui.screens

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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.MusicShelf
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.LocalGlassBottomPad

@Composable
internal fun MyMusic(local: List<Episode>, allowOnline: Boolean) {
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
        MusicFilters(options, tab, label = {
            when (it) {
                "*" -> stringResource(R.string.music_favorites)
                "queue" -> stringResource(R.string.music_queue)
                "history" -> stringResource(R.string.music_history)
                else -> it.removePrefix("list/")
            }
        }) { chosen = it }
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
        } else key(tab) { MusicRows(songs, rememberLazyListState(), source = true) }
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
internal fun MusicRows(songs: List<Episode>, scroll: LazyListState, source: Boolean = false, remove: ((Episode) -> Unit)? = null) {
    val current by PlayerController.current.collectAsState()
    val playing by PlayerController.isPlaying.collectAsState()
    val shelf = MusicShelf.get(LocalContext.current)
    val data by shelf.items.collectAsState()
    var adding by remember { mutableStateOf<Episode?>(null) }
    var draft by remember { mutableStateOf("") }
    val colors = MaterialTheme.colorScheme
    LazyColumn(Modifier.fillMaxWidth(), state = scroll,
        contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 24.dp)) {
        itemsIndexed(songs, key = { _, song -> song.id }) { index, ep ->
            val active = current?.id == ep.id
            Row(verticalAlignment = Alignment.CenterVertically) {
                Row(Modifier.weight(1f).clickable { PlayerController.playOrToggle(ep, songs, "music") }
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
                Box {
                    var menu by remember { mutableStateOf(false) }
                    IconButton({ menu = true }) { Icon(Icons.Rounded.MoreVert, stringResource(R.string.lib_music_list)) }
                    DropdownMenu(menu, { menu = false }) {
                        DropdownMenuItem({ Text(stringResource(R.string.lib_music_new)) }, { adding = ep; draft = ""; menu = false })
                        data.names.forEach { key ->
                            DropdownMenuItem({ Text((if (ep.id in data.lists[key].orEmpty()) "✓ " else "") + key) },
                                { shelf.toggle(ep, key); menu = false })
                        }
                        if (remove != null) DropdownMenuItem({ Text(stringResource(R.string.lib_music_remove)) },
                            { remove(ep); menu = false })
                    }
                }
            }
        }
    }
    adding?.let { ep ->
        val name = draft.trim()
        AlertDialog(onDismissRequest = { adding = null }, title = { Text(stringResource(R.string.lib_music_new)) },
            text = { OutlinedTextField(draft, { draft = it.take(80) }, singleLine = true) },
            confirmButton = {
                TextButton({ shelf.toggle(ep, name); adding = null }, enabled = name.isNotEmpty() && name != "*" && name !in data.lists) {
                    Text(stringResource(R.string.lib_music_done))
                }
            }, dismissButton = { TextButton({ adding = null }) { Text(stringResource(R.string.lib_music_cancel)) } })
    }
}
