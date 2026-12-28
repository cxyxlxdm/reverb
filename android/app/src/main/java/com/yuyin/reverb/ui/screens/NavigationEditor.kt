package com.yuyin.reverb.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.local.*
import com.yuyin.reverb.ui.components.GlassTabSpec
import kotlin.math.roundToInt

@Composable internal fun navTab(id: String): GlassTabSpec {
    if (id.startsWith("playlist:")) {
        val shelf by MusicShelf.get(LocalContext.current).items.collectAsState()
        return GlassTabSpec(shelf.title(id) ?: stringResource(R.string.mod_playlist), Icons.Rounded.LibraryMusic)
    }
    if (id.startsWith("channel:")) {
        val subs by (LocalContext.current.applicationContext as ReverbApp).container.subscriptionStore.subscriptions.collectAsState()
        val name = remember(subs, id) { subs.firstOrNull { Destinations.channel(it.id) == id }?.title }
        return GlassTabSpec(name ?: stringResource(R.string.mod_channel), Icons.Rounded.Podcasts)
    }
    val (key, icon) = when (id) {
        "inbox" -> R.string.nav_feed to Icons.Rounded.RssFeed
        "library" -> R.string.nav_library to Icons.Rounded.LibraryMusic
        "music" -> R.string.lib_music to Icons.Rounded.MusicNote
        "subscriptions" -> R.string.lib_subscriptions to Icons.Rounded.CollectionsBookmark
        "history" -> R.string.lib_history to Icons.Rounded.History
        "downloads" -> R.string.lib_downloads to Icons.Rounded.Download
        "queue" -> R.string.lib_queue to Icons.Rounded.PlaylistPlay
        "notes" -> R.string.lib_notes to Icons.Rounded.EditNote
        "bilibili" -> R.string.lib_bilibili to Icons.Rounded.SmartDisplay
        "radio" -> R.string.nav_radio to Icons.Rounded.Radio
        else -> R.string.nav_discover to Icons.Rounded.Explore
    }
    return GlassTabSpec(stringResource(key), icon)
}

@Composable internal fun navBarState(): Pair<NavScene, List<String>> {
    val context = LocalContext.current
    val settings = (context.applicationContext as ReverbApp).container.settingsStore
    val config by NavigationStore.get(context).state.collectAsState()
    val radio by settings.radioEnabled.collectAsState()
    val online by settings.thirdPartyContentEnabled.collectAsState()
    val disabled = if (radio) config.disabled else config.disabled + "radio"
    return config.scene.repair(disabled, online) to (Destinations.all - disabled)
}

@Composable internal fun NavigationPreferences(onBack: () -> Unit, open: (String) -> Unit) {
    val store = NavigationStore.get(LocalContext.current)
    val value by store.state.collectAsState()
    val recovery by store.recovery.collectAsState()
    var editor by remember { mutableStateOf(false) }
    var menu by remember { mutableStateOf(false) }
    var reset by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val (scene, choices) = navBarState()
    val labels = listOf(R.string.mod_daily, R.string.mod_commute, R.string.mod_sleep)
    Column {
        Row {
            Destinations.scenes.forEachIndexed { index, key ->
                FilterChip(selected = key == value.activeScene, onClick = {
                    if (value.activeScene == key || store.commit(value.copy(activeScene = key))) onBack()
                    else failed = true
                }, label = { Text(stringResource(labels[index])) }, modifier = Modifier.weight(1f).padding(horizontal = 3.dp))
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            TextButton({ editor = true }, Modifier.weight(1f)) {
                Icon(Icons.Rounded.Tune, null)
                Text(stringResource(R.string.mod_edit))
            }
            Box {
                TextButton({ menu = true }) { Text(stringResource(R.string.mod_all)) }
                DropdownMenu(menu, { menu = false }) {
                    for (id in choices) {
                        val tab = navTab(id)
                        DropdownMenuItem(text = { Text(tab.label) }, onClick = { menu = false; open(id) })
                    }
                    DropdownMenuItem(text = { Text(stringResource(R.string.mod_reset)) }, onClick = { menu = false; reset = true })
                }
            }
        }
        if (recovery) {
            Text(stringResource(R.string.mod_recover))
            TextButton({ store.reload() }) { Text(stringResource(R.string.mod_reload)) }
        }
        if (failed) Text(stringResource(R.string.mod_fail))
    }
    if (reset) AlertDialog(onDismissRequest = { reset = false }, title = { Text(stringResource(R.string.mod_reset)) },
        confirmButton = { TextButton({ failed = !store.commit(value, reset = true); reset = false }) { Text(stringResource(R.string.mod_reset)) } },
        dismissButton = { TextButton({ reset = false }) { Text(stringResource(R.string.mod_cancel)) } })
    if (editor) androidx.compose.ui.window.Dialog(onDismissRequest = {}, properties =
        androidx.compose.ui.window.DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false, dismissOnBackPress = false)) {
        Surface(Modifier.fillMaxSize()) { LayoutEditor(store, scene, choices) { editor = false } }
    }
}

