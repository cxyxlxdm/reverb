package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yuyin.reverb.R
import com.yuyin.reverb.ui.components.formatListenDuration

@Composable
internal fun LibrarySummary(
    totalListenMs: Long, stampCount: Int,
    onListen: () -> Unit, onFootprint: () -> Unit
) {
    BoxWithConstraints(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp)) {
        val stacked = maxWidth < 324.dp * LocalDensity.current.fontScale
        val cards: @Composable (Modifier) -> Unit = { modifier ->
            SummaryCard(
                modifier, stringResource(R.string.listen_stats_title),
                if (totalListenMs > 0) formatListenDuration(totalListenMs / 1000)
                else stringResource(R.string.library_no_listening),
                water = true, onClick = onListen
            )
            SummaryCard(
                modifier, stringResource(R.string.footprint_title),
                if (stampCount > 0) pluralStringResource(R.plurals.library_stamp_count, stampCount, stampCount)
                else stringResource(R.string.library_no_stamps),
                water = false, onClick = onFootprint
            )
        }
        if (stacked) {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) { cards(Modifier.fillMaxWidth()) }
        } else {
            Row(Modifier.height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                cards(Modifier.weight(1f).fillMaxHeight())
            }
        }
    }
}

private val digits = Regex("\\p{Nd}+")

@Composable
private fun SummaryCard(
    modifier: Modifier, title: String, value: String, water: Boolean, onClick: () -> Unit
) {
    val dark = MaterialTheme.colorScheme.surface.luminance() < 0.5f
    val background = when {
        water -> if (dark) Color(0xFF1D3936) else Color(0xFFE1EEE6)
        else -> if (dark) Color(0xFF39352B) else Color(0xFFF5EBDA)
    }
    val ink = when {
        water -> if (dark) Color(0xFF96D8C6) else Color(0xFF2B7265)
        else -> if (dark) Color(0xFFE5BF8E) else Color(0xFF805939)
    }
    Column(
        modifier.clip(RoundedCornerShape(17.dp)).background(background)
            .landscape(water, dark).clickable(role = Role.Button, onClick = onClick)
            .padding(start = 12.dp, top = 13.dp, end = 12.dp, bottom = 44.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, Modifier.weight(1f), color = ink, fontSize = 15.sp, fontWeight = FontWeight.Medium)
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(19.dp), tint = ink)
        }
        Spacer(Modifier.height(7.dp))
        Text(
            buildAnnotatedString {
                append(value)
                for (match in digits.findAll(value)) {
                    addStyle(SpanStyle(fontSize = 25.sp), match.range.first, match.range.last + 1)
                }
            },
            color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.Medium,
            fontSize = 14.sp, lineHeight = 30.sp, letterSpacing = 0.sp
        )
    }
}

// 只拉伸卡片底部的插画，文字换行时山水不会压到读数上。
internal fun Modifier.landscape(water: Boolean, dark: Boolean) = drawWithCache {
    val h = 48.dp.toPx()
    val layers = if (water) List(12) { i ->
        Path().apply {
            moveTo(-5f, 32 + i * 2.6f)
            quadraticBezierTo(28f, 9 + i * 3.6f, 66f, 30 + i * 2.4f)
            quadraticBezierTo(104f, 51 + i * 1.2f, 133f, 26 + i * 2.6f)
            quadraticBezierTo(162f, 1 + i * 4f, 195f, 19 + i * 3.8f)
        } to (if (dark) Color(0xFF89D4C5) else Color(0xFF398E80)).copy(alpha = .45f - i * .019f)
    } else listOf(
        Path().apply {
            moveTo(0f, 29f); quadraticBezierTo(24f, 7f, 51f, 24f); quadraticBezierTo(78f, 41f, 91f, 30f)
            quadraticBezierTo(116f, 10f, 132f, 23f); quadraticBezierTo(152f, 35f, 184f, 17f)
        } to Color(0x80CEB589),
        Path().apply {
            moveTo(0f, 22f); quadraticBezierTo(22f, 27f, 44f, 37f); quadraticBezierTo(66f, 47f, 99f, 35f)
            quadraticBezierTo(119f, 23f, 143f, 29f); quadraticBezierTo(167f, 35f, 184f, 16f)
        } to Color(0x8CB49C72),
        Path().apply {
            moveTo(0f, 36f); quadraticBezierTo(35f, 22f, 73f, 41f); quadraticBezierTo(111f, 60f, 135f, 40f)
            quadraticBezierTo(168f, 26f, 184f, 31f)
        } to Color(0x73917751)
    ).onEach { (path, _) -> path.lineTo(184f, 54f); path.lineTo(0f, 54f); path.close() }
    val stroke = Stroke(.9f)
    onDrawBehind {
        if (!water) drawCircle(Color(0xFFD69457), h * .155f, Offset(size.width * .77f, size.height - h * .70f))
        withTransform({
            translate(top = size.height - h)
            scale(size.width / 184f, h / 54f, Offset.Zero)
        }) {
            for ((path, color) in layers) {
                if (water) drawPath(path, color, style = stroke) else drawPath(path, color)
            }
        }
    }
}
