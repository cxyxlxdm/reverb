package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.background
import androidx.compose.ui.draw.clip
import androidx.compose.material.icons.Icons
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
import androidx.compose.ui.text.style.TextAlign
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
        IconButton(onClick = onBack) {
            Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = stringResource(R.string.a11y_back))
        }
        Spacer(Modifier.width(4.dp))
        Text(
            title,
            style = MaterialTheme.typography.titleLarge,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onBackground,
            modifier = Modifier.weight(1f)
        )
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
    titleSizeSp: Float? = null
) {
    Column(
        Modifier
            .fillMaxWidth()
            .padding(start = 20.dp, end = 12.dp, top = 12.dp, bottom = 8.dp)
    ) {
        // 动作键只与标题行对中 —— 副标题若参与居中,有无副标题的两页(发现/音阁)
        // 动作键会差出一个副标题的高度,随机电台与设置按钮就不在同一条水平线上了。
        // 标题 weight(1f) 把行撑满、动作键自然贴右缘;不能用 fill=false + Spacer,
        // 那会让整行退成包裹宽度(Row 不再填满,动作键悬在半路)。
        // 固定标题行高度:三页的 action 槽大小不同(发现 48dp 圆钮、音阁 IconButton、
        // 电台没有),Row 若按内容自适应,标题会随 action 高低上下跳。48dp 与那颗圆钮同高。
        Row(
            verticalAlignment = androidx.compose.ui.Alignment.CenterVertically,
            modifier = Modifier.height(48.dp)
        ) {
            Text(
                title,
                style = MaterialTheme.typography.headlineMedium,
                fontSize = titleSizeSp?.sp ?: MaterialTheme.typography.headlineMedium.fontSize,
                fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onBackground,
                modifier = Modifier.weight(1f)
            )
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
        // 1.1.6:副标题位**恒占一行**(没有副标题的页面放一个不换行空格)。
        // 原先没有副标题的页面整块高度少约 32dp,切 tab 时下方搜索框/列表整体上下跳;
        // 固定高度后 发现/电台/音阁 三页的标题区完全对齐,切换不再跳动。
        Spacer(Modifier.height(12.dp))
        Text(
            subtitle?.takeIf { it.isNotBlank() } ?: "\u00A0",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.secondary,
            maxLines = 1
        )
    }
}
