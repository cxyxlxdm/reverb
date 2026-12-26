package com.yuyin.reverb.ui.screens

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.remote.NeteaseSong
import com.yuyin.reverb.data.remote.NeteaseSource
import com.yuyin.reverb.data.remote.OnlineMusic
import com.yuyin.reverb.data.remote.OnlineSong
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.util.QrCode
import kotlinx.coroutines.*

@Composable
fun OnlineMusicDialog(initial: String, close: () -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val netease = container.neteaseSource
    val auth by container.neteaseAuthStore.auth.collectAsState()
    var netEase by remember { mutableStateOf(false) }
    var keyword by remember { mutableStateOf(initial) }
    var songs by remember { mutableStateOf(emptyList<OnlineSong>()) }
    var netSongs by remember { mutableStateOf(emptyList<NeteaseSong>()) }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableIntStateOf(0) }
    var login by remember { mutableStateOf(false) }
    var nowPlaying by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val nativePlaying by PlayerController.isPlaying.collectAsState()
    val current by PlayerController.current.collectAsState()
    val back: () -> Unit = {
        when {
            login -> login = false
            nowPlaying -> nowPlaying = false
            else -> close()
        }
    }
    fun submit() {
        if (busy) return
        focus.clearFocus(force = true)
        val term = keyword.trim()
        if (term.isEmpty()) return
        // 从 Audius 页直接粘贴网易云链接时自动切到网易云，保持上一版入口的路径。
        if (!netEase && term.contains("://")) netEase = true
        busy = true
        message = 0
        if (netEase) {
            netSongs = emptyList()
            scope.launch {
                try {
                    netSongs = withContext(Dispatchers.IO) {
                        if (term.contains("://")) {
                            val links = OnlineMusic.netEaseLinks(term)
                            if (links.isEmpty()) {
                                message = R.string.online_music_bad
                                emptyList()
                            } else links.flatMap { link ->
                                if (link.song) listOfNotNull(netease.song(link.id)) else netease.playlist(link.id)
                            }
                        } else netease.search(term)
                    }
                    if (netSongs.isEmpty() && message == 0) message = R.string.lib_music_empty
                    if (term.contains("://") && netSongs.isNotEmpty()) keyword = ""
                } catch (e: CancellationException) { throw e }
                catch (_: Exception) { message = R.string.online_music_error }
                finally { busy = false }
            }
        } else {
            songs = emptyList()
            scope.launch {
                try {
                    songs = withContext(Dispatchers.IO) { OnlineMusic.search(term) }
                    if (songs.isEmpty()) message = R.string.lib_music_empty
                } catch (e: CancellationException) { throw e }
                catch (_: Exception) { message = R.string.online_music_error }
                finally { busy = false }
            }
        }
    }
    fun switchSource() {
        if (busy) return
        netEase = !netEase
        message = 0
        songs = emptyList()
        netSongs = emptyList()
        // 切回 Audius 时不要把网易云链接再自动切回来；让用户自己改搜索词。
        if (keyword.isNotBlank() && (netEase || !keyword.contains("://"))) submit()
    }

    LaunchedEffect(Unit) { submit() }

    Dialog(onDismissRequest = back, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().padding(horizontal = 16.dp)) {
                val episode = current
                if (login) {
                    NeteaseLogin(netease) { login = false }
                } else if (nowPlaying && episode != null && episode.isOnlineMusic) {
                    TopBar(stringResource(R.string.online_music_title), { nowPlaying = false })
                    MusicNowPlaying(episode) { nowPlaying = false }
                } else {
                    TopBar(stringResource(R.string.online_music_title), back) {
                        TextButton(close) { Text(stringResource(R.string.lib_music_done)) }
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(if (netEase) stringResource(R.string.online_music_net) else "Audius", style = MaterialTheme.typography.titleMedium,
                            modifier = Modifier.weight(1f))
                        TextButton({ switchSource() }, enabled = !busy) {
                            Icon(if (netEase) Icons.Rounded.Headphones else Icons.Rounded.Link, null)
                            Text(if (netEase) "Audius" else stringResource(R.string.online_music_net))
                            Icon(if (netEase) Icons.Rounded.SwapHoriz else Icons.Rounded.SwapHoriz, null)
                        }
                    }
                    if (netEase) {
                        Text(stringResource(R.string.online_music_limit), style = MaterialTheme.typography.bodySmall)
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            val account = auth
                            if (account == null) {
                                TextButton({ login = true }) { Text(stringResource(R.string.online_music_login)) }
                            } else {
                                Text(account.nickname.ifBlank { stringResource(R.string.online_music_net) }, Modifier.weight(1f),
                                    style = MaterialTheme.typography.bodySmall)
                                TextButton({ container.neteaseAuthStore.clear() }) {
                                    Text(stringResource(R.string.online_music_login_out))
                                }
                            }
                        }
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        OutlinedTextField(keyword, {
                            keyword = it.take(4096)
                            message = 0
                        }, Modifier.weight(1f), enabled = !busy, singleLine = true, shape = RoundedCornerShape(16.dp),
                            placeholder = {
                                Text(stringResource(if (netEase) R.string.online_music_paste else R.string.lib_music_find), maxLines = 1)
                            },
                            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                            keyboardActions = KeyboardActions(onSearch = { submit() }))
                        FilledIconButton({ submit() }, enabled = !busy && keyword.isNotBlank()) {
                            Icon(Icons.Rounded.Search, stringResource(R.string.online_music_search))
                        }
                    }
                    if (!netEase) {
                        Row(Modifier.horizontalScroll(rememberScrollState()).padding(vertical = 6.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            for (term in listOf("华语", "国风", "Jazz", "Indie", "R&B", "Rock", "Piano")) {
                                FilterChip(keyword == term, { keyword = term; submit() }, { Text(term) }, enabled = !busy)
                            }
                        }
                    }
                    if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
                    if (message != 0) Text(stringResource(message), Modifier.padding(vertical = 10.dp))
                    if (episode?.isOnlineMusic == true) {
                        Surface(Modifier.fillMaxWidth().padding(vertical = 6.dp), shape = RoundedCornerShape(14.dp),
                            color = MaterialTheme.colorScheme.secondaryContainer) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(episode.title, Modifier.weight(1f).clickable { nowPlaying = true }.padding(14.dp),
                                    maxLines = 1, overflow = TextOverflow.Ellipsis)
                                IconButton({ PlayerController.togglePlayPause() }) {
                                    Icon(if (nativePlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                        stringResource(if (nativePlaying) R.string.a11y_pause else R.string.a11y_play))
                                }
                                IconButton({ PlayerController.next() }) {
                                    Icon(Icons.Rounded.SkipNext, stringResource(R.string.a11y_next))
                                }
                            }
                        }
                    }
                    LazyColumn(Modifier.weight(1f)) {
                        if (netEase) items(netSongs, key = { it.id }) { song ->
                            val active = episode?.id == "netease-track:" + song.id
                            SongRow(song.title, song.artist, song.seconds, active && nativePlaying, {
                                if (active) PlayerController.togglePlayPause()
                                else PlayerController.playQueue(netSongs.map(netease::episode), netSongs.indexOf(song), "music")
                            })
                        } else items(songs, key = { it.id }) { song ->
                            val active = episode?.id == "audius-track:" + song.id
                            SongRow(song.title, song.artist, song.seconds, active && nativePlaying, {
                                if (active) PlayerController.togglePlayPause()
                                else PlayerController.playQueue(songs.map(OnlineMusic::episode), songs.indexOf(song), "music")
                            })
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun SongRow(title: String, artist: String, seconds: Int, playing: Boolean, play: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = play).padding(vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Icon(if (playing) Icons.Rounded.Equalizer else Icons.Rounded.PlayArrow, null,
            Modifier.size(40.dp).background(MaterialTheme.colorScheme.primaryContainer, RoundedCornerShape(12.dp)).padding(9.dp),
            tint = MaterialTheme.colorScheme.onPrimaryContainer)
        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
            Text(title, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(artist, style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
        }
        Text("%d:%02d".format(seconds / 60, seconds % 60), style = MaterialTheme.typography.bodySmall)
    }
}

/**
 * 网易云扫码登录。二维码内容只包含官方登录链接与一次性的 key，不读取网页。
 * 扫码成功后服务端下发的登录 Cookie 交给 [NeteaseSource] 对应的本地账本；
 * 这里只轮询状态，不保存密码，也不调用收藏等写接口。
 */
@Composable
private fun NeteaseLogin(netease: NeteaseSource, close: () -> Unit) {
    var key by remember { mutableStateOf<String?>(null) }
    var status by remember { mutableIntStateOf(0) }
    var nonce by remember { mutableIntStateOf(0) }
    var failed by remember { mutableStateOf(false) }
    LaunchedEffect(nonce) {
        failed = false
        status = 0
        key = null
        val k = withContext(Dispatchers.IO) { runCatching { netease.qrKey() }.getOrNull() }
        if (k == null) { failed = true; return@LaunchedEffect }
        key = k
        while (isActive) {
            val state = withContext(Dispatchers.IO) { runCatching { netease.qrCheck(k) }.getOrNull() }
            if (state == null) { failed = true; break }
            status = state.code
            when (state.code) {
                800 -> break
                803 -> { close(); break }
            }
            delay(2500)
        }
    }
    Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
        TopBar(stringResource(R.string.online_music_login), close) {
            TextButton(close) { Text(stringResource(R.string.lib_music_cancel)) }
        }
        Spacer(Modifier.height(24.dp))
        val content = key?.let { "https://music.163.com/login?codekey=$it" }
        if (failed) {
            Text(stringResource(R.string.online_music_error))
        } else if (content == null) {
            CircularProgressIndicator()
        } else {
            val bitmap = remember(content) { qrBitmap(content, 640) }
            if (bitmap != null) Image(bitmap.asImageBitmap(), stringResource(R.string.online_music_login),
                Modifier.size(240.dp))
        }
        Spacer(Modifier.height(18.dp))
        Text(stringResource(R.string.online_music_scan), style = MaterialTheme.typography.bodyMedium)
        Spacer(Modifier.height(8.dp))
        Text(stringResource(when (status) {
            800 -> R.string.online_music_scan_expired
            802 -> R.string.online_music_scan_done
            else -> R.string.online_music_login_tip
        }), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        if (status == 800 || failed) {
            TextButton({ nonce++ }) { Text(stringResource(R.string.online_music_login)) }
        }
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
