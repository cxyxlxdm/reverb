package com.yuyin.reverb.ui.screens

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.foundation.Image
import androidx.activity.compose.BackHandler
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import androidx.compose.foundation.clickable
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.LazyListState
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
internal fun MusicSearchField(value: String, change: (String) -> Unit, hint: Int, search: () -> Unit) {
    OutlinedTextField(
        value, change, Modifier.fillMaxWidth(), singleLine = true, shape = RoundedCornerShape(24.dp),
        placeholder = { Text(stringResource(hint), maxLines = 1, overflow = TextOverflow.Ellipsis) },
        leadingIcon = {
            IconButton(search, enabled = value.isNotBlank()) {
                Icon(Icons.Rounded.Search, stringResource(R.string.online_music_search))
            }
        },
        trailingIcon = {
            if (value.isNotEmpty()) IconButton({ change("") }) {
                Icon(Icons.Rounded.Close, stringResource(R.string.action_clear))
            }
        },
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        keyboardActions = KeyboardActions(onSearch = { search() })
    )
}

internal class SearchPage<T> {
    var query by mutableStateOf("")
    var results by mutableStateOf(emptyList<T>())
    var message by mutableIntStateOf(0)
    var busy by mutableStateOf(false)
    var job: Job? = null
    val scroll = LazyListState()

    fun edit(text: String) {
        job?.cancel()
        query = text.take(4096)
        results = emptyList()
        message = 0
        busy = false
    }

    fun search(scope: CoroutineScope, load: () -> List<T>) {
        job?.cancel()
        message = 0
        busy = true
        results = emptyList()
        job = scope.launch {
            try {
                val found = withContext(Dispatchers.IO) { load() }
                ensureActive()
                results = found
                if (found.isEmpty()) message = R.string.lib_music_empty
                scroll.scrollToItem(0)
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                if (isActive) message = R.string.online_music_error
            } finally {
                if (isActive) busy = false
            }
        }
    }
}

// 全屏播放器会移出主页面的组合树。结果只驻留导航栈内存，退出音乐时清空，避免塞入 Bundle。
internal class MusicBrowseModel : ViewModel() {
    val audius = SearchPage<OnlineSong>()
    val cloud = SearchPage<NeteaseSong>()
    var netEase by mutableStateOf(false)

    fun reset() {
        audius.edit("")
        cloud.edit("")
        netEase = false
    }
}