@Composable internal fun ReplaceDestination(scene: NavScene, close: () -> Unit, replace: (String) -> Unit) {
    AlertDialog(onDismissRequest = close, title = { Text(stringResource(R.string.mod_replace)) },
        text = { Column(Modifier.verticalScroll(rememberScrollState())) {
            scene.items.forEach { id ->
                TextButton({ replace(id) }, Modifier.fillMaxWidth()) {
                    if (id == scene.home) Icon(Icons.Rounded.Home, stringResource(R.string.mod_home))
                    Text(navTab(id).label)
                }
            }
        } }, confirmButton = { TextButton(close) { Text(stringResource(R.string.mod_cancel)) } })
}

@OptIn(ExperimentalLayoutApi::class)
@Composable private fun LayoutEditor(store: NavigationStore, current: NavScene, choices: List<String>, dismiss: () -> Unit) {
    val original = remember { current }
    val base = remember { store.state.value }
    var draft by remember { mutableStateOf(original) }
    val history = remember { mutableStateListOf<NavScene>() }
    var replace by remember { mutableStateOf<String?>(null) }
    var discard by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    var insertion by remember { mutableIntStateOf(-1) }
    val online by (LocalContext.current.applicationContext as ReverbApp).container.settingsStore.thirdPartyContentEnabled.collectAsState()
    fun change(next: NavScene) { if (next != draft) { history.add(draft); draft = next } }
    fun leave() { if (draft != original) discard = true else dismiss() }
    BackHandler { leave() }
    Column(Modifier.fillMaxSize().safeDrawingPadding().padding(horizontal = 12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            TextButton(::leave) { Text(stringResource(R.string.mod_cancel)) }
            Text(stringResource(R.string.mod_edit), Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
            Button({ if (store.commit(base.editing(draft))) dismiss() else failed = true }) {
                Text(stringResource(if (failed) R.string.mod_retry else R.string.mod_save))
            }
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (failed) Text(stringResource(if (base.revision != store.state.value.revision) R.string.mod_conflict else R.string.mod_fail))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.mod_home) + " · " + navTab(draft.home).label, Modifier.weight(1f).semantics { liveRegion = LiveRegionMode.Polite }, maxLines = 2)
                TextButton({ draft = history.removeAt(history.lastIndex) }, enabled = history.isNotEmpty()) { Text(stringResource(R.string.mod_undo)) }
            }
            FlowRow {
                listOf(R.string.mod_musicfirst, R.string.mod_podfirst, R.string.mod_minimal, R.string.mod_classic).forEachIndexed { i, label ->
                    TextButton({ change(NavScene(Destinations.templates[i].filter { it in choices }, musicLanding = if (i == 0) "mine" else "last")) }) {
                        Text(stringResource(label))
                    }
                }
            }
            Row(Modifier.clip(RoundedCornerShape(24.dp)).background(MaterialTheme.colorScheme.surfaceContainer)) {
                draft.items.forEach { id ->
                    val tab = navTab(id)
                    val home = draft.home == id
                    Column(Modifier.weight(1f).clip(RoundedCornerShape(24.dp))
                        .background(if (home) MaterialTheme.colorScheme.primaryContainer else androidx.compose.ui.graphics.Color.Transparent)
                        .clickable { change(draft.copy(home = id)) }.padding(vertical = 10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Icon(tab.icon, null)
                        Text(tab.label, maxLines = 2, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.labelSmall)
                    }
                }
            }
            draft.items.forEachIndexed { n, id -> key(id) {
                val home = draft.home == id
                val description = stringResource(R.string.mod_drag)
                Row(Modifier.fillMaxWidth().background(if (n == insertion) MaterialTheme.colorScheme.primaryContainer else androidx.compose.ui.graphics.Color.Transparent),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.DragHandle, description, Modifier.size(48.dp).pointerInput(n, draft) {
                        var dy = 0f
                        detectDragGesturesAfterLongPress(onDragStart = { dy = 0f; insertion = n },
                            onDragCancel = { insertion = -1 },
                            onDragEnd = { change(draft.move(id, insertion)); insertion = -1 }) { event, offset ->
                            event.consume()
                            dy += offset.y
                            insertion = (n + (dy / 56.dp.toPx()).roundToInt()).coerceIn(draft.items.indices)
                        }
                    }.padding(12.dp))
                    Text(navTab(id).label, Modifier.weight(1f).semantics { stateDescription = "${n + 1} / ${draft.items.size}" },
                        maxLines = 2, overflow = TextOverflow.Ellipsis)
                    IconButton({ change(draft.copy(home = id)) }, Modifier.semantics { selected = home }) {
                        Icon(Icons.Rounded.Home, stringResource(R.string.mod_sethome), tint = if (home) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline)
                    }
                    IconButton({ change(draft.move(id, n-1)) }, enabled = n > 0) { Icon(Icons.Rounded.KeyboardArrowUp, stringResource(R.string.mod_up)) }
                    IconButton({ change(draft.move(id, n+1)) }, enabled = n < draft.items.lastIndex) { Icon(Icons.Rounded.KeyboardArrowDown, stringResource(R.string.mod_down)) }
                    IconButton({ change(draft.remove(id)) }, enabled = draft.items.size > 1) { Icon(Icons.Rounded.RemoveCircleOutline, stringResource(R.string.mod_remove)) }
                }
            } }
            if ("music" in choices) {
                Text(stringResource(R.string.mod_landing), style = MaterialTheme.typography.titleSmall)
                FlowRow {
                    Destinations.landing.forEachIndexed { n, id ->
                        if (id != "online" || online) FilterChip(id == draft.musicLanding, { change(draft.copy(musicLanding = id)) },
                            label = { Text(stringResource(listOf(R.string.mod_last,R.string.mod_online,R.string.mod_local,R.string.mod_mine)[n])) })
                    }
                }
            }
            Text(stringResource(R.string.mod_add), style = MaterialTheme.typography.titleSmall)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                (choices - draft.items.toSet()).forEach { id ->
                    val tab = navTab(id)
                    AssistChip({ if (draft.items.size == 5) replace = id else change(draft.add(id)) },
                        label = { Text(tab.label) }, leadingIcon = { Icon(Icons.Rounded.Add, null) })
                }
            }
        }
    }
    replace?.let { item -> ReplaceDestination(draft, { replace = null }) { change(draft.add(item, it)); replace = null } }
    if (discard) AlertDialog(onDismissRequest = { discard = false }, title = { Text(stringResource(R.string.mod_discard)) },
        confirmButton = { TextButton(dismiss) { Text(stringResource(R.string.mod_discard)) } },
        dismissButton = { TextButton({ discard = false }) { Text(stringResource(R.string.mod_keep)) } })
}

