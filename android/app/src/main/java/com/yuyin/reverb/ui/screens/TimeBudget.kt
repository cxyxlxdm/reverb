package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.util.ShortHash
import java.io.File
import kotlin.math.ceil
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal data class ListeningTime(val ep: Episode, val minutes: Int, val rate: Float)

internal fun timeNeeded(ep: Episode, duration: Long, position: Long, played: Boolean, speed: Float, limit: Int): ListeningTime? {
    val start = position.coerceAtLeast(0)
    if (played || ep.isLive || duration <= start) return null
    val rate = if (ep.isMusic) 1f else speed
    if (!rate.isFinite() || rate <= 0) return null
    val seconds = ceil((duration - start) / (rate.toDouble() * 1000))
    if (seconds > limit * 60) return null
    return ListeningTime(ep, ceil(seconds / 60).toInt(), rate)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun TimeBudgetButton() {
    var open by remember { mutableStateOf(false) }
    TextButton(onClick = { open = true }, modifier = Modifier.fillMaxWidth()) { Text(stringResource(R.string.fit_time)) }
    if (!open) return
    ModalBottomSheet(onDismissRequest = { open = false }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        TimeBudgetSheet { open = false }
    }
}

@Composable
private fun TimeBudgetSheet(close: () -> Unit) {
    val app = (LocalContext.current.applicationContext as ReverbApp).container
    val inbox by app.inboxStore.episodes.collectAsStateWithLifecycle()
    val history by app.historyStore.history.collectAsStateWithLifecycle()
    val points by app.historyStore.points.collectAsStateWithLifecycle()
    val downloads by app.downloadStore.downloads.collectAsStateWithLifecycle()
    val queue by PlayerController.userQueue.collectAsStateWithLifecycle()
    val speed by PlayerController.speed.collectAsStateWithLifecycle()
    val current by PlayerController.current.collectAsStateWithLifecycle()
    val position by PlayerController.position.collectAsStateWithLifecycle()
    val duration by PlayerController.duration.collectAsStateWithLifecycle()
    var budget by remember { mutableIntStateOf(18) }
    var offline by remember { mutableStateOf(false) }
    val local by produceState(emptySet<String>(), downloads, offline) {
        value = if (!offline) emptySet() else withContext(Dispatchers.IO) {
            downloads.filter { File(it.localPath).run { isFile && length() > 0 } }.map { it.episode.id }.toSet()
        }
    }
    val candidates = remember(inbox, history, queue, downloads) {
        (inbox + history.map { it.episode } + queue + downloads.map { it.episode }).distinctBy { it.id }
    }
    val rows = remember(history) { history.associateBy { it.episode.id } }
    val saved = remember(candidates, points) {
        if (points.isEmpty()) emptyMap() else candidates.associate { it.id to points[ShortHash.hex16(it.id)] }
    }
    val results = candidates.mapNotNull { ep ->
        if (offline && ep.id !in local) return@mapNotNull null
        val entry = rows[ep.id]
        val point = saved[ep.id]
        val active = current?.id == ep.id
        val start = if (active) position else entry?.positionMs ?: point?.positionMs ?: 0
        val known = if (active && duration > 0) duration else entry?.durationMs ?: point?.durationMs ?: 0
        val length = if (known > 0) known else ep.durationSec.coerceIn(0, Long.MAX_VALUE / 1000) * 1000
        timeNeeded(ep, length, start, entry?.played == true, speed, budget)
    }.sortedBy { it.minutes }
    LazyColumn(Modifier.fillMaxWidth().heightIn(max = 660.dp), contentPadding = PaddingValues(18.dp)) {
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.fit_time), Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                TextButton(onClick = close) { Text(stringResource(R.string.fit_clear)) }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("${stringResource(R.string.fit_have)} $budget ${stringResource(R.string.fit_mins)}", Modifier.weight(1f))
                TextButton(onClick = { budget-- }, enabled = budget > 1) { Text("−") }
                TextButton(onClick = { budget++ }, enabled = budget < 180) { Text("+") }
            }
            Slider(value = budget.toFloat(), onValueChange = { budget = it.roundToInt() }, valueRange = 1f..180f, steps = 178)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.fit_offline), Modifier.weight(1f))
                Switch(checked = offline, onCheckedChange = { offline = it })
            }
            Text("${stringResource(R.string.fit_count)} · ${results.size}    $speed×",
                Modifier.padding(vertical = 12.dp), color = MaterialTheme.colorScheme.primary)
            if (results.isEmpty()) Text(stringResource(R.string.fit_empty))
        }
        items(results, key = { it.ep.id }) { row ->
            HorizontalDivider()
            Column(Modifier.fillMaxWidth().clickable {
                if (current?.id != row.ep.id || !PlayerController.isPlaying.value) PlayerController.playOrToggle(row.ep)
                close()
            }.padding(vertical = 12.dp)) {
                Text(row.ep.title, style = MaterialTheme.typography.titleMedium)
                Text(row.ep.podcastTitle, style = MaterialTheme.typography.bodySmall)
                Text("${stringResource(R.string.fit_need)} ${row.minutes} ${stringResource(R.string.fit_mins)} · ${row.rate}×",
                    color = MaterialTheme.colorScheme.primary)
            }
        }
    }
}
