package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.background
import androidx.compose.ui.draw.clip
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.Hyphens
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.res.stringResource
import com.yuyin.reverb.R

@Composable
fun LoadingBox() {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
            Spacer(Modifier.height(14.dp))
            Text(
                stringResource(R.string.loading),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
fun EmptyHint(text: String) {
    Box(
        Modifier
            .fillMaxSize()
            .padding(36.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text,
            style = MaterialTheme.typography.bodyLarge,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center
        )
    }
}

/**
 * 「离线内容」提示条。当前展示的是磁盘缓存、联网刷新还没成功时显示。
 *
 * 刻意做得很轻（一行小字、无图标、无边框）：这不是错误，内容是可用的，
 * 只是可能不是最新的 —— 做成警告色反而会让人以为出了问题。
 */
@Composable
fun OfflineNotice(cachedAt: Long) {
    if (cachedAt <= 0L) return
    val when_ = java.text.DateFormat
        .getDateTimeInstance(java.text.DateFormat.SHORT, java.text.DateFormat.SHORT)
        .format(java.util.Date(cachedAt))
    Text(
        stringResource(R.string.offline_cached_at, when_),
        style = MaterialTheme.typography.labelMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 6.dp)
    )
}

/** 搜索框和二级标题使用同一返回键位置。外层已让出状态栏。 */
@Composable
internal fun BackBarRow(onBack: () -> Unit, content: @Composable RowScope.() -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(start = 4.dp, top = 12.dp, end = 12.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        IconButton(onClick = onBack) {
            Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = stringResource(R.string.a11y_back))
        }
        Spacer(Modifier.width(4.dp))
        content()
    }
}

@Composable
fun TopBar(title: String, onBack: () -> Unit, maxLines: Int = Int.MAX_VALUE, action: (@Composable () -> Unit)? = null) {
    BackBarRow(onBack) {
        Text(
            title,
            maxLines = maxLines,
            overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
            style = MaterialTheme.typography.titleLarge,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onBackground,
            modifier = Modifier.weight(1f)
        )
        if (action != null) action()
    }
}

/** 同一模块既能固定到底栏，也能从音阁进入。只有后者需要返回键。 */
@Composable
internal fun ModuleHeader(title: String, onBack: (() -> Unit)?, action: (@Composable () -> Unit)? = null) {
    if (onBack == null) ScreenHeader(title, action = action)
    else TopBar(title, onBack, action = action)
}

/** 所有一级页共享字号和边距，避免切换入口时标题和金线跳动（H364）。 */
@Composable
internal fun ScreenHeader(
    title: String,
    action: (@Composable () -> Unit)? = null,
    notice: String? = null,
    onNotice: () -> Unit = {}
) {
    val settings = LocalSettingsShortcut.current
    Column(
        Modifier.fillMaxWidth().padding(
            start = if (settings == null) 16.dp else 4.dp, end = 12.dp, top = 12.dp, bottom = 8.dp
        )
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (settings != null) {
                IconButton(onClick = settings) { Icon(Icons.Rounded.Settings, stringResource(R.string.nav_settings)) }
                Spacer(Modifier.width(4.dp))
            }
            // 始终按原标题测量，更新提示只占据它的矩形，不能改变第一行的屏幕位置。
            Box(Modifier.weight(1f).heightIn(min = 48.dp), contentAlignment = Alignment.CenterStart) {
                Text(
                    title,
                    style = MaterialTheme.typography.headlineSmall.copy(
                        lineBreak = LineBreak.Heading, hyphens = Hyphens.Auto
                    ),
                    maxLines = 2,
                    overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
                    fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onBackground,
                    modifier = if (notice == null) Modifier else Modifier.alpha(0f).clearAndSetSemantics { }
                )
                if (notice != null) {
                    Text(
                        notice,
                        style = MaterialTheme.typography.titleMedium,
                        color = MaterialTheme.colorScheme.primary,
                        maxLines = 1,
                        overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
                        modifier = Modifier.matchParentSize()
                            .clickable(role = androidx.compose.ui.semantics.Role.Button, onClick = onNotice)
                            .wrapContentHeight()
                    )
                }
            }
            if (action != null) action()
        }
        // 无音阁的布局会多出前导设置键，金线仍对齐标题文字。
        Spacer(Modifier.height(4.dp))
        Box(
            Modifier
                .padding(start = if (settings == null) 0.dp else 52.dp)
                .width(40.dp)
                .height(3.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(MaterialTheme.colorScheme.secondary)
        )
    }
}

internal val LocalSettingsShortcut = androidx.compose.runtime.staticCompositionLocalOf<(() -> Unit)?> { null }
