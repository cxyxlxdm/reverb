package com.yuyin.reverb.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yuyin.reverb.R
import com.yuyin.reverb.ui.screens.Preference.*
import com.yuyin.reverb.util.Bytes
import com.yuyin.reverb.util.Logger
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
internal fun SettingsPanel(
    page: Preference,
    onBack: () -> Unit,
    navigate: (Preference) -> Unit,
    speed: Float,
    skipBack: Int,
    skipForward: Int,
    selectSpeed: (Float) -> Unit,
    selectSkip: (Boolean) -> Unit,
    storage: StorageSummary?,
    openDestination: (String) -> Unit,
    editNavigation: () -> Unit,
    row: @Composable (Preference) -> Unit
) {
    val states = rememberSaveableStateHolder()
    BackHandler(enabled = page != HOME, onBack = onBack)
    Column(Modifier.fillMaxSize().imePadding()) {
        TopBar(stringResource(page.title), onBack) {
            if (page == HOME) IconButton(onClick = { navigate(FIND) }) {
                Icon(Icons.Rounded.Search, stringResource(R.string.pref_find))
            }
        }
        states.SaveableStateProvider(page.name) {
            if (page == FILES) {
                row(CLEAR_FILES)
                Box(Modifier.weight(1f)) { DownloadsSection(0.dp) }
                return@SaveableStateProvider
            }
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                    .padding(start = 16.dp, end = 16.dp, bottom = 32.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                @Composable fun group(label: Int?, vararg items: Preference) {
                    SettingsGroup(label, items.filter { it.available }, row)
                }
                when (page) {
                    HOME -> {
                        NavigationPreferences(onBack, openDestination, editNavigation)
                        group(R.string.pref_listen, PLAYER, TEXT, NOTIFY)
                        group(R.string.pref_preferences, APPEARANCE, CONTENT)
                        group(R.string.pref_data, STORAGE, BACKUP, LAN)
                        group(R.string.pref_support, LOG, ABOUT)
                    }
                    FIND -> SettingsSearch(row)
                    PLAYER -> {
                        PlaybackControls(speed, skipBack, skipForward, selectSpeed, selectSkip)
                        group(R.string.pref_output, CAST)
                        group(R.string.pref_related, TEXT)
                    }
                    APPEARANCE -> {
                        group(null, THEME, COLOR, FONT, LANGUAGE)
                        group(R.string.pref_player_appearance, SPECTRUM)
                    }
                    CONTENT -> {
                        group(R.string.pref_podcast, THIRD_PARTY, REGION, MIX)
                        group(R.string.mod_modules, MUSIC_MODULE, RADIO, BILI_MODULE)
                    }
                    TEXT -> {
                        group(null, TRANSCRIBE, SPEECH_LANGUAGE, MODELS)
                        group(null, ORIGINAL, HIGHLIGHT)
                    }
                    MODELS -> {
                        group(null, ASR)
                        group(null, EN_ZH, ZH_EN)
                    }
                    STORAGE -> {
                        StorageCard(storage)
                        group(R.string.lib_downloads, WIFI, FILES)
                        group(R.string.pref_space, CACHE, MODELS)
                        Hint(R.string.pref_safety)
                        group(null, HISTORY)
                    }
                    BACKUP -> {
                        group(null, MOVE, EXCHANGE)
                        group(null, LAN)
                    }
                    MOVE -> {
                        Hint(R.string.pref_move_tip)
                        group(null, EXPORT, RESTORE)
                    }
                    EXCHANGE -> {
                        Hint(R.string.pref_opml_tip)
                        group(null, EXPORT_OPML, IMPORT_OPML)
                    }
                    LAN -> {
                        group(null, ENABLE_LAN, PAIR)
                        Hint(R.string.pref_lan_tip)
                    }
                    LOG -> group(null, PREVIEW, CLEAR_LOG)
                    PREVIEW -> {
                        group(null, SHARE, MAIL, SAVE)
                        LogPreview()
                    }
                    ABOUT -> {
                        group(R.string.guide_help, GUIDE)
                        group(null, ABOUT_INFO, PRIVACY, LICENSES, VERSION, UPDATE)
                    }
                    else -> error("Not a settings page: $page")
                }
            }
        }
    }
}

