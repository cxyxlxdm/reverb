package com.yuyin.reverb.ui.screens

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.local.Stamp
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.share.ShareCards
import com.yuyin.reverb.ui.share.rememberImageSaver
import java.time.DayOfWeek
import java.time.Instant
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.TextStyle
import java.util.Locale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

internal class StampCalendar(stamps: List<Stamp>, zone: ZoneId = ZoneId.systemDefault()) {
    val unknown = mutableListOf<Stamp>()
    val months = sortedMapOf<YearMonth, MutableMap<Int, MutableList<Stamp>>>(reverseOrder())

    init {
        stamps.distinctBy { it.episodeId }.forEach { stamp ->
            val t = stamp.createdAt
            if (t <= 0 || t >= 253402300800000L) unknown.add(stamp)
            else {
                val date = (if (t < 100000000000L) Instant.ofEpochSecond(t) else Instant.ofEpochMilli(t)).atZone(zone)
                months.getOrPut(YearMonth.from(date)) { mutableMapOf() }
                    .getOrPut(date.dayOfMonth) { mutableListOf() }.add(stamp)
            }
        }
    }
}

private fun slots(month: YearMonth) =
    List(month.atDay(1).dayOfWeek.value - 1) { 0 } + (1..month.lengthOfMonth())

private fun marker(items: List<Stamp>): String = items.firstOrNull()?.seal.orEmpty().take(1) +
    if (items.size > 1) " ×${items.size}" else ""

@Composable
internal fun StampMonth(stamps: List<Stamp>) {
    val context = LocalContext.current
    val app = (context.applicationContext as ReverbApp).container
    val notes by app.noteStore.notes.collectAsStateWithLifecycle()
    val book = remember(stamps, ZoneId.systemDefault()) { StampCalendar(stamps) }
    var month by remember(book) { mutableStateOf(book.months.keys.firstOrNull()) }
    var open by remember { mutableStateOf(false) }
    val days = book.months[month].orEmpty()
    var selected by remember(month) { mutableIntStateOf(days.keys.maxOrNull() ?: 0) }
    val locale = context.resources.configuration.locales[0]
    val labels = DayOfWeek.values().map { it.getDisplayName(TextStyle.NARROW, locale) }
    val color = MaterialTheme.colorScheme
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        Box {
            TextButton(onClick = { open = true }) {
                Text((month?.toString() ?: stringResource(R.string.stamp_unknown)) + "  ▾", style = MaterialTheme.typography.titleMedium)
            }
            DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
                book.months.keys.forEach { k ->
                    DropdownMenuItem(text = { Text(k.toString()) }, onClick = { month = k; open = false })
                }
                if (book.unknown.isNotEmpty()) DropdownMenuItem(text = { Text(stringResource(R.string.stamp_unknown)) },
                    onClick = { month = null; open = false })
            }
        }
        month?.let { k ->
            Row { labels.forEach { Text(it, Modifier.weight(1f), textAlign = androidx.compose.ui.text.style.TextAlign.Center) } }
            slots(k).chunked(7).forEach { week ->
                Row {
                    repeat(7) { i ->
                        val n = week.getOrNull(i) ?: 0
                        val items = days[n].orEmpty()
                        Column(Modifier.weight(1f).heightIn(min = 52.dp)
                            .background(if (selected == n) color.primary.copy(alpha = 0.16f) else androidx.compose.ui.graphics.Color.Transparent,
                                RoundedCornerShape(9.dp))
                            .then(if (items.isEmpty()) Modifier else Modifier.clickable { selected = n }),
                            horizontalAlignment = Alignment.CenterHorizontally) {
                            if (n > 0) Text(n.toString(), fontSize = 12.sp, color = color.onSurfaceVariant)
                            if (items.isNotEmpty()) Text(marker(items), color = color.primary, fontSize = if (items.size > 1) 12.sp else 17.sp)
                        }
                    }
                }
            }
            val save = rememberImageSaver()
            val scope = rememberCoroutineScope()
            Row(verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = { save(monthImage(k, days, labels), "reverb-$k.png") }) {
                    Text(stringResource(R.string.stamp_month_export))
                }
                TextButton(onClick = {
                    val image = monthImage(k, days, labels)
                    scope.launch {
                        try {
                            ShareCards.share(context, image, "reverb-$k.png", context.getString(R.string.stamp_month_export))
                        } catch (e: CancellationException) { throw e }
                        catch (_: Exception) { Toast.makeText(context, R.string.share_failed, Toast.LENGTH_SHORT).show() }
                    }
                }) { Text(stringResource(R.string.moment_share_image)) }
            }
        }
        val records = if (month == null) book.unknown else days[selected].orEmpty()
        records.forEach { stamp ->
            val id = stamp.episodeId
            val own = notes.filter { it.episode.id == id }
            val ep = PlayerController.current.value?.takeIf { it.id == id }
                ?: own.firstOrNull()?.episode ?: app.historyStore.history.value.find { it.episode.id == id }?.episode
                ?: app.favoriteStore.favorites.value.find { it.id == id }
                ?: app.downloadStore.downloads.value.find { it.episode.id == id }?.episode
                ?: app.inboxStore.episodes.value.find { it.id == id }
            HorizontalDivider()
            Column(Modifier.fillMaxWidth().padding(14.dp)) {
                Text(stamp.seal + "  " + stamp.title, style = MaterialTheme.typography.titleMedium)
                Text(stamp.podcastTitle, style = MaterialTheme.typography.bodySmall)
                own.forEach { Text(it.text, Modifier.padding(top = 6.dp)) }
                if (ep == null) Text(stringResource(R.string.stamp_local_missing), color = color.onSurfaceVariant)
                else TextButton(onClick = {
                    if (PlayerController.current.value?.id != id || !PlayerController.isPlaying.value) PlayerController.playOrToggle(ep)
                }) { Text(stringResource(R.string.stamp_play)) }
            }
        }
    }
}

// 导出只接收印记，不读取个人批注、单集标题或地址。
private fun monthImage(month: YearMonth, days: Map<Int, List<Stamp>>, labels: List<String>): Bitmap {
    val bitmap = Bitmap.createBitmap(1080, 1380, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    canvas.drawColor(0xfff6f4eb.toInt())
    val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER }
    fun line(value: String, x: Float, y: Float, size: Float, ink: Int = 0xff234740.toInt()) {
        p.color = ink
        p.textSize = size
        canvas.drawText(value, x, y, p)
    }
    line(month.toString(), 540f, 130f, 72f)
    labels.forEachIndexed { i, label -> line(label, 120f + i * 140, 250f, 36f) }
    slots(month).forEachIndexed { index, n ->
        if (n > 0) {
            val x = 120f + index % 7 * 140
            val y = 355f + index / 7 * 166
            line(n.toString(), x, y, 36f)
            val items = days[n].orEmpty()
            if (items.isNotEmpty()) line(marker(items), x, y + 62, if (items.size > 1) 34f else 52f, 0xffa54632.toInt())
        }
    }
    return bitmap
}
