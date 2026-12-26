package com.yuyin.reverb.ui.screens

import android.content.Context
import androidx.activity.compose.BackHandler
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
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
fun MusicLibrary(onBack: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val settings = (context.applicationContext as com.yuyin.reverb.ReverbApp).container.settingsStore
    val thirdParty by settings.thirdPartyContentEnabled.collectAsState()
    val browse = viewModel<MusicBrowseModel>()
    var online by rememberSaveable { mutableStateOf(false) }
    fun close() {
        browse.reset()
        onBack()
    }
    BackHandler { close() }
    val focus = LocalFocusManager.current
    val localList = rememberLazyListState()
    val prefs = remember { context.getSharedPreferences("music_lists", Context.MODE_PRIVATE) }
    var tags by remember { mutableStateOf<Map<String, Set<String>>>(emptyMap()) }
    var filter by rememberSaveable { mutableStateOf("") }
    var query by rememberSaveable { mutableStateOf("") }
    var menu by remember { mutableStateOf("") }
    var adding by remember { mutableStateOf("") }
    var removing by remember { mutableStateOf("") }
    var draft by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    suspend fun reload() {
        tags = withContext(Dispatchers.IO) {
            LocalMusic.scan(context).associateWith { prefs.getStringSet(it, null).orEmpty() }
        }
        if (filter != "*" && tags.values.none { filter in it }) filter = ""
    }
    fun toggle(name: String, key: String) {
        val old = tags[name].orEmpty()
        val updated = if (key in old) old - key else old + key
        prefs.edit().putStringSet(name, updated).apply()
        tags = tags + (name to updated)
        if (filter != "*" && tags.values.none { filter in it }) filter = ""
        menu = ""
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
    val lists = remember(tags) { tags.values.flatten().distinct().sorted() - "*" }
    val visible = remember(tags, query, filter) {
        tags.keys.filter { (filter.isEmpty() || filter in tags.getValue(it)) && it.contains(query, true) }
    }
    val showOnline = online && thirdParty
    val importMusic = { picker.launch(arrayOf("*/*")) }
    LaunchedEffect(thirdParty) {
        if (!thirdParty) {
            online = false
            browse.reset()
        }
    }
    Column(Modifier.fillMaxSize()) {
        if (!showOnline) {
            TopBar(title, ::close) {
                if (tags.isNotEmpty()) TextButton(importMusic, enabled = !busy) {
                    Icon(Icons.Rounded.Add, null, Modifier.size(18.dp))
                    Text(stringResource(R.string.lib_music_add))
                }
            }
        }
        if (thirdParty) {
            OnlineMusicPanel(browse, showOnline, ::close) {
                focus.clearFocus()
                online = it
            }
        }
        if (!showOnline) Column(Modifier.padding(horizontal = 20.dp)) {
            if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
            if (failed) Text(stringResource(R.string.lib_music_failed), color = MaterialTheme.colorScheme.error)
            if (tags.isEmpty()) {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                    .padding(bottom = LocalGlassBottomPad.current + 28.dp, top = 24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                    RecordArt(144)
                    Spacer(Modifier.height(24.dp))
                    Text(stringResource(R.string.music_empty), style = MaterialTheme.typography.titleLarge)
                    Text(stringResource(R.string.music_hint), Modifier.widthIn(max = 320.dp).padding(top = 8.dp),
                        textAlign = TextAlign.Center, style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Button(importMusic, Modifier.padding(top = 24.dp).heightIn(min = 48.dp), enabled = !busy) {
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
                MusicFilters(listOf("", "*") + lists, filter, label = { key ->
                    when (key) {
                        "" -> stringResource(R.string.lib_music_all)
                        "*" -> stringResource(R.string.lib_music_liked)
                        else -> key
                    }
                }) {
                    filter = it
                    scope.launch { localList.scrollToItem(0) }
                }
                if (visible.isEmpty()) Text(stringResource(R.string.lib_music_empty))
                val current by PlayerController.current.collectAsState()
                val playing by PlayerController.isPlaying.collectAsState()
                LazyColumn(state = localList, contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 24.dp)) {
                    itemsIndexed(visible, key = { _, name -> name }) { index, name ->
                        val ep = LocalMusic.episode(name, title)
                        val member = tags.getValue(name)
                        val active = current?.id == ep.id
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Row(Modifier.weight(1f).clickable {
                                if (active) PlayerController.togglePlayPause() else PlayerController.playQueue(visible.map { LocalMusic.episode(it, title) }, index, "music")
                            }.padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                                MusicIndex(index, active, playing)
                                Column {
                                    Text(ep.title, maxLines = 1, overflow = TextOverflow.Ellipsis,
                                        color = if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface)
                                    Text(ep.podcastTitle, style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                            IconButton({ toggle(name, "*") }) {
                                Icon(if ("*" in member) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                                    stringResource(R.string.lib_music_liked))
                            }
                            Box {
                                IconButton({ menu = name }) { Icon(Icons.Rounded.MoreVert, stringResource(R.string.lib_music_list)) }
                                DropdownMenu(menu == name, { menu = "" }) {
                                    DropdownMenuItem({ Text(stringResource(R.string.lib_music_new)) }, { adding = name; draft = ""; menu = "" })
                                    lists.forEach { key ->
                                        DropdownMenuItem({ Text(if (key in member) "✓ " + key else key) }, { toggle(name, key) })
                                    }
                                    DropdownMenuItem({ Text(stringResource(R.string.lib_music_remove)) }, { removing = name; menu = "" })
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    if (adding.isNotEmpty() || removing.isNotEmpty()) {
        val create = adding.isNotEmpty()
        val key = draft.trim()
        fun dismiss() { adding = ""; removing = "" }
        AlertDialog(onDismissRequest = { dismiss() }, title = {
            Text(stringResource(if (create) R.string.lib_music_new else R.string.lib_music_remove))
        }, text = {
            if (create) OutlinedTextField(draft, { draft = it.take(80) }, singleLine = true)
            else Text(removing + "\n" + stringResource(R.string.lib_music_confirm))
        }, dismissButton = { TextButton({ dismiss() }) { Text(stringResource(R.string.lib_music_cancel)) } },
            confirmButton = {
                TextButton({
                    if (create) toggle(adding, key)
                    else {
                        val name = removing
                        val dir = LocalMusic.folder(context)
                        if (File(dir, name).delete()) {
                            PlayerController.forgetMusic(name)
                            prefs.edit().remove(name).apply()
                            if (tags.keys.none { it != name && LocalMusic.lyrics(it) == LocalMusic.lyrics(name) })
                                File(dir, LocalMusic.lyrics(name)).delete()
                            scope.launch { reload() }
                        } else failed = true
                    }
                    dismiss()
                }, enabled = !create || (key.isNotEmpty() && key != "*" && key !in lists)) {
                    Text(stringResource(if (create) R.string.lib_music_done else R.string.lib_music_remove))
                }
            })
    }
}

@Composable
fun MusicNowPlaying(ep: Episode, onBack: () -> Unit) {
    val player = PlayerController
    val playing by player.isPlaying.collectAsState()
    val position by player.position.collectAsState()
    val duration by player.duration.collectAsState()
    val modes by player.playModes.collectAsState()
    val context = LocalContext.current
    var lines by remember(ep.id) { mutableStateOf(emptyList<Pair<Long,String>>()) }
    LaunchedEffect(ep.id) {
        lines = withContext(Dispatchers.IO) {
            if (ep.isOnlineMusic) return@withContext emptyList<Pair<Long, String>>()
            val file = File(LocalMusic.folder(context), LocalMusic.lyrics(ep.id.removePrefix("local-music:")))
            runCatching { LocalMusic.parse(file.readText()) }.getOrDefault(emptyList())
        }
    }
    Column(Modifier.fillMaxSize()) {
        TopBar(stringResource(R.string.lib_music), onBack)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 24.dp, vertical = 12.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            if (ep.artworkUrl.isNotBlank()) com.yuyin.reverb.ui.components.Artwork(ep.artworkUrl, 172, 20)
            else RecordArt(172)
            Spacer(Modifier.height(20.dp))
            Text(ep.title, style = MaterialTheme.typography.headlineSmall, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(ep.podcastTitle, maxLines = 1, color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (ep.isOnlineMusic) {
                val error by player.playbackError.collectAsState()
                if (error?.episodeId == ep.id) {
                    TextButton({ player.retryNow() }) { Text(stringResource(R.string.online_music_error)) }
                } else {
                    Text(if (ep.isNeteaseMusic) stringResource(R.string.online_music_net) else "Audius",
                        color = MaterialTheme.colorScheme.primary)
                }
            }
            if (lines.isNotEmpty()) Text(lines.lastOrNull { it.first <= position }?.second.orEmpty(), Modifier.padding(vertical = 24.dp), maxLines = 3)
            Spacer(Modifier.height(12.dp))
            Slider(position.coerceIn(0, duration.coerceAtLeast(1)).toFloat(), { player.seekTo(it.toLong()) }, valueRange = 0f..duration.coerceAtLeast(1).toFloat())
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                for (time in listOf(position, duration)) Text("%d:%02d".format(time.coerceAtLeast(0)/60000, time.coerceAtLeast(0)/1000%60),
                    style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Row(Modifier.padding(vertical = 10.dp), horizontalArrangement = Arrangement.spacedBy(24.dp),
                verticalAlignment = Alignment.CenterVertically) {
                IconButton({ player.previous() }) { Icon(Icons.Rounded.SkipPrevious, stringResource(R.string.a11y_prev)) }
                FilledIconButton({ player.togglePlayPause() }, Modifier.size(60.dp)) { Icon(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, stringResource(if (playing) R.string.a11y_pause else R.string.a11y_play)) }
                IconButton({ player.next() }) { Icon(Icons.Rounded.SkipNext, stringResource(R.string.a11y_next)) }
            }
            TextButton({ player.cyclePlayMode("music") }) {
                Text(stringResource(when (modes["music"] ?: modes[""]) {
                    PlayMode.SHUFFLE -> R.string.lib_music_shuffle
                    PlayMode.REPEAT_ONE -> R.string.lib_music_repeat
                    else -> R.string.lib_music_seq
                }))
            }
        }
    }
}

@Composable
private fun RecordArt(size: Int) {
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
internal fun MusicTabs(online: Boolean, select: (Boolean) -> Unit, action: @Composable () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 12.dp, bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Row(Modifier.weight(1f).selectableGroup().horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            for (tab in listOf(false, true)) {
                val active = online == tab
                Column(Modifier.selectable(active, role = Role.Tab) { select(tab) }.heightIn(min = 48.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                    Text(stringResource(if (tab) R.string.online_music_title else R.string.music_local),
                        style = MaterialTheme.typography.titleMedium, maxLines = 1,
                        color = if (active) colors.primary else colors.onSurfaceVariant)
                    Spacer(Modifier.padding(top = 7.dp).size(26.dp, 3.dp)
                        .background(if (active) colors.primary else androidx.compose.ui.graphics.Color.Transparent, CircleShape))
                }
            }
        }
        action()
    }
}
