package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.rememberLazyListState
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
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.local.*
import com.yuyin.reverb.data.model.Episode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable internal fun NavigationPin(id: String, rename: ((String) -> Boolean)? = null) {
    val context = LocalContext.current
    val store = NavigationStore.get(context)
    val config by store.state.collectAsState()
    val scene = navBarState().first
    val pinned = id in scene.items
    var baseline by remember(id) { mutableStateOf(config) }
    var menu by remember { mutableStateOf(false) }
    var action by remember { mutableStateOf("") }
    var name by remember { mutableStateOf("") }
    val title = navTab(id).label
    val label = stringResource(if (pinned) R.string.mod_pinned else R.string.mod_pin)
    fun save(next: NavScene, prompt: Boolean = false) {
        val ready = !id.startsWith("playlist:") || MusicShelf.get(context).persistIDs()
        if (ready && store.commit(baseline.editing(next))) {
            baseline = store.state.value
            action = if (prompt && next.home != id) "home" else ""
        } else action = "fail"
    }
    Box {
        IconButton({ baseline = config; menu = true }) {
            Icon(if (pinned) Icons.Rounded.PushPin else Icons.Rounded.MoreHoriz, label)
        }
        DropdownMenu(menu, { menu = false }) {
            DropdownMenuItem(text = { Text(label) }, enabled = !pinned || scene.items.size > 1, onClick = {
                menu = false
                when {
                    pinned -> action = "remove"
                    scene.items.size == 5 -> action = "replace"
                    else -> save(scene.add(id), true)
                }
            })
            if (pinned && scene.home != id) DropdownMenuItem(text = { Text(stringResource(R.string.mod_sethome)) },
                onClick = { menu = false; action = "home" })
            if (rename != null) DropdownMenuItem(text = { Text(stringResource(R.string.mod_rename)) },
                onClick = { menu = false; name = title; action = "rename" })
        }
    }
    if (action == "replace") ReplaceDestination(scene, { action = "" }) { save(scene.add(id, it), true) }
    else if (action.isNotEmpty()) {
        val message = stringResource(when (action) {
            "remove" -> R.string.mod_remove
            "home" -> R.string.mod_sethome
            "rename" -> R.string.mod_rename
            else -> R.string.mod_fail
        })
        AlertDialog(onDismissRequest = { action = "" }, title = { Text(message) }, text = {
            if (action == "rename") OutlinedTextField(name, { if (it.length <= 80) name = it }, singleLine = true)
            else Text(title)
        }, confirmButton = {
            if (action != "fail") TextButton({
                when (action) {
                    "remove" -> save(scene.remove(id))
                    "home" -> save(scene.copy(home = id))
                    "rename" -> if (rename?.invoke(name.trim()) == true) action = "" else action = "fail"
                }
            }, enabled = action != "rename" || name.isNotBlank() && name.trim() != "*" && name.trim() != title) { Text(message) }
        }, dismissButton = { TextButton({ action = "" }) { Text(stringResource(R.string.mod_cancel)) } })
    }
}

@Composable internal fun PinnedPage(id: String, openSettings: () -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    var retry by remember { mutableIntStateOf(0) }
    if (id.startsWith("channel:")) {
        val subs by container.subscriptionStore.subscriptions.collectAsState()
        val channel = remember(subs, id, retry) { subs.firstOrNull { Destinations.channel(it.id) == id } }
        if (channel != null) {
            PodcastDetailScreen(channel, openSettings)
            return
        }
    }
    val shelf = MusicShelf.get(context)
    val data by shelf.items.collectAsState()
    val name = data.title(id)
    val online by container.settingsStore.thirdPartyContentEnabled.collectAsState()
    val title = stringResource(R.string.lib_music)
    val local by produceState<Map<String, Episode>?>(null, id, name, retry) {
        if (name != null) value = withContext(Dispatchers.IO) {
            LocalMusic.scan(context).map { LocalMusic.episode(it, title) }.associateBy { it.id }
        }
    }
    val ids = data.lists[name].orEmpty()
    val songs = remember(ids, local, data.online, online) {
        ids.mapNotNull { local?.get(it) ?: data.online[it]?.takeIf { online } }
    }
    Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
        TopBar(name ?: navTab(id).label, openSettings) { if (name != null) NavigationPin(id) { shelf.rename(name, it) } }
        if (name != null && local == null) CircularProgressIndicator()
        else if (name == null || songs.size != ids.size) {
            Text(stringResource(R.string.mod_unavailable))
            TextButton({
                if (name == null && id.startsWith("playlist:")) shelf.retry(id)
                retry++
            }) { Text(stringResource(R.string.mod_retry)) }
        }
        if (songs.isNotEmpty()) Box(Modifier.padding(horizontal = 20.dp)) {
            MusicRows(songs, rememberLazyListState(), source = true)
        }
    }
}
