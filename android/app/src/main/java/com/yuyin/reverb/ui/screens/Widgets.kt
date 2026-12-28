package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.foundation.layout.size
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
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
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

/** 二级页面返回顶栏(可带右侧动作,如音阁子页的布局切换 / 播放模式 / 清空)。 */
@Composable
fun TopBar(title: String, onBack: () -> Unit, action: (@Composable () -> Unit)? = null) {
    Row(
        Modifier
            .fillMaxWidth()
            .padding(start = 4.dp, top = 24.dp, end = 12.dp, bottom = 8.dp),
        verticalAlignment = androidx.compose.ui.Alignment.CenterVertically
    ) {
        if (LocalRootMenu.current) {
            Box(Modifier.weight(1f).padding(start = 16.dp)) { MenuTitle(title, onBack) }
        } else {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = stringResource(R.string.a11y_back))
            }
            Spacer(Modifier.width(4.dp))
            Text(title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onBackground, modifier = Modifier.weight(1f))
        }
        if (action != null) action()
    }
}

/** 顶部标题栏：大字标题 + 可选副标（Slogan），下方一道梁金细线；右侧可放操作(如设置)。 */
@Composable
fun ScreenHeader(
    title: String,
    subtitle: String? = null,
    action: (@Composable () -> Unit)? = null,
    /** 标题字号(sp)。留空走 Material 的 headlineMedium;发现/音阁显式收一档,与电台观感齐。 */
    titleSizeSp: Float? = null,
    startInset: Dp = 20.dp,
    notice: String? = null,
    onNotice: () -> Unit = {}
) {
    Column(
        Modifier
            .fillMaxWidth()
            .padding(start = startInset, end = 12.dp, top = 12.dp, bottom = 8.dp)
    ) {
        // 动作键只与标题行对中 —— 副标题若参与居中,有无副标题的两页(发现/音阁)
        // 动作键会差出一个副标题的高度,随机电台与设置按钮就不在同一条水平线上了。
        // 标题 weight(1f) 把行撑满、动作键自然贴右缘;不能用 fill=false + Spacer,
        // 那会让整行退成包裹宽度(Row 不再填满,动作键悬在半路)。
        // 常规字号保持各页动作键对齐。系统和应用字号叠加时按标题实高撑开。
        Row(
            verticalAlignment = androidx.compose.ui.Alignment.CenterVertically,
            modifier = Modifier.heightIn(min = 48.dp)
        ) {
            Box(Modifier.weight(1f).heightIn(min = 48.dp), contentAlignment = Alignment.CenterStart) {
                val open = LocalOpenMenu.current
                if (open != null && notice == null) MenuTitle(title, open, titleSizeSp)
                else Text(
                    title,
                    style = MaterialTheme.typography.headlineMedium.copy(
                        lineBreak = LineBreak.Heading, hyphens = Hyphens.Auto
                    ),
                    fontSize = titleSizeSp?.sp ?: MaterialTheme.typography.headlineMedium.fontSize,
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
        // 金线紧跟标题行(两页都在标题下 4dp):原来顺序是 标题→标语→金线,
        // 有标语的页面金线被顶到标语下面,与音阁页(无标语)不在同一节奏上;
        // 换成 标题→金线→标语 后两页金线同位,标语降为金线下方的说明文字。
        Spacer(Modifier.height(4.dp))
        Box(
            Modifier
                .width(40.dp)
                .height(3.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(MaterialTheme.colorScheme.secondary)
        )
        // 1.1.7.2:不再为副标题恒占一行(没有副标题也塞一个不换行空格)。
        // 发现 / 追更 / 音阁 / 电台都不传副标题,空行会让金线与下方内容之间多出
        // 约 32dp 空白;去掉后三页标题区仍然等高,切 tab 不会跳动。
        // 副标题仅在真正传入时显示(金线下 8dp)。
        if (!subtitle.isNullOrBlank()) {
            Spacer(Modifier.height(8.dp))
            Text(
                subtitle,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1
            )
        }
    }
}

internal val LocalOpenMenu = androidx.compose.runtime.staticCompositionLocalOf<(() -> Unit)?> { null }

@Composable
internal fun MenuTitle(title: String, open: () -> Unit, titleSizeSp: Float? = null) {
    Row(
        Modifier.heightIn(min = 48.dp).clickable(
            role = androidx.compose.ui.semantics.Role.Button,
            onClickLabel = stringResource(R.string.mod_menu), onClick = open
        ).padding(end = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(title, Modifier.weight(1f, fill = false), maxLines = 1,
            overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
            style = MaterialTheme.typography.titleLarge, fontSize = titleSizeSp?.sp ?: 22.sp,
            fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onBackground)
        Spacer(Modifier.width(4.dp))
        Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(18.dp),
            tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}
