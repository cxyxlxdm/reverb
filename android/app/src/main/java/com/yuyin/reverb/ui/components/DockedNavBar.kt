package com.yuyin.reverb.ui.components

import android.os.SystemClock
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/**
 * Android 底部常驻导航栏(1.1.6)。
 *
 * 替换原先那颗「悬浮玻璃胶囊」:那是照鸿蒙 HdsTabs 抄的形态,但 Android 用户预期的是
 * Material 的**通栏底栏** —— 贴底、撑满整宽、连手势区一起铺底色,不再左右留缝浮在内容上。
 * 三格(发现 / 电台 / 音阁)等分;电台被关掉时只剩两格。
 *
 * 用 Material3 [NavigationBar]:它自带 `windowInsets`(底部导航栏/手势区),
 * 高度与选中指示胶囊都是 Android 平台默认观感;配色显式收成本应用的 primary / onSurfaceVariant,
 * 否则会落回 M3 默认的紫色指示器。
 *
 * 双击当前格回顶的口径与旧 GlassNavBar 一致(两次点同一格、间隔 ≤ 320ms):
 * NavigationBarItem 的 onClick 在点已选中项时也会触发,所以在这里自己数。
 */
@Composable
fun DockedNavBar(
    tabs: List<GlassTabSpec>,
    selected: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
    onDoubleTap: (Int) -> Unit = {}
) {
    var lastTapIdx by remember { mutableIntStateOf(-1) }
    var lastTapAt by remember { mutableLongStateOf(0L) }
    val scheme = MaterialTheme.colorScheme
    Column(
        modifier
            .fillMaxWidth()
            .background(scheme.surface)
    ) {
        HorizontalDivider(
            thickness = 0.5.dp,
            color = scheme.outline.copy(alpha = 0.6f)
        )
        NavigationBar(
            containerColor = scheme.surface,
            tonalElevation = 0.dp,
            modifier = Modifier.fillMaxWidth()
        ) {
            tabs.forEachIndexed { i, tab ->
                val isSelected = i == selected
                NavigationBarItem(
                    selected = isSelected,
                    onClick = {
                        val now = SystemClock.uptimeMillis()
                        if (i == lastTapIdx && now - lastTapAt <= 320L) {
                            lastTapAt = 0L
                            lastTapIdx = -1
                            onDoubleTap(i)
                        } else {
                            lastTapAt = now
                            lastTapIdx = i
                            onSelect(i)
                        }
                    },
                    icon = { Icon(tab.icon, contentDescription = tab.label) },
                    label = { Text(tab.label, maxLines = 1) },
                    colors = NavigationBarItemDefaults.colors(
                        selectedIconColor = scheme.primary,
                        selectedTextColor = scheme.primary,
                        indicatorColor = scheme.primary.copy(alpha = 0.16f),
                        unselectedIconColor = scheme.onSurfaceVariant,
                        unselectedTextColor = scheme.onSurfaceVariant
                    )
                )
            }
        }
    }
}
