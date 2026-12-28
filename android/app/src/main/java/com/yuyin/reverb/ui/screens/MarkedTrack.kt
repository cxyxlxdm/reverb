package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.List
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.ui.components.formatTime
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToLong

internal data class AudioMark(val ms: Long, val title: String, val note: Boolean)

internal fun markGroups(marks: List<AudioMark>, span: Long, dp: Float): List<List<AudioMark>> {
    val groups = mutableListOf<MutableList<AudioMark>>()
    val gap = span * 14.0 / dp.coerceAtLeast(1f)
    for (item in marks) {
        val group = groups.lastOrNull()
        if (group != null && item.ms - group.first().ms < gap) group += item
        else groups.add(mutableListOf(item))
    }
    return groups
}

internal fun markHit(groups: List<List<AudioMark>>, ms: Long, span: Long, dp: Float) =
    groups.minByOrNull { abs(it.first().ms - ms) }
        ?.takeIf { abs(it.first().ms - ms) <= 10.0 * span / dp.coerceAtLeast(1f) }.orEmpty()

@Composable
private fun MarkLine(groups: List<List<AudioMark>>, low: Long, high: Long, ms: Long, fine: Boolean) {
    val color = MaterialTheme.colorScheme.primary
    val ink = MaterialTheme.colorScheme.onSurface
    val base = MaterialTheme.colorScheme.surface
    Canvas(Modifier.fillMaxWidth().height(if (fine) 20.dp else 48.dp)) {
        val cy = size.height / 2
        fun x(value: Long) = (value - low).toFloat().div((high - low).coerceAtLeast(1)).coerceIn(0f,1f) * size.width
        drawLine(color.copy(alpha = .24f), Offset(0f, cy), Offset(size.width, cy), 4.dp.toPx(), StrokeCap.Round)
        if (!fine) drawLine(color, Offset(0f, cy), Offset(x(ms), cy), 4.dp.toPx(), StrokeCap.Round)
        for (group in groups) {
            val first = group.first()
            if (first.ms !in low..high) continue
            val p = Offset(x(first.ms), cy)
            if (group.any { it.note }) {
                val r = 4.5.dp.toPx()
                rotate(45f, p) { drawRect(ink, p - Offset(r, r), androidx.compose.ui.geometry.Size(2*r,2*r)) }
            } else {
                val d = Offset(0f, 7.dp.toPx())
                drawLine(ink, p-d, p+d, 2.dp.toPx())
            }
            if (group.size > 1) drawCircle(base, 2.dp.toPx(), p)
        }
        if (fine) drawLine(color, Offset(x(ms),0f), Offset(x(ms),size.height), 2.dp.toPx())
        else {
            drawCircle(base, 9.dp.toPx(), Offset(x(ms),cy))
            drawCircle(color, 7.dp.toPx(), Offset(x(ms),cy))
        }
    }
}