internal val LocalNavSettings = staticCompositionLocalOf { false }

@Composable internal fun ModuleSwitch(title: String, id: String, hint: String? = null) {
    val context = LocalContext.current
    val settings = (context.applicationContext as ReverbApp).container.settingsStore
    val store = NavigationStore.get(context)
    val config by store.state.collectAsState()
    val radio by settings.radioEnabled.collectAsState()
    val current by com.yuyin.reverb.playback.PlayerController.current.collectAsState()
    val enabled = if (id == "radio") radio else id !in config.disabled
    var confirm by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    fun apply(on: Boolean) {
        confirm = false
        failed = !store.commit(config.switched(id, on))
        if (failed) return
        if (id == "radio") settings.setRadioEnabled(on)
        val player = com.yuyin.reverb.playback.PlayerController
        if (!on && player.current.value?.let { player.module(it) } == id) player.close()
    }
    SettingSwitch(title, hint, enabled) { if (it) apply(true) else confirm = true }
    if (confirm || failed) {
        val affected = config.scenes.values.filter { it.items.any { key -> Destinations.module(key) == id } }
        AlertDialog(onDismissRequest = { confirm = false; failed = false },
            title = { Text(if (failed) stringResource(R.string.mod_fail) else title) },
            text = {
                Column {
                    if (confirm) {
                        Text(stringResource(R.string.mod_impact) + " " + affected.size)
                        if (affected.any { it.items.all { key -> Destinations.module(key) == id } }) Text(stringResource(R.string.mod_fallback))
                        if (current?.let { com.yuyin.reverb.playback.PlayerController.module(it) } == id) Text(stringResource(R.string.mod_audio))
                    }
                }
            },
            confirmButton = { TextButton({ apply(if (failed) !enabled else false) }) {
                Text(stringResource(if (failed) R.string.mod_retry else R.string.mod_stop))
            } },
            dismissButton = { TextButton({ confirm = false; failed = false }) { Text(stringResource(R.string.mod_cancel)) } })
    }
}
