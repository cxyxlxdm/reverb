package com.yuyin.reverb.ui.screens

import android.graphics.Paint
import android.graphics.Path
import android.graphics.PathMeasure
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.ChapterStore
import com.yuyin.reverb.data.model.Chapter
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.ui.components.formatTime
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

internal data class ChapterProgress(val index: Int, val fraction: Float, val remaining: Long)

internal fun chapterProgress(ms: Long, duration: Long, starts: List<Int>): ChapterProgress? {
    if (ms < 0 || starts.isEmpty() || starts.first() < 0 ||
        starts.indices.any { it > 0 && starts[it - 1] >= starts[it] } ||
        duration > 0 && starts.last() >= duration) return null
    val i = starts.indexOfLast { it <= ms }
    if (i < 0) return null
    val end = starts.getOrNull(i + 1)?.toLong() ?: duration
    if (end <= ms) return null
    return ChapterProgress(i, (ms - starts[i]).toFloat() / (end - starts[i]), end - ms)
}

@Composable
internal fun ChapterArc(ep: Episode, store: ChapterStore, state: ChapterStore.State, ms: Long, duration: Long) {
    var rows by remember(ep) { mutableStateOf(emptyList<Chapter>()) }
    LaunchedEffect(ep, state) { rows = withContext(Dispatchers.IO) { store.alignedChapters(ep) } }
    val times = remember(rows) { rows.map { it.startMs } }
    val length = if (duration > 0) duration else ep.durationSec * 1000L
    val progress = chapterProgress(ms, length, times) ?: return
    val index = progress.index
    var showTitle by remember(ep, index) { mutableStateOf(true) }
    LaunchedEffect(ep, index) {
        if (android.animation.ValueAnimator.areAnimatorsEnabled()) {
            delay(2400)
            showTitle = false
        }
    }
    val color = MaterialTheme.colorScheme.primary
    val label = "${index + 1}/${rows.size}  ${stringResource(R.string.arc_left)} ${formatTime((progress.remaining + 999) / 1000 * 1000)}"
    val chapter = stringResource(R.string.arc_chapter)
    Box(Modifier.fillMaxSize().clearAndSetSemantics {
        contentDescription = "$chapter ${rows[index].title} $label"
        progressBarRangeInfo = ProgressBarRangeInfo(progress.fraction, 0f..1f)
    }, contentAlignment = Alignment.BottomCenter) {
        Canvas(Modifier.fillMaxSize()) {
            val inset = 4.dp.toPx()
            val radius = 28.dp.toPx()
            val path = Path().apply {
                addRoundRect(-inset, -inset, size.width + inset, size.height + inset, radius, radius, Path.Direction.CW)
            }
            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 3.dp.toPx()
                strokeCap = Paint.Cap.ROUND
                this.color = color.copy(alpha = 0.22f).toArgb()
            }
            val canvas = drawContext.canvas.nativeCanvas
            canvas.drawPath(path, stroke)
            val measure = PathMeasure(path, true)
            val part = Path()
            measure.getSegment(0f, measure.length * progress.fraction, part, true)
            stroke.color = color.toArgb()
            canvas.drawPath(part, stroke)
        }
        Column(Modifier.padding(12.dp).background(Color.Black.copy(alpha = 0.78f), RoundedCornerShape(10.dp))
            .padding(horizontal = 10.dp, vertical = 6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            if (showTitle) Text(rows[index].title, color = Color.White, style = MaterialTheme.typography.labelMedium,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(label, color = Color.White, style = MaterialTheme.typography.labelMedium)
        }
    }
}