@Composable
internal fun OnlineMusicPanel(model: MusicBrowseModel, visible: Boolean, onBack: () -> Unit, select: (Boolean) -> Unit) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val netease = container.neteaseSource
    val audius = model.audius
    val cloud = model.cloud
    var netEase by model::netEase
    val scope = model.viewModelScope
    val focus = LocalFocusManager.current
    if (!visible) {
        MusicTabs(false, select) {}
        return
    }
    val auth by container.neteaseAuthStore.auth.collectAsState()
    var login by remember { mutableStateOf(false) }
    var accountMenu by remember { mutableStateOf(false) }
    var sourceMenu by remember { mutableStateOf(false) }
    val page = if (netEase) cloud else audius

    fun submit(input: String) {
        val term = input.trim()
        if (term.isEmpty()) return
        focus.clearFocus()
        val link = term.contains("://")
        if (link && !netEase) {
            audius.edit("")
            netEase = true
            cloud.edit(term)
        }
        if (netEase) {
            val links = if (link) OnlineMusic.netEaseLinks(term) else emptyList()
            if (link && links.isEmpty()) {
                cloud.message = R.string.online_music_bad
                return
            }
            cloud.search(scope) {
                if (!link) netease.search(term)
                else links.flatMap {
                    if (it.song) listOfNotNull(netease.song(it.id)) else netease.playlist(it.id)
                }.distinctBy { it.id }
            }
        } else audius.search(scope) { OnlineMusic.search(term) }
    }

    if (login) {
        BackHandler { login = false }
        NeteaseLogin(netease) { login = false }
        return
    }
    TopBar(stringResource(R.string.lib_music), onBack) {
        if (netEase) {
            val account = auth
            if (account == null) {
                TextButton({ focus.clearFocus(); login = true }) {
                    Icon(Icons.Rounded.QrCode, null, Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(stringResource(R.string.music_login))
                }
            } else Box {
                TextButton({ accountMenu = true }) {
                    Icon(Icons.Rounded.AccountCircle, stringResource(R.string.online_music_net))
                    if (account.nickname.isNotBlank()) {
                        Spacer(Modifier.width(6.dp))
                        Text(account.nickname, Modifier.widthIn(max = 112.dp), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
                DropdownMenu(accountMenu, { accountMenu = false }) {
                    DropdownMenuItem({ Text(stringResource(R.string.online_music_login_out)) },
                        { accountMenu = false; container.neteaseAuthStore.clear() })
                }
            }
        }
    }
    val cloudName = stringResource(R.string.online_music_net)
    MusicTabs(true, select) {
        Box {
            TextButton({ sourceMenu = true }) {
                Text(if (netEase) cloudName else "Audius")
                Icon(Icons.Rounded.KeyboardArrowDown, stringResource(R.string.music_source))
            }
            DropdownMenu(sourceMenu, { sourceMenu = false }) {
                Text(stringResource(R.string.music_source), Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                    style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                for (source in listOf(false, true)) {
                    DropdownMenuItem(text = { Text(if (source) cloudName else "Audius") },
                        trailingIcon = { if (netEase == source) Icon(Icons.Rounded.Check, null) },
                        onClick = { sourceMenu = false; focus.clearFocus(); netEase = source })
                }
            }
        }
    }
    val playing by PlayerController.isPlaying.collectAsState()
    val episode by PlayerController.current.collectAsState()
    Column(Modifier.padding(horizontal = 20.dp).imePadding()) {
        MusicSearchField(page.query, { page.edit(it) },
            if (netEase) R.string.music_paste else R.string.lib_music_find) { submit(page.query) }
        val genres = listOf("华语", "国风", "Jazz", "Indie", "R&B", "Rock", "Piano", "Pop")
        fun explore(term: String) { page.edit(term); submit(term) }
        key(netEase) {
            if (!page.busy && page.results.isEmpty() && page.message == 0) {
                val colors = MaterialTheme.colorScheme
                val symbols = listOf(Icons.Rounded.Mic, Icons.Rounded.Spa, Icons.Rounded.GraphicEq,
                    Icons.Rounded.Headphones, Icons.Rounded.Equalizer, Icons.Rounded.Bolt,
                    Icons.Rounded.Piano, Icons.Rounded.MusicNote)
                Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom = LocalGlassBottomPad.current + 16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(stringResource(R.string.music_genres), Modifier.padding(top = 22.dp, bottom = 2.dp),
                        style = MaterialTheme.typography.titleMedium)
                    for (pair in genres.indices.chunked(2)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            for (i in pair) Surface(onClick = { explore(genres[i]) }, modifier = Modifier.weight(1f),
                                color = colors.primary.copy(alpha = .08f), shape = RoundedCornerShape(16.dp)) {
                                Row(Modifier.padding(horizontal = 16.dp).heightIn(min = 64.dp),
                                    verticalAlignment = Alignment.CenterVertically) {
                                    Text(genres[i], Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                                    Icon(symbols[i], null, tint = colors.primary.copy(alpha = .75f))
                                }
                            }
                        }
                    }
                    if (netEase) Text(stringResource(R.string.online_music_limit), style = MaterialTheme.typography.bodySmall,
                        color = colors.onSurfaceVariant, modifier = Modifier.padding(top = 4.dp))
                }
                return
            }
            MusicFilters(genres, page.query, choose = ::explore)
        }
        if (page.busy) LinearProgressIndicator(Modifier.fillMaxWidth())
        if (page.message != 0) {
            Text(stringResource(page.message), Modifier.padding(vertical = 12.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (page.message == R.string.online_music_error) {
                TextButton({ submit(page.query) }) { Text(stringResource(R.string.action_retry)) }
            }
        }
        LazyColumn(Modifier.weight(1f), state = page.scroll,
            contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 24.dp)) {
            if (netEase) itemsIndexed(cloud.results, key = { _, song -> "n" + song.id }) { index, song ->
                val active = episode?.id == "netease-track:" + song.id
                SongRow(index, song.title, song.artist, song.seconds, active, playing) {
                    if (active) PlayerController.togglePlayPause()
                    else PlayerController.playQueue(cloud.results.map(netease::episode), index, "music")
                }
            } else itemsIndexed(audius.results, key = { _, song -> "a" + song.id }) { index, song ->
                val active = episode?.id == "audius-track:" + song.id
                SongRow(index, song.title, song.artist, song.seconds, active, playing) {
                    if (active) PlayerController.togglePlayPause()
                    else PlayerController.playQueue(audius.results.map(OnlineMusic::episode), index, "music")
                }
            }
        }
    }
}

@Composable
private fun SongRow(index: Int, title: String, artist: String, seconds: Int,
                    active: Boolean, playing: Boolean, play: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Row(Modifier.fillMaxWidth().clickable(onClick = play).padding(vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically) {
        MusicIndex(index, active, playing)
        Column(Modifier.weight(1f).padding(end = 12.dp)) {
            Text(title, maxLines = 1, overflow = TextOverflow.Ellipsis,
                color = if (active) colors.primary else colors.onSurface)
            Text(artist, style = MaterialTheme.typography.bodySmall,
                color = colors.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (seconds > 0) Text("%d:%02d".format(seconds / 60, seconds % 60),
            style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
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
    TopBar(stringResource(R.string.online_music_login), close)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp)
        .padding(bottom = LocalGlassBottomPad.current + 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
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