@Composable
private fun SettingsSearch(row: @Composable (Preference) -> Unit) {
    val context = LocalContext.current
    var query by rememberSaveable { mutableStateOf("") }
    val focus = remember { FocusRequester() }
    OutlinedTextField(
        value = query, onValueChange = { query = it }, singleLine = true,
        placeholder = { Text(stringResource(R.string.pref_hint)) },
        leadingIcon = { Icon(Icons.Rounded.Search, null) },
        trailingIcon = {
            if (query.isNotEmpty()) IconButton(onClick = { query = "" }) {
                Icon(Icons.Rounded.Close, stringResource(R.string.action_clear))
            }
        },
        shape = RoundedCornerShape(18.dp),
        modifier = Modifier.fillMaxWidth().focusRequester(focus)
    )
    LaunchedEffect(Unit) { focus.requestFocus() }
    val results = findPreferences(query, context::getString)
    if (query.isBlank()) SettingsGroup(R.string.pref_related, listOf(PLAYER, MODELS, CACHE, BACKUP), row)
    else if (results.isEmpty()) Hint(R.string.pref_no_result)
    else SettingsGroup(null, results, row)
}

@Composable
private fun LogPreview() {
    val lines by produceState<List<String>?>(null) {
        value = withContext(Dispatchers.IO) {
            Logger.allText().lineSequence().filter(String::isNotBlank).toList().asReversed()
        }
    }
    val data = lines ?: return
    if (data.isEmpty()) Hint(R.string.pref_no_log)
    else androidx.compose.foundation.lazy.LazyColumn(
        Modifier.fillMaxWidth().height(330.dp).background(MaterialTheme.colorScheme.surface, cardShape),
        contentPadding = PaddingValues(14.dp)
    ) {
        items(data.size) { Text(data[it], style = MaterialTheme.typography.bodySmall) }
    }
}

private val cardShape = RoundedCornerShape(18.dp)

@Composable
private fun Hint(text: Int) {
    Text(stringResource(text), Modifier.padding(horizontal = 12.dp),
        style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
private fun SettingsGroup(title: Int?, items: List<Preference>, row: @Composable (Preference) -> Unit) {
    if (items.isEmpty()) return
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        if (title != null) Text(
            stringResource(title), Modifier.padding(start = 10.dp), color = MaterialTheme.colorScheme.primary,
            style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold
        )
        Column(Modifier.fillMaxWidth().clip(cardShape).background(MaterialTheme.colorScheme.surface)) {
            items.forEachIndexed { index, item ->
                if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 15.dp),
                    color = MaterialTheme.colorScheme.outline.copy(alpha = .5f))
                key(item) { row(item) }
            }
        }
    }
}

