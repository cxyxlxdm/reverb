package com.yuyin.reverb.ui.screens

import android.content.Context
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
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
    var online by remember { mutableStateOf<String?>(null) }
    if (thirdParty) online?.let { OnlineMusicDialog(it) { online = null } }
    val prefs = remember { context.getSharedPreferences("music_lists", Context.MODE_PRIVATE) }
    var tags by remember { mutableStateOf<Map<String, Set<String>>>(emptyMap()) }
    var filter by remember { mutableStateOf("") }
    var query by remember { mutableStateOf("") }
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
    Column(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
        TopBar(title, onBack) {
            TextButton({ picker.launch(arrayOf("*/*")) }, enabled = !busy) { Text(stringResource(R.string.lib_music_add)) }
        }
        if (thirdParty && tags.isNotEmpty()) OutlinedButton({ online = "华语" }, Modifier.fillMaxWidth()) {
            Icon(Icons.Rounded.Public, null)
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.online_music_title))
        }
        if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
        if (failed) Text(stringResource(R.string.lib_music_failed), color = MaterialTheme.colorScheme.error)
        if (tags.isEmpty()) {
            Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom = LocalGlassBottomPad.current + 16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Surface(onClick = { picker.launch(arrayOf("*/*")) }, enabled = !busy,
                    color = MaterialTheme.colorScheme.primaryContainer,
                    shape = MaterialTheme.shapes.extraLarge, modifier = Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Icon(Icons.Rounded.LibraryMusic, null, Modifier.size(36.dp))
                        Text(stringResource(R.string.lib_music_add), style = MaterialTheme.typography.titleLarge)
                        Text(stringResource(R.string.lib_music_hint), style = MaterialTheme.typography.bodyMedium)
                        Text("MP3  ·  M4A  ·  AAC  ·  FLAC  ·  WAV", style = MaterialTheme.typography.labelMedium)
                    }
                }
                if (thirdParty) {
                    Row(Modifier.fillMaxWidth().clickable { online = "华语" }, verticalAlignment = Alignment.CenterVertically) {
                        Text(stringResource(R.string.online_music_title), Modifier.weight(1f), style = MaterialTheme.typography.titleLarge)
                        Icon(Icons.Rounded.Public, null)
                    }
                    Text(stringResource(R.string.online_music_info), style = MaterialTheme.typography.bodyMedium)
                    val icons = listOf(Icons.Rounded.Mic, Icons.Rounded.Spa, Icons.Rounded.Piano,
                        Icons.Rounded.Headphones, Icons.Rounded.GraphicEq, Icons.Rounded.MusicNote)
                    val colors = MaterialTheme.colorScheme
                    val backgrounds = listOf(colors.secondaryContainer, colors.tertiaryContainer, colors.surfaceVariant)
                    val foregrounds = listOf(colors.onSecondaryContainer, colors.onTertiaryContainer, colors.onSurfaceVariant)
                    val genres = listOf("华语", "国风", "Jazz", "Indie", "R&B", "Rock")
                    for (row in 0..2) {
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            for (index in row*2..row*2+1) {
                                Surface(onClick = { online = genres[index] }, shape = MaterialTheme.shapes.large,
                                    color = backgrounds[index % 3], contentColor = foregrounds[index % 3],
                                    modifier = Modifier.weight(1f)) {
                                    Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                        Icon(icons[index], null)
                                        Text(genres[index], style = MaterialTheme.typography.titleMedium)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        else {
            OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth(), singleLine = true,
                placeholder = { Text(stringResource(R.string.lib_music_find)) })
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                for (key in listOf("", "*") + lists) {
                    FilterChip(filter == key, { filter = key }, { Text(when (key) {
                        "" -> stringResource(R.string.lib_music_all)
                        "*" -> stringResource(R.string.lib_music_liked)
                        else -> key
                    }) })
                }
            }
            if (visible.isEmpty()) Text(stringResource(R.string.lib_music_empty))
            LazyColumn(contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 24.dp)) {
                itemsIndexed(visible, key = { _, name -> name }) { index, name ->
                    val ep = LocalMusic.episode(name, title)
                    val member = tags.getValue(name)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f).clickable {
                            PlayerController.playQueue(visible.map { LocalMusic.episode(it, title) }, index, "music")
                        }.padding(vertical = 12.dp)) {
                            Text(ep.title, maxLines = 1)
                            Text(ep.podcastTitle, style = MaterialTheme.typography.bodySmall)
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
    Column(Modifier.fillMaxSize().padding(horizontal = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        TopBar(stringResource(R.string.lib_music), onBack)
        Spacer(Modifier.weight(1f))
        Icon(Icons.Rounded.MusicNote, null, Modifier.size(76.dp), tint = MaterialTheme.colorScheme.primary)
        Text(ep.title, style = MaterialTheme.typography.headlineSmall, maxLines = 2)
        Text(ep.podcastTitle)
        if (ep.isOnlineMusic) {
            val error by player.playbackError.collectAsState()
            if (error?.episodeId == ep.id) {
                TextButton({ player.retryNow() }) { Text(stringResource(R.string.online_music_error)) }
            } else {
                Text(if (ep.isNeteaseMusic) stringResource(R.string.online_music_net) else "Audius",
                    color = MaterialTheme.colorScheme.primary)
            }
        }
        Text(lines.lastOrNull { it.first <= position }?.second.orEmpty(), Modifier.padding(vertical = 24.dp), maxLines = 3)
        Slider(position.toFloat(), { player.seekTo(it.toLong()) }, valueRange = 0f..duration.coerceAtLeast(1).toFloat())
        Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            IconButton({ player.previous() }) { Icon(Icons.Rounded.SkipPrevious, stringResource(R.string.a11y_prev)) }
            IconButton({ player.togglePlayPause() }) { Icon(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, stringResource(if (playing) R.string.a11y_pause else R.string.a11y_play)) }
            IconButton({ player.next() }) { Icon(Icons.Rounded.SkipNext, stringResource(R.string.a11y_next)) }
        }
        TextButton({ player.cyclePlayMode("music") }) {
            Text(stringResource(when (modes["music"] ?: modes[""]) {
                PlayMode.SHUFFLE -> R.string.lib_music_shuffle
                PlayMode.REPEAT_ONE -> R.string.lib_music_repeat
                else -> R.string.lib_music_seq
            }))
        }
        Spacer(Modifier.weight(1f))
    }
}
