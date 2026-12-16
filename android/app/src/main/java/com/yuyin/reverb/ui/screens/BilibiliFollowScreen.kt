package com.yuyin.reverb.ui.screens

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.model.Episode
import com.yuyin.reverb.data.remote.BilibiliSource
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.util.QrCode
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * 「B 站关注」全屏弹层(1.1.4):扫码登录 → 关注动态 / 关注列表 → 点 UP 看投稿。
 *
 * 三条产品口径:
 *  1. **登录只用于拉关注列表与动态**;UP 主投稿靠 WBI 签名匿名就能拿(见 `BilibiliWbi`),
 *     所以没登录也能通过搜索/UP 主页听,登录只解锁「我关注的人」。
 *  2. **凭证只存本机**(`BilibiliAuthStore`),退出登录即删文件。
 *  3. 播放复用现有 `PlayerController.playOrToggle(ep, list)`,视频条目走 `bilibili://video/…`
 *     伪地址,播放前由 `resolvePlayback` 解析。
 */
@Composable
fun BilibiliFollowDialog(onDismiss: () -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val auth by container.bilibiliAuthStore.auth.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()

    var qr by remember { mutableStateOf<BilibiliSource.QrLogin?>(null) }
    var qrState by remember { mutableStateOf<BilibiliSource.QrPoll.State?>(null) }
    var qrError by remember { mutableStateOf(false) }
    var feed by remember { mutableStateOf<List<Episode>>(emptyList()) }
    var following by remember { mutableStateOf<List<BilibiliSource.BiliUser>>(emptyList()) }
    var loading by remember { mutableStateOf(false) }
    var tab by remember { mutableStateOf(0) }
    var selectedUp by remember { mutableStateOf<BilibiliSource.BiliUser?>(null) }
    var upVideos by remember { mutableStateOf<List<Episode>>(emptyList()) }
    var upLoading by remember { mutableStateOf(false) }
    // 1.1.5:登录方式 0=扫码 1=短信。Android 是手机端,默认短信(扫码需要第二台设备)。
    var loginTab by remember { mutableStateOf(1) }

    // 登录态一变就重载两块数据(退出登录时清空)。
    LaunchedEffect(auth) {
        selectedUp = null
        upVideos = emptyList()
        if (auth == null) {
            feed = emptyList()
            following = emptyList()
        } else {
            loading = true
            feed = runCatching { container.repository.bilibili.fetchFollowingFeed() }.getOrDefault(emptyList())
            following = runCatching { container.repository.bilibili.fetchFollowings(1)?.users }.getOrNull() ?: emptyList()
            loading = false
        }
    }

    // 轮询二维码:2 秒一次,直到成功 / 过期 / 出错。登录成功后 auth 变化会重启本效应并自然退出。
    LaunchedEffect(qr?.qrcodeKey, auth) {
        val key = qr?.qrcodeKey ?: return@LaunchedEffect
        if (auth != null) return@LaunchedEffect
        while (true) {
            delay(2000)
            val r = container.repository.bilibili.qrcodePoll(key)
            qrState = r.state
            if (r.state == BilibiliSource.QrPoll.State.SUCCESS) {
                qr = null
                break
            }
            if (r.state == BilibiliSource.QrPoll.State.EXPIRED || r.state == BilibiliSource.QrPoll.State.ERROR) break
        }
    }

    // 选中 UP 后拉他的一页投稿(匿名 + WBI 签名)。
    LaunchedEffect(selectedUp) {
        val up = selectedUp ?: return@LaunchedEffect
        upLoading = true
        upVideos = runCatching { container.repository.bilibili.fetchUpVideos(up.mid, 1) }.getOrDefault(emptyList())
        upLoading = false
    }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(
            modifier = Modifier
                .fillMaxWidth(0.94f)
                .fillMaxHeight(0.86f),
            shape = RoundedCornerShape(20.dp),
            color = MaterialTheme.colorScheme.surface
        ) {
            Column(Modifier.fillMaxSize().padding(16.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (selectedUp != null) {
                        IconButton(onClick = { selectedUp = null }) {
                            Icon(Icons.Rounded.ArrowBack, contentDescription = stringResource(R.string.bili_back))
                        }
                    }
                    Text(
                        text = selectedUp?.uname ?: stringResource(R.string.bili_follow_title),
                        style = MaterialTheme.typography.titleMedium,
                        modifier = Modifier.weight(1f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = null)
                    }
                }

                when {
                    auth == null -> {
                        TabRow(selectedTabIndex = loginTab) {
                            Tab(selected = loginTab == 0, onClick = { loginTab = 0 }) {
                                Text(stringResource(R.string.bili_login_scan_tab), Modifier.padding(8.dp))
                            }
                            Tab(selected = loginTab == 1, onClick = { loginTab = 1 }) {
                                Text(stringResource(R.string.bili_login_sms_tab), Modifier.padding(8.dp))
                            }
                        }
                        if (loginTab == 0) {
                            LoginPane(
                                qr = qr,
                                qrState = qrState,
                                qrError = qrError,
                                onScan = {
                                    scope.launch {
                                        qrError = false
                                        qrState = null
                                        val g = runCatching { container.repository.bilibili.qrcodeGenerate() }.getOrNull()
                                        if (g == null) qrError = true else qr = g
                                    }
                                }
                            )
                        } else {
                            SmsLoginPane(onSuccess = { loginTab = 0 })
                        }
                    }
                    selectedUp != null -> {
                        if (upLoading) CenterSpinner()
                        else if (upVideos.isEmpty()) EmptyText(stringResource(R.string.bili_up_empty))
                        else EpisodeList(upVideos)
                    }
                    else -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = auth?.uname?.ifBlank { auth?.mid.orEmpty() }.orEmpty(),
                                style = MaterialTheme.typography.bodyMedium,
                                modifier = Modifier.weight(1f)
                            )
                            TextButton(onClick = { container.bilibiliAuthStore.clear() }) {
                                Text(stringResource(R.string.bili_logout))
                            }
                        }
                        TabRow(selectedTabIndex = tab) {
                            Tab(selected = tab == 0, onClick = { tab = 0 },
                                text = { Text(stringResource(R.string.bili_tab_feed)) })
                            Tab(selected = tab == 1, onClick = { tab = 1 },
                                text = { Text(stringResource(R.string.bili_tab_following)) })
                        }
                        if (loading) {
                            CenterSpinner()
                        } else if (tab == 0) {
                            if (feed.isEmpty()) EmptyText(stringResource(R.string.bili_feed_empty))
                            else EpisodeList(feed)
                        } else {
                            if (following.isEmpty()) EmptyText(stringResource(R.string.bili_following_empty))
                            else LazyColumn(Modifier.fillMaxSize()) {
                                items(following, key = { it.mid }) { u ->
                                    Column(
                                        Modifier
                                            .fillMaxWidth()
                                            .clickable { selectedUp = u }
                                            .padding(vertical = 10.dp)
                                    ) {
                                        Text(u.uname, style = MaterialTheme.typography.bodyMedium)
                                        if (u.sign.isNotBlank()) {
                                            Text(
                                                u.sign,
                                                style = MaterialTheme.typography.bodySmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun LoginPane(
    qr: BilibiliSource.QrLogin?,
    qrState: BilibiliSource.QrPoll.State?,
    qrError: Boolean,
    onScan: () -> Unit
) {
    Column(
        modifier = Modifier.fillMaxSize().padding(top = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(stringResource(R.string.bili_login_title), style = MaterialTheme.typography.titleMedium)
        Spacer(Modifier.height(8.dp))
        Text(
            stringResource(R.string.bili_login_desc),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center
        )
        Spacer(Modifier.height(20.dp))
        val current = qr
        if (current != null) {
            QrImage(current.url)
            Spacer(Modifier.height(12.dp))
            val hint = when (qrState) {
                BilibiliSource.QrPoll.State.SCANNED -> stringResource(R.string.bili_login_scanned)
                BilibiliSource.QrPoll.State.EXPIRED -> stringResource(R.string.bili_login_expired)
                BilibiliSource.QrPoll.State.ERROR -> stringResource(R.string.bili_login_failed)
                else -> stringResource(R.string.bili_login_waiting)
            }
            Text(hint, style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center)
            TextButton(onClick = onScan) { Text(stringResource(R.string.bili_login_refresh)) }
        } else {
            Button(onClick = onScan) { Text(stringResource(R.string.bili_login_scan)) }
            if (qrError) {
                Spacer(Modifier.height(8.dp))
                Text(
                    stringResource(R.string.bili_login_failed),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.error
                )
            }
        }
    }
}

@Composable
private fun EpisodeList(list: List<Episode>) {
    LazyColumn(Modifier.fillMaxSize()) {
        // 不用 id 做 key:动态流里同一条视频可能被不同 UP 转发,id 会重复,重复 key 会崩。
        items(list) { ep ->
            Column(
                Modifier
                    .fillMaxWidth()
                    .clickable { PlayerController.playOrToggle(ep, list) }
                    .padding(vertical = 10.dp)
            ) {
                Text(ep.title, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (ep.podcastTitle.isNotBlank()) {
                        Text(
                            ep.podcastTitle,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    if (ep.pubDate.isNotBlank()) {
                        Spacer(Modifier.width(8.dp))
                        Text(
                            ep.pubDate,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun CenterSpinner() {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { CircularProgressIndicator() }
}

@Composable
private fun EmptyText(text: String) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun QrImage(text: String) {
    val bitmap = remember(text) { qrBitmap(text, 640) }
    if (bitmap != null) {
        Image(
            bitmap = bitmap.asImageBitmap(),
            contentDescription = stringResource(R.string.bili_login_scan),
            modifier = Modifier.size(220.dp)
        )
    }
}

/** 把 QR 矩阵画成白底黑块的位图,四周留 4 格静区(少了静区扫码器认不出)。 */
private fun qrBitmap(text: String, px: Int): Bitmap? {
    val m = runCatching { QrCode.encode(text) }.getOrNull() ?: return null
    val quiet = 4
    val total = m.size + quiet * 2
    val cell = (px / total).coerceAtLeast(1)
    val side = cell * total
    val bmp = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    canvas.drawColor(android.graphics.Color.WHITE)
    val paint = Paint().apply {
        color = android.graphics.Color.BLACK
        style = Paint.Style.FILL
    }
    for (y in 0 until m.size) for (x in 0 until m.size) {
        if (m.at(x, y)) {
            val left = (x + quiet) * cell.toFloat()
            val top = (y + quiet) * cell.toFloat()
            canvas.drawRect(left, top, left + cell, top + cell, paint)
        }
    }
    return bmp
}