@Composable
internal fun PreferenceLink(
    item: Preference, icon: ImageVector, summary: String? = null,
    toggle: Boolean? = null, onClick: () -> Unit
) {
    val scheme = MaterialTheme.colorScheme
    val action = if (toggle == null) Modifier.clickable(role = Role.Button, onClick = onClick)
        else Modifier.toggleable(toggle, role = Role.Switch) { onClick() }
    Row(Modifier.fillMaxWidth().then(action).heightIn(min = 54.dp).padding(horizontal = 14.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(32.dp).background(scheme.primary.copy(alpha = .10f), RoundedCornerShape(10.dp))
            .padding(6.dp), tint = scheme.primary)
        val title = stringResource(item.title)
        val stacked = LocalDensity.current.fontScale > 1.1f || title.length + summary.orEmpty().length > 19
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.bodyLarge)
            if (summary != null && stacked)
                Text(summary, style = MaterialTheme.typography.bodySmall, color = scheme.onSurfaceVariant)
        }
        if (toggle != null) Switch(toggle, onCheckedChange = null)
        else {
            if (summary != null && !stacked)
                Text(summary, style = MaterialTheme.typography.bodySmall, color = scheme.onSurfaceVariant)
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(18.dp), tint = scheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun PlaybackControls(
    current: Float, back: Int, forward: Int, selectSpeed: (Float) -> Unit, selectSkip: (Boolean) -> Unit
) {
    val colors = MaterialTheme.colorScheme
    Column(Modifier.fillMaxWidth().clip(cardShape).background(colors.surface)) {
        val tint = colors.primary.copy(alpha = .08f).compositeOver(colors.surface)
        Box(Modifier.fillMaxWidth().clipToBounds().background(tint)) {
            Box(Modifier.matchParentSize()
                .landscape(true, colors.surface.luminance() < .5f)
                .background(Brush.horizontalGradient(0f to tint, .34f to tint, 1f to tint.copy(alpha = 0f))))
            Column(Modifier.padding(16.dp)) {
                Text(stringResource(R.string.set_default_speed), style = MaterialTheme.typography.bodyMedium)
                Text(speedLabel(current), fontWeight = FontWeight.SemiBold, color = colors.primary, fontSize = 34.sp)
            }
        }
        BoxWithConstraints(Modifier.fillMaxWidth().padding(6.dp)) {
            val scale = LocalDensity.current.fontScale
            val columns = when {
                maxWidth >= 312.dp * maxOf(1f, scale) -> 6
                maxWidth >= 126.dp * scale -> 3
                else -> 2
            }
            Column(Modifier.selectableGroup()) {
                SPEED_VALUES.chunked(columns).forEach { speeds ->
                    Row(Modifier.fillMaxWidth()) {
                        speeds.forEach { speed ->
                            val active = kotlin.math.abs(speed - current) < .01f
                            Box(Modifier.weight(1f).clip(RoundedCornerShape(12.dp))
                                .background(if (active) colors.primaryContainer else Color.Transparent)
                                .selectable(active, role = Role.RadioButton) { selectSpeed(speed) }
                                .heightIn(min = 48.dp), contentAlignment = Alignment.Center) {
                                Text(speedLabel(speed), fontSize = 13.sp,
                                    color = if (active) colors.onPrimaryContainer else colors.onSurface)
                            }
                        }
                    }
                }
            }
        }
    }
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        for (rewind in listOf(true, false)) {
            Column(Modifier.weight(1f).clip(cardShape).background(colors.surface)
                .clickable(role = Role.Button) { selectSkip(rewind) }.padding(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(if (rewind) R.string.set_skip_back else R.string.set_skip_fwd),
                        Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
                    Icon(Icons.Rounded.Replay,
                        null, Modifier.size(20.dp).scale(if (rewind) 1f else -1f, 1f), tint = colors.primary)
                }
                Spacer(Modifier.height(8.dp))
                Text(stringResource(R.string.unit_seconds, if (rewind) back else forward),
                    style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

internal data class StorageSummary(val downloads: Long, val cache: Long, val other: Long) {
    val total get() = downloads + cache + other
}

@Composable
private fun StorageCard(storage: StorageSummary?) {
    val colors = MaterialTheme.colorScheme
    Column(Modifier.fillMaxWidth().background(colors.surface, cardShape).padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(stringResource(R.string.pref_used), style = MaterialTheme.typography.bodyMedium)
        if (storage == null) {
            LinearProgressIndicator(Modifier.fillMaxWidth())
            return@Column
        }
        Text(Bytes.human(storage.total), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.SemiBold)
        val parts = listOf(
            Triple(R.string.lib_downloads, storage.downloads, colors.primary),
            Triple(R.string.pref_cache, storage.cache, colors.secondary),
            Triple(R.string.pref_other, storage.other, Color(0xFF87ADAF))
        )
        Row(Modifier.fillMaxWidth().height(9.dp).clip(CircleShape).background(colors.surfaceVariant)) {
            for ((_, size, ink) in parts) if (size > 0L) {
                Box(Modifier.weight(size.toFloat() / storage.total).fillMaxHeight().background(ink))
            }
        }
        @OptIn(ExperimentalLayoutApi::class)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            for ((name, size, ink) in parts) if (name != R.string.lib_downloads || size > 0) Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(8.dp).background(ink, CircleShape))
                Text(stringResource(name) + " " + Bytes.human(size), Modifier.padding(start = 5.dp),
                    style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
            }
        }
        Text(stringResource(R.string.pref_other_tip), style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
    }
}