@Composable
internal fun MarkedTrack(marks: List<AudioMark>, duration: Long, position: Long, seek: (Long) -> Unit) {
    val scope = rememberCoroutineScope()
    var width by remember { mutableIntStateOf(0) }
    val dp = with(LocalDensity.current) { width.toDp().value }
    val groups = remember(marks, duration, dp) { markGroups(marks, duration, dp) }
    val fine = remember(marks, dp) { markGroups(marks, 60_000, dp * 2) }
    var center by remember { mutableStateOf<Long?>(null) }
    var preview by remember { mutableStateOf<Long?>(null) }
    var choices by remember { mutableStateOf(emptyList<AudioMark>()) }
    val currentSeek by rememberUpdatedState(seek)
    fun hit(value: Long) = if (center == null) markHit(groups, value, duration, dp)
        else markHit(fine, value, 60_000, dp * 2)
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            Modifier.weight(1f).height(48.dp).padding(horizontal = 8.dp)
                .onSizeChanged { width = it.width }
                .semantics {
                    progressBarRangeInfo = ProgressBarRangeInfo(position.coerceIn(0,duration).toFloat(), 0f..duration.toFloat())
                    stateDescription = formatTime(position)
                    setProgress { seek(it.toLong().coerceIn(0,duration)); true }
                }
                .pointerInput(marks, duration, dp) {
                    if (dp <= 0) return@pointerInput
                    awaitEachGesture {
                        val down = awaitFirstDown()
                        down.consume()
                        val initial = (down.position.x / size.width * duration).roundToLong().coerceIn(0, duration)
                        val anchor = hit(initial).firstOrNull()?.ms ?: initial
                        var moved = false
                        preview = initial
                        val hold = scope.launch {
                            delay(380)
                            center = anchor
                            preview = anchor
                        }
                        try {
                            while (true) {
                                val event = awaitPointerEvent()
                                val change = event.changes.firstOrNull { it.id == down.id } ?: break
                                val delta = change.position - down.position
                                if (change.isConsumed || delta.y > 42.dp.toPx() || event.changes.size > 1) break
                                change.consume()
                                if (abs(delta.x) > 6.dp.toPx()) {
                                    hold.cancel()
                                    moved = true
                                }
                                val target = (if (center != null)
                                    anchor + delta.x / size.width * 60_000 else change.position.x / size.width * duration)
                                    .roundToLong().coerceIn(0, duration)
                                preview = target
                                if (!change.pressed) {
                                    val near = hit(target)
                                    when {
                                        center == null && moved -> currentSeek(target)
                                        near.size > 1 -> choices = near
                                        else -> currentSeek(near.firstOrNull()?.ms ?: target)
                                    }
                                    break
                                }
                            }
                        } finally {
                            hold.cancel()
                            center = null
                            preview = null
                        }
                    }
                }
        ) {
            MarkLine(groups, 0, duration, position, false)
            preview?.let { ms ->
                val mark = hit(ms).firstOrNull()
                val anchor = center
                Surface(Modifier.align(Alignment.BottomCenter).offset(y = (-46).dp).wrapContentHeight(Alignment.Bottom, unbounded = true),
                    shape = MaterialTheme.shapes.medium, shadowElevation = 5.dp) {
                    Column(Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(formatTime(mark?.ms ?: ms) + "  " + (mark?.title ?: marks.lastOrNull { !it.note && it.ms <= ms }?.title.orEmpty()),
                            maxLines = 2, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodyMedium)
                        if (anchor != null) {
                            val low = maxOf(0, anchor - 30_000)
                            val high = minOf(duration, anchor + 30_000)
                            MarkLine(fine, low, high, ms, true)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(formatTime(low), style = MaterialTheme.typography.labelSmall)
                                Text(formatTime(high), style = MaterialTheme.typography.labelSmall)
                            }
                            Text(stringResource(R.string.mark_hint), style = MaterialTheme.typography.bodySmall)
                        }
                    }
                }
            }
        }
        IconButton(onClick = { choices = marks }) {
            Icon(Icons.Rounded.List, contentDescription = stringResource(R.string.mark_list))
        }
    }
    if (choices.isNotEmpty()) {
        AlertDialog(onDismissRequest = { choices = emptyList() }, title = { Text(stringResource(R.string.mark_list)) },
            text = {
                LazyColumn(Modifier.heightIn(max = 420.dp)) {
                    items(choices) { mark ->
                        Row(Modifier.fillMaxWidth().clickable {
                            choices = emptyList()
                            seek(mark.ms)
                        }.heightIn(min = 48.dp).padding(vertical = 8.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            val kind = stringResource(if (mark.note) R.string.mark_note else R.string.mark_chapter)
                            Text(if (mark.note) "◆" else "┃", Modifier.clearAndSetSemantics { contentDescription = kind })
                            Text(formatTime(mark.ms))
                            Text(mark.title)
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { choices = emptyList() }) { Text(stringResource(android.R.string.cancel)) } })
    }
}
