package com.yuyin.reverb.ui.screens

import android.annotation.SuppressLint
import android.content.Intent
import androidx.compose.ui.platform.LocalContext
import android.webkit.*
import com.yuyin.reverb.playback.WebMusicService
import org.json.JSONObject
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
    var shared by remember { mutableStateOf(emptyList<OnlineMusic.NetEaseLink>()) }
    var songs by remember { mutableStateOf(emptyList<OnlineSong>()) }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableIntStateOf(0) }
    var url by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val nativePlaying by PlayerController.isPlaying.collectAsState()
    LaunchedEffect(nativePlaying) { if (nativePlaying) url = null }
    androidx.lifecycle.compose.LifecycleEventEffect(androidx.lifecycle.Lifecycle.Event.ON_STOP) { if (url == ACCOUNT_PAGE) url = null }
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
        focus.clearFocus(force = true)
        if (netEase) {
            val links = OnlineMusic.netEaseLinks(link)
            if (links.isEmpty()) {
                message = R.string.online_music_bad
                return
            }
            shared = (links + shared).distinctBy { it.publicURL }
            link = ""
            message = 0
            links.singleOrNull()?.let { open(it.playerURL) }
            return
        }
        val term = keyword.trim()
        if (term.isEmpty()) return
        if (term.contains("://")) {
            netEase = true
            link = term
            keyword = ""
            message = if (OnlineMusic.netEaseLinks(term).isEmpty()) R.string.online_music_bad else 0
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
                if (url == ACCOUNT_PAGE) {
                    TopBar("music.163.com", back) {
                        TextButton(back) { Text(stringResource(R.string.lib_music_done)) }
                    }
                    OnlinePlayer(ACCOUNT_PAGE, Modifier.fillMaxSize())
                } else if (nowPlaying && episode != null && episode.isOnlineMusic) {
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
                        if (url == null) {
                            TextButton({ focus.clearFocus(); open(ACCOUNT_PAGE) }) {
                                Text(stringResource(R.string.online_music_login))
                            }
                        }
                        val target = url
                        if (target != null) {
                            WebMusicPanel(target, shared, { url = it }, { url = null })
                        }
                    }
                    if (url == null) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            OutlinedTextField(if (netEase) link else keyword, {
                                if (netEase) link = it else keyword = if (it.contains("://")) it else it.take(120)
                                message = 0
                            }, Modifier.weight(1f), enabled = !busy, singleLine = true, shape = RoundedCornerShape(16.dp),
                                placeholder = { Text(stringResource(if (netEase) R.string.online_music_paste else R.string.lib_music_find), maxLines = 1) },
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
                    if (url == null && episode?.isOnlineMusic == true) {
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
                        if (netEase && shared.isNotEmpty()) {
                            items(shared, key = { it.publicURL }) { entry ->
                                NetEaseRow(entry, url == entry.playerURL, { open(entry.playerURL) }) {
                                    if (url == entry.playerURL) url = null
                                    shared = shared - entry
                                }
                            }
                        } else items(songs, key = { it.id }) { song ->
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

@Composable
private fun NetEaseRow(entry: OnlineMusic.NetEaseLink, selected: Boolean, play: () -> Unit, remove: () -> Unit) {
    val context = LocalContext.current
    val share = stringResource(R.string.online_music_share)
    Row(verticalAlignment = Alignment.CenterVertically) {
        Row(Modifier.weight(1f).clickable(onClick = play).padding(vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Icon(if (entry.song) Icons.Rounded.MusicNote else Icons.Rounded.QueueMusic, null,
                tint = if (selected) MaterialTheme.colorScheme.primary else LocalContentColor.current)
            Column(Modifier.padding(start = 10.dp)) {
                Text(entry.title ?: stringResource(if (entry.song) R.string.online_music_track else R.string.lib_music_list),
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(entry.id, style = MaterialTheme.typography.bodySmall)
            }
        }
        IconButton({
            val intent = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, entry.publicURL)
            context.startActivity(Intent.createChooser(intent, share))
        }) { Icon(Icons.Rounded.Share, share) }
        IconButton(remove) { Icon(Icons.Rounded.Close, stringResource(R.string.action_delete)) }
    }
}

@Composable
private fun WebMusicPanel(
    target: String, queue: List<OnlineMusic.NetEaseLink>, select: (String) -> Unit, close: () -> Unit
) {
    var stalled by remember(target) { mutableStateOf(false) }
    var expanded by remember(target) { mutableStateOf(false) }
    val context = LocalContext.current.applicationContext
    val service = remember { Intent(context, WebMusicService::class.java) }
    var started by remember { mutableStateOf(false) }
    var autoStart by remember { mutableStateOf(false) }
    val songs = queue.filter { it.song }
    val index = songs.indexOfFirst { it.playerURL == target }
    val playlist = index < 0
    val previous = playlist || index > 0
    val next = playlist || index < songs.lastIndex
    var page by remember(target) { mutableStateOf<WebView?>(null) }
    var state by remember(target) { mutableStateOf<WebMusicService.Snapshot?>(null) }
    var dragging by remember(target) { mutableStateOf<Float?>(null) }
    fun send(action: String, ms: Long = 0) {
        if (!playlist && (action == "prev" || action == "next")) {
            val item = songs.getOrNull(index + if (action == "prev") -1 else 1) ?: return
            autoStart = true
            select(item.playerURL)
        } else {
            val js = when (action) {
                "play", "pause", "next", "prev", "seek" -> "window.reverbPlayer?.('$action', ${ms / 1000.0})"
                else -> return
            }
            page?.evaluateJavascript(js, null)
        }
    }
    // 切换 WebView 后重新绑定。局部函数引用相等时 rememberUpdatedState 会保留上一页的闭包。
    val command by rememberUpdatedState<(String, Long) -> Unit> { action, ms -> send(action, ms) }
    DisposableEffect(Unit) {
        WebMusicService.command = { action, ms -> command(action, ms) }
        onDispose {
            WebMusicService.command = null
            WebMusicService.state.value = null
            context.stopService(service)
        }
    }
    val currentPage by rememberUpdatedState(page)
    LaunchedEffect(page, previous, next) {
        val view = page ?: return@LaunchedEffect
        while (isActive) {
            val response = suspendCancellableCoroutine<String> { continuation ->
                view.evaluateJavascript("window.reverbPlayer?.()") { continuation.resumeWith(Result.success(it ?: "")) }
            }
            if (view !== currentPage) return@LaunchedEffect
            val data = runCatching { JSONObject(response) }.getOrNull()
            if (data?.optBoolean("ready") == true) {
                val snapshot = WebMusicService.Snapshot(data.optString("title").take(180),
                    (data.optDouble("position", 0.0) * 1000).toLong(),
                    (data.optDouble("duration", 0.0) * 1000).toLong(),
                    data.optBoolean("playing"), previous, next)
                stalled = data.optBoolean("stalled")
                state = snapshot
                if (autoStart) {
                    autoStart = false
                    send("play")
                } else if (data.optBoolean("done") && !playlist && next) {
                    send("next")
                    return@LaunchedEffect
                }
                if (snapshot.playing || started) {
                    WebMusicService.state.value = snapshot
                    if (!started) {
                        started = runCatching { context.startForegroundService(service) != null }.getOrDefault(false)
                    }
                }
            }
            delay(450)
        }
    }
    val snapshot = state
    val showPage = playlist || expanded || snapshot == null
    key(target) {
        OnlinePlayer(target, Modifier.fillMaxWidth().height(when {
            playlist -> 176.dp
            showPage -> 86.dp
            else -> 1.dp
        })) { page = it }
    }
    if (stalled) Text(stringResource(R.string.online_music_stalled), style = MaterialTheme.typography.bodySmall)
    if (snapshot != null) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(snapshot.title, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (!playlist) IconButton({ expanded = !expanded }) {
                Icon(if (expanded) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore, stringResource(R.string.online_music_net))
            }
            IconButton(close) { Icon(Icons.Rounded.Close, stringResource(R.string.online_music_close)) }
        }
        if (snapshot.duration > 0) {
            Slider(value = dragging ?: snapshot.position.toFloat().coerceIn(0f, snapshot.duration.toFloat()),
                onValueChange = { dragging = it }, valueRange = 0f..snapshot.duration.toFloat(),
                onValueChangeFinished = { dragging?.let { send("seek", it.toLong()) }; dragging = null })
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly,
            verticalAlignment = Alignment.CenterVertically) {
            IconButton({ send("prev") }, enabled = previous) { Icon(Icons.Rounded.SkipPrevious, stringResource(R.string.a11y_prev)) }
            FilledIconButton({ send(if (snapshot.playing) "pause" else "play") }) {
                Icon(if (snapshot.playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                    stringResource(if (snapshot.playing) R.string.a11y_pause else R.string.a11y_play))
            }
            IconButton({ send("next") }, enabled = next) { Icon(Icons.Rounded.SkipNext, stringResource(R.string.a11y_next)) }
        }
    } else {
        TextButton(close) { Text(stringResource(R.string.online_music_close)) }
    }
}

private const val ACCOUNT_PAGE = "https://music.163.com/#/discover"

// 只展开站点自己的登录弹层，不读取二维码、表单或 Cookie。
private const val LOGIN_SCRIPT = """
(() => {
    if (location.origin !== 'https://music.163.com' || window.reverbOpenedLogin) return;
    window.reverbOpenedLogin = true;
    const style = document.createElement('style');
    style.textContent = '@media (min-width: 950px) { .m-layer.z-show { transform: scale(1.65); transform-origin: center; } .m-layer canvas { height:auto !important; } }';
    document.head.appendChild(style);
    let attempts = 0;
    const timer = setInterval(() => {
        const login = Array.from(document.querySelectorAll('#g-topbar .m-tophead a'))
            .find(a => a.textContent.trim() === '登录' && a.offsetWidth);
        if (++attempts >= 30 || login) clearInterval(timer);
        if (login) login.click();
    }, 250);
})();
"""

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun OnlinePlayer(url: String, modifier: Modifier, ready: (WebView?) -> Unit = {}) {
    var failed by remember { mutableStateOf(false) }
    var loading by remember { mutableStateOf(true) }
    val account = url == ACCOUNT_PAGE
    fun allowed(target: String): Boolean {
        if (!account) return target == url
        val uri = android.net.Uri.parse(target)
        return uri.scheme == "https" && uri.encodedAuthority == "music.163.com"
    }
    Column(modifier) {
        if (failed) Text(stringResource(R.string.online_music_error))
        else {
            if (loading) LinearProgressIndicator(Modifier.fillMaxWidth())
            AndroidView(modifier = Modifier.fillMaxSize(), factory = { ctx ->
                WebView(ctx).apply {
                    // 部分旧设备在 Compose 弹窗里硬件合成 WebView 时会整页黑屏。
                    if (account && android.os.Build.VERSION.SDK_INT <= 32) setLayerType(android.view.View.LAYER_TYPE_SOFTWARE, null)
                    setBackgroundColor(android.graphics.Color.WHITE)
                    webChromeClient = object : WebChromeClient() {
                        override fun onJsAlert(view: WebView, target: String, message: String, result: JsResult): Boolean {
                            result.confirm()
                            failed = true
                            return true
                        }
                    }
                    settings.apply {
                        if (account) {
                            useWideViewPort = true
                            loadWithOverviewMode = true
                            builtInZoomControls = true
                            displayZoomControls = false
                            userAgentString = userAgentString.replace(Regex("[(]Linux; Android[^)]*[)]"), "(X11; Linux x86_64)").replace(" Mobile ", " ")
                        }
                        javaScriptEnabled = true
                        domStorageEnabled = true
                        allowFileAccess = false
                        allowContentAccess = false
                        mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                        mediaPlaybackRequiresUserGesture = account
                        cacheMode = WebSettings.LOAD_NO_CACHE
                    }
                    CookieManager.getInstance().setAcceptThirdPartyCookies(this, false)
                    webViewClient = object : WebViewClient() {
                        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                            request.url.scheme != "https" || (request.isForMainFrame && !allowed(request.url.toString()))
                        override fun onPageFinished(view: WebView, target: String) {
                            loading = false
                            if (!allowed(target)) failed = true
                            else if (account) view.evaluateJavascript(LOGIN_SCRIPT, null)
                            else {
                                val bridge = ctx.assets.open("reverb-player.js").bufferedReader().use { it.readText() }
                                view.evaluateJavascript(bridge) { if (!failed) ready(view) }
                            }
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
            }, onRelease = { ready(null); it.stopLoading(); it.onPause(); it.destroy() })
        }
    }
}
