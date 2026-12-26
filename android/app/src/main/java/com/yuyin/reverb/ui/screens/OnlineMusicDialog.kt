package com.yuyin.reverb.ui.screens

import android.annotation.SuppressLint
import android.webkit.*
import androidx.compose.foundation.clickable
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.yuyin.reverb.R
import com.yuyin.reverb.data.remote.OnlineMusic
import com.yuyin.reverb.data.remote.OnlineSong
import com.yuyin.reverb.playback.PlayerController
import kotlinx.coroutines.*

@Composable
fun OnlineMusicDialog(initial: String, close: () -> Unit) {
    var netEase by remember { mutableStateOf(false) }
    var keyword by remember { mutableStateOf(initial) }
    var link by remember { mutableStateOf("") }
    var songs by remember { mutableStateOf(emptyList<OnlineSong>()) }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableIntStateOf(0) }
    var url by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val nativePlaying by PlayerController.isPlaying.collectAsState()
    LaunchedEffect(nativePlaying) { if (nativePlaying) url = null }
    androidx.lifecycle.compose.LifecycleEventEffect(androidx.lifecycle.Lifecycle.Event.ON_STOP) { url = null }
    var nowPlaying by remember { mutableStateOf(false) }
    val current by PlayerController.current.collectAsState()
    val back: () -> Unit = {
        when {
            nowPlaying -> nowPlaying = false
            url != null -> url = null
            netEase -> netEase = false
            else -> close()
        }
    }
    fun open(player: String) {
        PlayerController.pauseIfPlaying()
        message = 0
        url = player
    }
    fun submit() {
        if (busy) return
        focus.clearFocus()
        if (netEase) {
            val valid = OnlineMusic.netEaseURL(link)
            if (valid == null) message = R.string.online_music_bad else open(valid)
            return
        }
        val term = keyword.trim()
        if (term.isEmpty()) return
        if (term.contains("://")) {
            netEase = true
            link = term
            keyword = ""
            message = if (OnlineMusic.netEaseURL(term) == null) R.string.online_music_bad else 0
            return
        }
        busy = true
        songs = emptyList()
        message = 0
        scope.launch {
            try {
                songs = withContext(Dispatchers.IO) { OnlineMusic.search(term) }
                if (songs.isEmpty()) message = R.string.lib_music_empty
            } catch (e: CancellationException) { throw e }
            catch (_: Exception) { message = R.string.online_music_error }
            finally { busy = false }
        }
    }

    LaunchedEffect(Unit) { submit() }

    Dialog(onDismissRequest = back, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().padding(horizontal = 16.dp)) {
                val episode = current
                if (nowPlaying && episode != null && episode.isOnlineMusic) {
                    MusicNowPlaying(episode) { nowPlaying = false }
                } else {
                    TopBar(stringResource(R.string.online_music_title), back) {
                        TextButton(close) { Text(stringResource(R.string.lib_music_done)) }
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Audius", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                        TextButton({ netEase = !netEase; message = 0; url = null }, enabled = !busy) {
                            Icon(Icons.Rounded.Link, null)
                            Text(stringResource(R.string.online_music_net))
                            Icon(if (netEase) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore, null)
                        }
                    }
                    if (netEase) {
                        Text(stringResource(R.string.online_music_limit), style = MaterialTheme.typography.bodySmall)
                        val target = url
                        if (target != null) {
                            OnlinePlayer(target, Modifier.fillMaxWidth().heightIn(max = if ("type=2" in target) 100.dp else 280.dp))
                            TextButton({ url = null }) { Text(stringResource(R.string.online_music_close)) }
                        }
                    }
                    if (url == null) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            OutlinedTextField(if (netEase) link else keyword, {
                                if (netEase) link = it.take(2048) else keyword = it.take(if (it.contains("://")) 2048 else 120)
                                message = 0
                            }, Modifier.weight(1f), enabled = !busy, singleLine = true, shape = RoundedCornerShape(16.dp),
                                placeholder = { Text(stringResource(if (netEase) R.string.online_music_link else R.string.lib_music_find), maxLines = 1) },
                                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                                keyboardActions = KeyboardActions(onSearch = { submit() }))
                            FilledIconButton({ submit() }, enabled = !busy && (if (netEase) link else keyword).isNotBlank()) {
                                Icon(if (netEase) Icons.Rounded.PlayArrow else Icons.Rounded.Search,
                                    stringResource(if (netEase) R.string.online_music_open else R.string.online_music_search))
                            }
                        }
                    }
                    if (!netEase) {
                        Row(Modifier.horizontalScroll(rememberScrollState()).padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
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
                                IconButton({ PlayerController.next() }) { Icon(Icons.Rounded.SkipNext, stringResource(R.string.a11y_next)) }
                            }
                        }
                    }
                    LazyColumn(Modifier.weight(1f)) {
                        items(songs, key = { it.id }) { song ->
                            val active = episode?.id == "audius-track:" + song.id
                            Row(Modifier.fillMaxWidth().clickable {
                                url = null
                                netEase = false
                                if (active) PlayerController.togglePlayPause()
                                else PlayerController.playQueue(songs.map(OnlineMusic::episode), songs.indexOf(song), "music")
                            }.padding(vertical = 11.dp), verticalAlignment = Alignment.CenterVertically) {
                                Icon(if (active && nativePlaying) Icons.Rounded.Equalizer else Icons.Rounded.PlayArrow, null,
                                    Modifier.size(40.dp).background(MaterialTheme.colorScheme.primaryContainer, RoundedCornerShape(12.dp)).padding(9.dp),
                                    tint = MaterialTheme.colorScheme.onPrimaryContainer)
                                Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                                    Text(song.title, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text(song.artist, style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
                                }
                                Text("%d:%02d".format(song.seconds / 60, song.seconds % 60), style = MaterialTheme.typography.bodySmall)
                            }
                        }
                    }
                }
            }
        }
    }
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun OnlinePlayer(url: String, modifier: Modifier) {
    var failed by remember { mutableStateOf(false) }
    var loading by remember { mutableStateOf(true) }
    Column(modifier) {
        if (failed) Text(stringResource(R.string.online_music_error))
        else {
            if (loading) LinearProgressIndicator(Modifier.fillMaxWidth())
            AndroidView(modifier = Modifier.fillMaxSize(), factory = { ctx ->
                WebView(ctx).apply {
                    // 部分旧设备在 Compose 弹窗里硬件合成 WebView 时会整页黑屏。
                    if (android.os.Build.VERSION.SDK_INT <= 32) setLayerType(android.view.View.LAYER_TYPE_SOFTWARE, null)
                    setBackgroundColor(android.graphics.Color.WHITE)
                    webChromeClient = object : WebChromeClient() {
                        override fun onJsAlert(view: WebView, target: String, message: String, result: JsResult): Boolean {
                            result.confirm()
                            failed = true
                            return true
                        }
                    }
                    settings.apply {
                        javaScriptEnabled = true
                        domStorageEnabled = true
                        allowFileAccess = false
                        allowContentAccess = false
                        mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                        mediaPlaybackRequiresUserGesture = true
                        cacheMode = WebSettings.LOAD_NO_CACHE
                    }
                    CookieManager.getInstance().setAcceptThirdPartyCookies(this, false)
                    webViewClient = object : WebViewClient() {
                        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                            request.url.scheme != "https" || (request.isForMainFrame && request.url.toString() != url)
                        override fun onPageFinished(view: WebView, target: String) {
                            loading = false
                            if (target != url) failed = true
                        }
                        override fun onReceivedError(view: WebView, req: WebResourceRequest, err: WebResourceError) {
                            if (req.isForMainFrame) failed = true
                        }
                        override fun onReceivedHttpError(view: WebView, req: WebResourceRequest, res: WebResourceResponse) {
                            if (req.isForMainFrame) failed = true
                        }
                    }
                    loadUrl(url)
                }
            }, onRelease = { it.stopLoading(); it.onPause(); it.destroy() })
        }
    }
}
