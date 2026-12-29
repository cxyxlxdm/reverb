package com.yuyin.reverb.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.platform.LocalDensity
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

@OptIn(ExperimentalMaterial3Api::class)
@Composable internal fun NavigationPreferences(onBack: () -> Unit, open: (String) -> Unit, edit: () -> Unit) {
    val store = NavigationStore.get(LocalContext.current)
    val value by store.state.collectAsState()
    val recovery by store.recovery.collectAsState()
    var menu by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val (_, choices) = navBarState()
    val labels = listOf(R.string.mod_daily, R.string.mod_commute, R.string.mod_sleep)
    var pending by remember { mutableStateOf<NavigationLayout?>(null) }
    val colors = MaterialTheme.colorScheme
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(colors.surface)) {
        Row(Modifier.padding(12.dp).clip(RoundedCornerShape(14.dp))
            .background(colors.onSurface.copy(alpha = .055f)).padding(3.dp)) {
            Destinations.scenes.forEachIndexed { index, key ->
                val active = key == value.activeScene
                Box(Modifier.weight(1f).heightIn(min = 48.dp).clip(RoundedCornerShape(11.dp))
                    .background(if (active) colors.primary.copy(alpha = .16f) else androidx.compose.ui.graphics.Color.Transparent)
                    .semantics { selected = active }
                    .clickable { if (!active) pending = value.copy(activeScene = key) }.padding(vertical = 8.dp),
                    contentAlignment = Alignment.Center) {
                    Text(stringResource(labels[index]), textAlign = TextAlign.Center,
                        style = MaterialTheme.typography.labelLarge,
                        color = if (active) colors.primary else colors.onSurfaceVariant)
                }
            }
        }
        NavigationLink(Icons.Rounded.Tune, R.string.mod_edit, edit)
        HorizontalDivider(Modifier.padding(start = 57.dp, end = 16.dp), color = colors.onSurface.copy(alpha = .10f))
        NavigationLink(Icons.Rounded.GridView, R.string.mod_quick) { menu = true }
        if (menu) ModalBottomSheet(onDismissRequest = { menu = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(stringResource(R.string.mod_quick), style = MaterialTheme.typography.titleLarge)
                Text(stringResource(R.string.mod_quick_hint), style = MaterialTheme.typography.bodyMedium,
                    color = colors.onSurfaceVariant)
                val columns = if (LocalDensity.current.fontScale > 1.25f) 2 else 3
                choices.chunked(columns).forEach { group ->
                    Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        group.forEach { id ->
                            val tab = navTab(id)
                            Surface(onClick = { menu = false; open(id) }, modifier = Modifier.weight(1f).fillMaxHeight(),
                                color = colors.primary.copy(alpha = .07f), shape = RoundedCornerShape(16.dp)) {
                                Column(Modifier.heightIn(min = 80.dp).padding(8.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterVertically)) {
                                    Icon(tab.icon, null, tint = colors.primary)
                                    Text(tab.label, textAlign = TextAlign.Center, style = MaterialTheme.typography.labelLarge)
                                }
                            }
                        }
                        repeat(columns - group.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
                Spacer(Modifier.height(16.dp))
            }
        }
        if (recovery) {
            Text(stringResource(R.string.mod_recover))
            TextButton({ store.reload() }) { Text(stringResource(R.string.mod_reload)) }
        }
        if (failed) Text(stringResource(R.string.mod_fail))
    }
    pending?.let { proposed ->
        val index = Destinations.scenes.indexOf(proposed.activeScene)
        val target = proposed.scene.repair(Destinations.all.toSet() - choices).home
        AlertDialog(onDismissRequest = { pending = null },
            title = { Text(stringResource(R.string.mod_switch)) },
            text = {
                val from = stringResource(labels[Destinations.scenes.indexOf(value.activeScene)])
                val to = stringResource(labels[index])
                Text("$from  →  $to\n" + stringResource(R.string.mod_home) + " · " + navTab(target).label)
            },
            confirmButton = { TextButton({
                pending = null
                if (store.commit(proposed)) onBack() else failed = true
            }) { Text(stringResource(R.string.mod_applyscene)) } },
            dismissButton = { TextButton({ pending = null }) { Text(stringResource(R.string.mod_cancel)) } })
    }
}

@Composable private fun NavigationLink(icon: ImageVector, label: Int, select: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Row(Modifier.fillMaxWidth().clickable(onClick = select).heightIn(min = 56.dp).padding(horizontal = 15.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Icon(icon, null, Modifier.size(32.dp).background(colors.primary.copy(alpha = .10f), RoundedCornerShape(10.dp))
            .padding(6.dp), tint = colors.primary)
        Text(stringResource(label), Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
        Icon(Icons.Rounded.KeyboardArrowRight, null, tint = colors.onSurfaceVariant)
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

// 只保存入口 ID 和小量编辑历史，避免将频道、歌单实体写进 Activity 状态。
private fun NavScene.snapshot() = arrayListOf(home, musicLanding).apply { addAll(items) }
private fun restoredScene(fields: List<String>) = NavScene(fields.drop(2), fields[0], fields[1])
private val sceneSaver = listSaver<NavScene, String>({ it.snapshot() }, ::restoredScene)
private val historySaver = listSaver<androidx.compose.runtime.snapshots.SnapshotStateList<NavScene>, ArrayList<String>>(
    save = { entries -> entries.map { it.snapshot() } },
    restore = { entries -> entries.map(::restoredScene).toMutableStateList() }
)

@OptIn(ExperimentalLayoutApi::class)
@Composable internal fun LayoutEditor(dismiss: () -> Unit) {
    val store = NavigationStore.get(LocalContext.current)
    val (current, choices) = navBarState()
    var reset by remember { mutableStateOf(false) }
    val latest by store.state.collectAsState()
    var base by rememberSaveable(stateSaver = androidx.compose.runtime.saveable.Saver<NavigationLayout, String>(
        save = { it.encode() }, restore = { NavigationLayout.decode(it) }
    )) { mutableStateOf(latest) }
    var original by rememberSaveable(stateSaver = sceneSaver) { mutableStateOf(current) }
    var draft by rememberSaveable(stateSaver = sceneSaver) { mutableStateOf(original) }
    val history = rememberSaveable(saver = historySaver) { mutableStateListOf<NavScene>() }
    val conflict = base.revision != latest.revision
    var replace by remember { mutableStateOf<String?>(null) }
    var discard by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    var presets by remember { mutableStateOf(false) }
    var landing by remember { mutableStateOf(false) }
    var insertion by remember { mutableIntStateOf(-1) }
    val online by (LocalContext.current.applicationContext as ReverbApp).container.settingsStore.thirdPartyContentEnabled.collectAsState()
    fun change(next: NavScene) {
        if (next == draft) return
        if (history.size >= 30) history.removeAt(0)
        history.add(draft)
        draft = next
    }
    fun leave() { if (draft != original) discard = true else dismiss() }
    BackHandler { leave() }
    val colors = MaterialTheme.colorScheme
    val title = MaterialTheme.typography.titleMedium
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    val captions = listOf(R.string.mod_daily, R.string.mod_commute, R.string.mod_sleep)
    val active = stringResource(captions[Destinations.scenes.indexOf(base.activeScene)])
    Column(Modifier.fillMaxSize().background(colors.background).safeDrawingPadding().padding(horizontal = 16.dp)) {
        Row(Modifier.fillMaxWidth().heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(::leave) { Icon(Icons.Rounded.Close, stringResource(R.string.mod_cancel)) }
            Text(stringResource(R.string.mod_edit), Modifier.weight(1f), textAlign = TextAlign.Center, style = title)
            IconButton({ draft = history.removeAt(history.lastIndex) }, enabled = history.isNotEmpty()) {
                Icon(Icons.Rounded.Undo, stringResource(R.string.mod_undo))
            }
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (conflict) {
                Text(stringResource(R.string.mod_conflict))
                TextButton(onClick = {
                    base = latest
                    original = current
                    draft = current
                    history.clear()
                    failed = false
                }) { Text(stringResource(R.string.mod_reload)) }
            } else if (failed) Text(stringResource(R.string.mod_fail))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(active + "  ·  " + draft.items.size + " / 5", Modifier.weight(1f), color = colors.onSurfaceVariant,
                    style = MaterialTheme.typography.labelLarge)
                Box {
                    TextButton({ presets = true }) {
                        Text(stringResource(R.string.mod_presets))
                        Icon(Icons.Rounded.KeyboardArrowDown, null)
                    }
                    DropdownMenu(presets, { presets = false }) {
                        listOf(R.string.mod_musicfirst, R.string.mod_podfirst, R.string.mod_minimal, R.string.mod_classic).forEachIndexed { i, label ->
                            DropdownMenuItem(text = { Text(stringResource(label)) }, enabled = i != 0 || "music" in choices, onClick = {
                                change(NavScene(Destinations.templates[i].filter { it in choices }, musicLanding = if (i == 0) "mine" else "last"))
                                presets = false
                            })
                        }
                    }
                }
            }
            Row(Modifier.clip(RoundedCornerShape(24.dp)).background(colors.onSurface.copy(alpha = .055f))) {
                draft.items.forEach { id ->
                    val tab = navTab(id)
                    val home = draft.home == id
                    Column(Modifier.weight(1f).clip(RoundedCornerShape(24.dp))
                        .background(if (home) colors.primary.copy(alpha = .15f) else androidx.compose.ui.graphics.Color.Transparent)
                        .clickable { change(draft.copy(home = id)) }.padding(vertical = 10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Icon(tab.icon, null, tint = if (home) colors.primary else colors.onSurfaceVariant)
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
                        Icon(if (home) Icons.Rounded.Home else Icons.Outlined.Home, stringResource(R.string.mod_sethome), tint = if (home) colors.primary else colors.onSurfaceVariant)
                    }
                    Box {
                        var more by remember { mutableStateOf(false) }
                        IconButton({ more = true }) { Icon(Icons.Rounded.MoreHoriz, stringResource(R.string.mod_more), tint = colors.onSurfaceVariant) }
                        DropdownMenu(more, { more = false }) {
                            DropdownMenuItem(text = { Text(stringResource(R.string.mod_up)) }, enabled = n > 0,
                                onClick = { more = false; change(draft.move(id, n - 1)) })
                            DropdownMenuItem(text = { Text(stringResource(R.string.mod_down)) }, enabled = n < draft.items.lastIndex,
                                onClick = { more = false; change(draft.move(id, n + 1)) })
                            DropdownMenuItem(text = { Text(stringResource(R.string.mod_remove), color = if (draft.items.size > 1) colors.error else colors.outline) },
                                enabled = draft.items.size > 1, onClick = { more = false; change(draft.remove(id)) })
                        }
                    }
                }
            } }
            if ("music" in draft.items) {
                val names = listOf(R.string.mod_last, R.string.mod_online, R.string.mod_local, R.string.mod_mine)
                HorizontalDivider(color = colors.onSurface.copy(alpha = .10f))
                Box {
                    Row(Modifier.fillMaxWidth().clickable { landing = true }.heightIn(min = 48.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Text(stringResource(R.string.mod_landing), Modifier.weight(1f))
                        Text(stringResource(names[Destinations.landing.indexOf(draft.musicLanding).coerceAtLeast(0)]), color = colors.primary)
                        Icon(Icons.Rounded.KeyboardArrowDown, null, tint = colors.primary)
                    }
                    DropdownMenu(landing, { landing = false }) {
                        Destinations.landing.forEachIndexed { n, id ->
                            if (id != "online" || online) DropdownMenuItem(text = { Text(stringResource(names[n])) },
                                onClick = { landing = false; change(draft.copy(musicLanding = id)) })
                        }
                    }
                }
            }
            val available = choices - draft.items.toSet()
            if (available.isNotEmpty()) {
                Text(stringResource(R.string.mod_add), Modifier.padding(top = 8.dp, bottom = 4.dp),
                    style = title, fontWeight = FontWeight.SemiBold)
                val options = available.map { it to navTab(it) }
                val style = MaterialTheme.typography.bodyMedium
                val longest = options.maxOf { measurer.measure(it.second.label, style, softWrap = false).size.width }
                BoxWithConstraints(Modifier.fillMaxWidth()) {
                    // 每格预留两侧内边距、两个图标和两段间隔，整组保持等宽。
                    val cell = with(density) { longest.toDp() } + 24.dp + 20.dp + 18.dp + 16.dp
                    val columns = if (cell * 2 + 10.dp <= maxWidth) 2 else 1
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        options.chunked(columns).forEach { row ->
                            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                row.forEach { (id, tab) ->
                                    Row(Modifier.weight(1f).fillMaxHeight().heightIn(min = 52.dp).clip(RoundedCornerShape(14.dp))
                                        .background(colors.onSurface.copy(alpha = .055f)).clickable {
                                            if (draft.items.size == 5) replace = id else change(draft.add(id))
                                        }.padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                        Icon(tab.icon, null, Modifier.size(20.dp), tint = colors.primary)
                                        Text(tab.label, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
                                        Icon(Icons.Rounded.Add, null, Modifier.size(18.dp), tint = colors.onSurfaceVariant)
                                    }
                                }
                                if (row.size < columns) Spacer(Modifier.weight(1f))
                            }
                        }
                    }
                }
            }
            TextButton({ reset = true }, Modifier.align(Alignment.CenterHorizontally)) {
                Text(stringResource(R.string.mod_reset), color = colors.onSurfaceVariant)
            }
        }
        HorizontalDivider(color = colors.onSurface.copy(alpha = .10f))
        val summary = stringResource(R.string.mod_home) + " · " + navTab(draft.home).label
        val save = stringResource(if (failed) R.string.mod_retry else R.string.mod_save)
        // 先按自然宽度排版，窄屏将保存按钮移到下一行，保留完整启动页名称。
        FlowRow(Modifier.fillMaxWidth().padding(vertical = 10.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(summary, Modifier.align(Alignment.CenterVertically).padding(end = 8.dp)
                .semantics { liveRegion = LiveRegionMode.Polite }, color = colors.onSurfaceVariant)
            Button({ if (store.commit(base.editing(draft))) dismiss() else failed = true },
                Modifier.heightIn(min = 48.dp), enabled = !conflict) { Text(save) }
        }
    }
    replace?.let { item -> ReplaceDestination(draft, { replace = null }) { change(draft.add(item, it)); replace = null } }
    if (reset) AlertDialog(onDismissRequest = { reset = false }, title = { Text(stringResource(R.string.mod_reset)) },
        text = { Text(stringResource(R.string.mod_reset_hint)) },
        confirmButton = { TextButton({
            reset = false
            if (store.commit(base, reset = true)) dismiss() else failed = true
        }) { Text(stringResource(R.string.mod_reset), color = colors.error) } },
        dismissButton = { TextButton({ reset = false }) { Text(stringResource(R.string.mod_cancel)) } })
    if (discard) AlertDialog(onDismissRequest = { discard = false }, title = { Text(stringResource(R.string.mod_discard)) },
        confirmButton = { TextButton(dismiss) { Text(stringResource(R.string.mod_discard)) } },
        dismissButton = { TextButton({ discard = false }) { Text(stringResource(R.string.mod_keep)) } })
}

// 无重放。只在固定入口当前可见的列表上消费，切回缓存页不会再次回顶。
internal val LocalNavReselect = staticCompositionLocalOf<kotlinx.coroutines.flow.SharedFlow<Unit>?> { null }

@Composable
internal fun OnNavReselect(active: Boolean = true, scroll: suspend () -> Unit) {
    val events = LocalNavReselect.current ?: return
    val latest by rememberUpdatedState(scroll)
    LaunchedEffect(events, active) {
        if (active) events.collect { latest() }
    }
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
