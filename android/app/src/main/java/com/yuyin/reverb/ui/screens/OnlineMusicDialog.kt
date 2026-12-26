package com.yuyin.reverb.ui.screens

import android.annotation.SuppressLint
import android.webkit.*
import androidx.compose.foundation.clickable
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
fun OnlineMusicDialog(close: () -> Unit) {
    var netEase by remember { mutableStateOf(false) }
    var keyword by remember { mutableStateOf("") }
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
    val back: () -> Unit = { if (url != null) url = null else close() }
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

    Dialog(onDismissRequest = back, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().padding(horizontal = 16.dp)) {
                val player = url
                val source = if (netEase) stringResource(R.string.online_music_net) else "Audius"
                TopBar(if (player == null) stringResource(R.string.online_music_title) else source, back)
                if (player != null) {
                    Text(stringResource(R.string.online_music_limit), style = MaterialTheme.typography.bodySmall)
                    OnlinePlayer(player, Modifier.weight(1f).fillMaxWidth())
                    TextButton(back) { Text(stringResource(R.string.online_music_close)) }
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        FilterChip(!netEase, { netEase = false; message = 0 }, { Text("Audius") }, enabled = !busy)
                        FilterChip(netEase, { netEase = true; message = 0 }, { Text(stringResource(R.string.online_music_net)) }, enabled = !busy)
                    }
                    Text(stringResource(if (netEase) R.string.online_music_limit else R.string.online_music_info),
                        style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(vertical = 10.dp))
                    OutlinedTextField(if (netEase) link else keyword, {
                        if (netEase) link = it.take(2048) else keyword = it.take(if (it.contains("://")) 2048 else 120)
                        message = 0
                    }, Modifier.fillMaxWidth(), enabled = !busy, singleLine = true,
                        placeholder = { Text(stringResource(if (netEase) R.string.online_music_link else R.string.lib_music_find)) },
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                        keyboardActions = KeyboardActions(onSearch = { submit() }))
                    Button({ submit() }, Modifier.fillMaxWidth().padding(vertical = 8.dp),
                        enabled = !busy && (if (netEase) link else keyword).isNotBlank()) {
                        Text(stringResource(if (netEase) R.string.online_music_open else R.string.online_music_search))
                    }
                    if (!netEase && !busy && songs.isEmpty() && keyword.isBlank()) {
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            for (term in listOf("华语", "Jazz", "Indie")) {
                                SuggestionChip(onClick = { keyword = term; submit() }, label = { Text(term) })
                            }
                        }
                    }
                    if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
                    if (message != 0) Text(stringResource(message))
                    if (!netEase) LazyColumn {
                        items(songs, key = { it.id }) { song ->
                            Row(Modifier.fillMaxWidth().clickable { open(OnlineMusic.playerURL(song.id)) }
                                .padding(vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                                Column(Modifier.weight(1f)) {
                                    Text(song.title, maxLines = 2)
                                    Text(song.artist, style = MaterialTheme.typography.bodySmall, maxLines = 1)
                                }
                                Text("%d:%02d".format(song.seconds / 60, song.seconds % 60))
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
