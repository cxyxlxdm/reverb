package com.yuyin.reverb.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.local.SpotifyAuthStore
import com.yuyin.reverb.data.remote.SpotifySource
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import kotlinx.coroutines.launch

/**
 * Spotify 账号关联面板(1.1.9),形态对齐 [BilibiliFollowDialog] 的内嵌形态:
 * 音阁「Spotify」段常驻内容,顶栏带返回与退出登录。
 *
 * 两条平台边界(不是没做完):
 *  1. Spotify 要求每个应用有自己的 Client ID。仓库不内置开发者的,所以未登录时面板里
 *     按 4 步引导用户自己创建一个应用并填 Client ID(打开后台 → 建应用填回调地址 →
 *     复制粘贴 Client ID → 授权),填一次记在本机;构建期也可以改 `SpotifyAuthStore.DEFAULT_CLIENT_ID`。
 *  2. Spotify Web API 不提供完整单集音频流,本应用也不接它的播放 SDK。点单集/节目用
 *     系统浏览器打开 Spotify 对应页面,不在应用内播放。
 */

/** 未登录页的授权失败原因:分开提示,用户才知道下一步该改哪一步。 */
private enum class LoginError { Cancelled, Mismatch, Exchange, Browser, InvalidId, StayedInBrowser, CookieExchange, Other }

/** Spotify 开发者后台(Dashboard);第 1 步按钮打开它。 */
private const val SPOTIFY_DASHBOARD_URL = "https://developer.spotify.com/dashboard"
@Composable
fun SpotifyFollowScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val store = container.spotifyAuthStore
    val source = container.repository.spotify
    val authState by store.auth.collectAsStateWithLifecycle()
    val a = authState
    val callbackUrl by store.callback.collectAsStateWithLifecycle()
    val authMode by store.mode.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()

    var clientIdInput by remember { mutableStateOf(store.currentClientId()) }
    var loggingIn by remember { mutableStateOf(false) }
    var loginError by remember { mutableStateOf<LoginError?>(null) }
    var loginErrorCode by remember { mutableStateOf("") }
    var loginWaiting by remember { mutableStateOf(false) }
    var showWebLogin by remember { mutableStateOf(false) }
    var webLoginBusy by remember { mutableStateOf(false) }

    var feed by remember { mutableStateOf<List<SpotifySource.SpotifyEpisode>>(emptyList()) }
    var feedLoading by remember { mutableStateOf(false) }
    var feedFailed by remember { mutableStateOf(false) }
    var feedReload by remember { mutableIntStateOf(0) }
    var savedReload by remember { mutableIntStateOf(0) }

    var saved by remember { mutableStateOf<List<SpotifySource.SpotifyShow>>(emptyList()) }
    var savedLoading by remember { mutableStateOf(false) }
    var savedFailed by remember { mutableStateOf(false) }
    var savedHasMore by remember { mutableStateOf(false) }
    var savedOffset by remember { mutableIntStateOf(0) }
    var savedLoadingMore by remember { mutableStateOf(false) }
    var savedMoreFailed by remember { mutableStateOf(false) }

    var selectedShow by remember { mutableStateOf<SpotifySource.SpotifyShow?>(null) }
    var showEpisodes by remember { mutableStateOf<List<SpotifySource.SpotifyEpisode>>(emptyList()) }
    var showLoading by remember { mutableStateOf(false) }
    var showFailed by remember { mutableStateOf(false) }
    var showReload by remember { mutableIntStateOf(0) }
    var showHasMore by remember { mutableStateOf(false) }
    var showOffset by remember { mutableIntStateOf(0) }
    var showLoadingMore by remember { mutableStateOf(false) }
    var showMoreFailed by remember { mutableStateOf(false) }

    var pane by remember { mutableIntStateOf(0) }
    var query by remember { mutableStateOf("") }
    var searchShows by remember { mutableStateOf<List<SpotifySource.SpotifyShow>>(emptyList()) }
    var searchEpisodes by remember { mutableStateOf<List<SpotifySource.SpotifyEpisode>>(emptyList()) }
    var searching by remember { mutableStateOf(false) }
    var searched by remember { mutableStateOf(false) }
    var searchHasMore by remember { mutableStateOf(false) }
    var searchOffset by remember { mutableIntStateOf(0) }

    // 用户在浏览器里取消授权、或 Spotify 授权页直接报错(没有深链回调)后切回应用时,
    // 回到前台且不在换 token 就把等待态复位,否则「去 Spotify 授权」会一直不可点;
    // 同时给出「浏览器里报错没跳回」的排查提示,不然用户不知道是哪一步错了。
    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME && loginWaiting && !loggingIn) {
                loginWaiting = false
                loginError = LoginError.StayedInBrowser
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    fun openExternal(url: String) {
        if (url.isBlank()) return
        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
    }

    fun toast(res: Int) {
        Toast.makeText(context, res, Toast.LENGTH_SHORT).show()
    }

    /** 复制回调地址到剪贴板:后台表单里要一字不差,手打容易错。 */
    fun copyRedirectUri() {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        runCatching { cm?.setPrimaryClip(ClipData.newPlainText("reverb-spotify-redirect", SpotifySource.REDIRECT_URI)) }
        toast(R.string.spotify_guide_copied_redirect)
    }

    /** 从剪贴板粘贴 Client ID:先去掉复制时带上的空白,空剪贴板给提示。 */
    fun pasteClientId() {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        val text = runCatching {
            cm?.primaryClip?.let { clip ->
                if (clip.itemCount > 0) clip.getItemAt(0).coerceToText(context)?.toString() else null
            }
        }.getOrNull().orEmpty()
        val id = SpotifySource.sanitizeClientId(text)
        if (id.isBlank()) {
            toast(R.string.spotify_guide_paste_empty)
        } else {
            clientIdInput = id
            loginError = null
            loginErrorCode = ""
            toast(R.string.spotify_guide_pasted)
        }
    }

    fun loadMoreSaved(force: Boolean = false) {
        if (source == null || savedLoadingMore || !savedHasMore) return
        if (savedMoreFailed && !force) return
        scope.launch {
            savedLoadingMore = true
            val page = runCatching { source.fetchSavedShows(savedOffset, 50) }.getOrNull()
            if (page != null) {
                saved = (saved + page.shows).distinctBy { it.id }
                savedOffset = page.nextOffset
                savedHasMore = page.hasMore && page.shows.isNotEmpty()
                savedMoreFailed = false
            } else {
                savedMoreFailed = true
            }
            savedLoadingMore = false
        }
    }

    fun loadMoreShow(force: Boolean = false) {
        val show = selectedShow ?: return
        if (source == null || showLoadingMore || !showHasMore) return
        if (showMoreFailed && !force) return
        scope.launch {
            showLoadingMore = true
            val page = runCatching {
                source.fetchShowEpisodes(show.id, show.name, showOffset, 20)
            }.getOrNull()
            if (page != null) {
                showEpisodes = (showEpisodes + page.episodes).distinctBy { it.id }
                showOffset = page.nextOffset
                showHasMore = page.hasMore && page.episodes.isNotEmpty()
                showMoreFailed = false
            } else {
                showMoreFailed = true
            }
            showLoadingMore = false
        }
    }

    fun doSearch(nextOffset: Int) {
        val q = query.trim()
        if (source == null || q.isBlank() || searching) return
        scope.launch {
            searching = true
            val r = runCatching { source.search(q, nextOffset) }.getOrNull()
            if (r != null) {
                if (nextOffset == 0) {
                    searchShows = r.shows
                    searchEpisodes = r.episodes
                } else {
                    searchShows = (searchShows + r.shows).distinctBy { it.id }
                    searchEpisodes = (searchEpisodes + r.episodes).distinctBy { it.id }
                }
                searchOffset = r.nextOffset
                searchHasMore = r.hasMore
            }
            searched = true
            searching = false
        }
    }

    // 登录态一变:清空并重拉两块数据(退出登录时清空),拨回第一格。
    LaunchedEffect(a != null, feedReload) {
        if (a == null) {
            selectedShow = null
            showEpisodes = emptyList()
            showHasMore = false
            showMoreFailed = false
            feed = emptyList()
            saved = emptyList()
            savedHasMore = false
            savedFailed = false
            loginWaiting = false
            return@LaunchedEffect
        }
        loginError = null
        loginErrorCode = ""
        loginWaiting = false
        feedLoading = true
        feedFailed = false
        val got = runCatching { source?.fetchLatestFeed() }.getOrNull()
        if (got != null) feed = got else feedFailed = true
        feedLoading = false
    }

    // 老登录态缺昵称(例如网页登录时资料接口失败):补拉一次资料回填,不重复拉动态。
    LaunchedEffect(a?.userId) {
        val cur = a ?: return@LaunchedEffect
        if (cur.userId.isNotBlank() || cur.displayName.isNotBlank()) return@LaunchedEffect
        val p = runCatching { source?.fetchProfile() }.getOrNull() ?: return@LaunchedEffect
        store.updateProfile(p.first, p.second, p.third)
    }

    // 收藏节目:登录后拉第一页;重试也走这里。动态流刷新不碰它。
    LaunchedEffect(a != null, savedReload) {
        if (a == null) return@LaunchedEffect
        if (savedReload == 0 && saved.isNotEmpty()) return@LaunchedEffect
        savedLoading = true
        savedFailed = false
        savedHasMore = false
        val page = runCatching { source?.fetchSavedShows(0, 50) }.getOrNull()
        if (page != null) {
            saved = page.shows
            savedOffset = page.nextOffset
            savedHasMore = page.hasMore && page.shows.isNotEmpty()
        } else {
            savedFailed = true
        }
        savedLoading = false
    }

    // 授权回调:校验 state、用落盘的 verifier 换 token。回调地址取走即清,避免重放。
    LaunchedEffect(callbackUrl) {
        val url = callbackUrl ?: return@LaunchedEffect
        store.consumeCallback()
        val (code, state, error) = SpotifySource.parseCallback(url)
        loggingIn = true
        loginError = null
        loginErrorCode = ""
        val failure = when {
            error == "access_denied" -> LoginError.Cancelled
            error.isNotBlank() -> {
                loginErrorCode = error
                LoginError.Other
            }
            code.isBlank() || state != store.pendingState() -> LoginError.Mismatch
            else -> {
                val ok = runCatching {
                    source?.exchangeCode(code, store.pendingVerifier())
                }.getOrNull() ?: false
                if (ok) null else LoginError.Exchange
            }
        }
        store.clearPending()
        loggingIn = false
        loginWaiting = false
        loginError = failure
    }

    // 选中节目后拉第一页单集。
    LaunchedEffect(selectedShow?.id, showReload) {
        val show = selectedShow ?: return@LaunchedEffect
        showLoading = true
        showFailed = false
        showHasMore = false
        showMoreFailed = false
        showOffset = 0
        val page = runCatching { source?.fetchShowEpisodes(show.id, show.name, 0, 20) }.getOrNull()
        if (page != null) {
            showEpisodes = page.episodes
            showOffset = page.nextOffset
            showHasMore = page.hasMore && page.episodes.isNotEmpty()
        } else {
            showEpisodes = emptyList()
            showFailed = true
        }
        showLoading = false
    }

    // 网页登录:全屏 WebView 登录页,拿到 sp_dc 后换取令牌,成功后回到面板。
    if (showWebLogin && a == null) {
        SpotifyWebLoginScreen(
            busy = webLoginBusy,
            error = loginError == LoginError.CookieExchange,
            onBack = { if (!webLoginBusy) showWebLogin = false },
            onRetry = {
                loginError = null
                loginErrorCode = ""
            },
            onSpDc = { spDc ->
                if (!webLoginBusy) {
                    webLoginBusy = true
                    loginError = null
                    loginErrorCode = ""
                    scope.launch {
                        val ok = runCatching { source?.cookieLogin(spDc) }.getOrNull() ?: false
                        webLoginBusy = false
                        if (ok) {
                            showWebLogin = false
                        } else {
                            loginError = LoginError.CookieExchange
                        }
                    }
                }
            }
        )
        return
    }

    Column(Modifier.fillMaxSize()) {
        TopBar(
            title = selectedShow?.name ?: stringResource(R.string.lib_spotify),
            onBack = { if (selectedShow != null) selectedShow = null else onBack() },
            action = {
                if (a != null && selectedShow == null) {
                    TextButton(onClick = { store.clear() }) {
                        Text(stringResource(R.string.spotify_logout), maxLines = 1)
                    }
                }
            }
        )
        Column(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
            if (a == null) {
                LoginBody(
                    clientId = clientIdInput,
                    onClientId = {
                        clientIdInput = SpotifySource.sanitizeClientId(it)
                        loginError = null
                        loginErrorCode = ""
                    },
                    loggingIn = loggingIn || loginWaiting,
                    error = loginError,
                    errorCode = loginErrorCode,
                    mode = authMode,
                    onSelectMode = { m ->
                        store.saveMode(m)
                        loginError = null
                        loginErrorCode = ""
                    },
                    onOpenDashboard = { openExternal(SPOTIFY_DASHBOARD_URL) },
                    onCopyRedirect = { copyRedirectUri() },
                    onPasteClientId = { pasteClientId() },
                    onStartWebLogin = {
                        loginError = null
                        loginErrorCode = ""
                        showWebLogin = true
                    },
                    onAuthorize = {
                        val id = SpotifySource.sanitizeClientId(clientIdInput)
                        clientIdInput = id
                        loginErrorCode = ""
                        if (!SpotifySource.looksLikeClientId(id)) {
                            // 格式不对时去授权页只会看到一句 invalid client id,没有下一步;
                            // 在这里拦住并说清该填什么。
                            loginError = LoginError.InvalidId
                        } else {
                            store.saveClientId(id)
                            val req = source?.beginAuth()
                            if (req == null) {
                                loginError = LoginError.Exchange
                            } else {
                                store.savePending(req.verifier, req.state)
                                loginError = null
                                loginWaiting = true
                                val opened = runCatching {
                                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(req.url)))
                                }.isSuccess
                                if (!opened) {
                                    loginWaiting = false
                                    loginError = LoginError.Browser
                                }
                            }
                        }
                    }
                )
                return@Column
            }

            // 已登录:资料条 + 三段标签。
            Text(
                text = a.displayName.ifBlank { a.userId },
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(vertical = 4.dp)
            )
            val labels = listOf(
                stringResource(R.string.spotify_tab_feed),
                stringResource(R.string.spotify_tab_saved),
                stringResource(R.string.spotify_tab_search)
            )
            TabRow(selectedTabIndex = pane.coerceIn(0, 2), containerColor = Color.Transparent) {
                labels.forEachIndexed { i, label ->
                    Tab(selected = pane == i, onClick = { pane = i }) {
                        Text(label, Modifier.padding(8.dp), maxLines = 1)
                    }
                }
            }
            Text(
                stringResource(R.string.spotify_open_hint),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(top = 8.dp)
            )

            when {
                selectedShow != null -> {
                    if (showLoading) CenterSpinner()
                    else if (showFailed) RetryBox { showReload++ }
                    else if (showEpisodes.isEmpty()) EmptyText(stringResource(R.string.spotify_episodes_empty))
                    else LazyColumn(
                        Modifier.fillMaxSize(),
                        contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
                    ) {
                        items(showEpisodes, key = { it.id }) { ep ->
                            EpisodeRow(ep) { openExternal(ep.externalUrl) }
                        }
                        if (showHasMore || showLoadingMore || showMoreFailed) {
                            item(key = "show-footer") {
                                SpotifyLoadMoreFooter(
                                    hasMore = showHasMore,
                                    loading = showLoadingMore,
                                    failed = showMoreFailed,
                                    onLoadMore = { loadMoreShow() },
                                    onRetry = { loadMoreShow(force = true) }
                                )
                            }
                        }
                    }
                }

                pane == 0 -> {
                    if (feedLoading && feed.isEmpty()) CenterSpinner()
                    else if (feedFailed && feed.isEmpty()) RetryBox { feedReload++ }
                    else if (feed.isEmpty()) EmptyText(stringResource(R.string.spotify_feed_empty))
                    else Column(Modifier.fillMaxSize()) {
                        Row(
                            Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.End
                        ) {
                            TextButton(onClick = { feedReload++ }, enabled = !feedLoading) {
                                Text(stringResource(R.string.spotify_refresh))
                            }
                        }
                        LazyColumn(
                            Modifier.fillMaxSize(),
                            contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
                        ) {
                            items(feed, key = { it.id }) { ep ->
                                EpisodeRow(ep) { openExternal(ep.externalUrl) }
                            }
                        }
                    }
                }

                pane == 1 -> {
                    if (savedLoading && saved.isEmpty()) CenterSpinner()
                    else if (savedFailed && saved.isEmpty()) RetryBox { savedReload++ }
                    else if (saved.isEmpty()) EmptyText(stringResource(R.string.spotify_saved_empty))
                    else LazyColumn(
                        Modifier.fillMaxSize(),
                        contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
                    ) {
                        items(saved, key = { it.id }) { show ->
                            ShowRow(show) { selectedShow = show }
                        }
                        if (savedHasMore || savedLoadingMore || savedMoreFailed) {
                            item(key = "saved-footer") {
                                SpotifyLoadMoreFooter(
                                    hasMore = savedHasMore,
                                    loading = savedLoadingMore,
                                    failed = savedMoreFailed,
                                    onLoadMore = { loadMoreSaved() },
                                    onRetry = { loadMoreSaved(force = true) }
                                )
                            }
                        }
                    }
                }

                else -> {
                    OutlinedTextField(
                        value = query,
                        onValueChange = { query = it },
                        placeholder = {
                            Text(
                                stringResource(R.string.spotify_search_hint),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        },
                        trailingIcon = {
                            IconButton(onClick = { doSearch(0) }, enabled = query.isNotBlank() && !searching) {
                                Icon(Icons.Rounded.Search, contentDescription = stringResource(R.string.bili_search_action))
                            }
                        },
                        singleLine = true,
                        shape = RoundedCornerShape(12.dp),
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                        keyboardActions = KeyboardActions(onSearch = { doSearch(0) }),
                        modifier = Modifier.fillMaxWidth().padding(top = 12.dp)
                    )
                    when {
                        searching && searchShows.isEmpty() && searchEpisodes.isEmpty() -> CenterSpinner()
                        searched && searchShows.isEmpty() && searchEpisodes.isEmpty() ->
                            EmptyText(stringResource(R.string.spotify_search_empty))
                        searchShows.isNotEmpty() || searchEpisodes.isNotEmpty() -> LazyColumn(
                            Modifier.fillMaxSize(),
                            contentPadding = PaddingValues(bottom = 24.dp + LocalGlassBottomPad.current)
                        ) {
                            if (searchShows.isNotEmpty()) {
                                item(key = "search-shows-head") { SectionLabel(stringResource(R.string.spotify_tab_saved)) }
                                items(searchShows, key = { "s-${it.id}" }) { show ->
                                    ShowRow(show) { selectedShow = show }
                                }
                            }
                            if (searchEpisodes.isNotEmpty()) {
                                item(key = "search-eps-head") { SectionLabel(stringResource(R.string.spotify_episodes)) }
                                items(searchEpisodes, key = { "e-${it.id}" }) { ep ->
                                    EpisodeRow(ep) { openExternal(ep.externalUrl) }
                                }
                            }
                            if (searchHasMore) {
                                item(key = "search-footer") {
                                    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                                        TextButton(onClick = { doSearch(searchOffset) }, enabled = !searching) {
                                            Text(stringResource(R.string.bili_more))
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

/**
 * 未登录页:两种登录方式由用户自己选(顶部切换,选择记在本机)。
 *  - 网页登录:应用内 WebView 登录 Spotify 网页版,读会话 Cookie 换令牌,不需要 Premium。
 *  - 官方 API:Spotify 官方 OAuth,要用户先建一次自己的应用填 Client ID(要求主账号
 *    Premium),按 4 步把路径写死:打开开发者后台 → 建应用并复制回调地址 → 粘贴
 *    Client ID → 授权;每一步都有按钮或输入提示,失败时告诉用户回到哪一步。
 */
@Composable
private fun LoginBody(
    clientId: String,
    onClientId: (String) -> Unit,
    loggingIn: Boolean,
    error: LoginError?,
    errorCode: String,
    mode: String,
    onSelectMode: (String) -> Unit,
    onOpenDashboard: () -> Unit,
    onCopyRedirect: () -> Unit,
    onPasteClientId: () -> Unit,
    onStartWebLogin: () -> Unit,
    onAuthorize: () -> Unit
) {
    val trimmed = clientId.trim()
    val invalid = trimmed.isNotEmpty() && !SpotifySource.looksLikeClientId(trimmed)
    Column(
        Modifier.fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(top = 8.dp, bottom = 24.dp + LocalGlassBottomPad.current)
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            FilterChip(
                selected = mode == SpotifyAuthStore.MODE_COOKIE,
                onClick = { onSelectMode(SpotifyAuthStore.MODE_COOKIE) },
                label = { Text(stringResource(R.string.spotify_mode_cookie)) }
            )
            FilterChip(
                selected = mode == SpotifyAuthStore.MODE_OFFICIAL,
                onClick = { onSelectMode(SpotifyAuthStore.MODE_OFFICIAL) },
                label = { Text(stringResource(R.string.spotify_mode_official)) }
            )
        }
        Spacer(Modifier.height(10.dp))
        if (mode == SpotifyAuthStore.MODE_COOKIE) {
            Text(
                stringResource(R.string.spotify_cookie_desc),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Spacer(Modifier.height(14.dp))
            Button(
                onClick = onStartWebLogin,
                enabled = !loggingIn,
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(stringResource(R.string.spotify_cookie_button))
            }
            if (error == LoginError.CookieExchange) {
                Spacer(Modifier.height(10.dp))
                Text(
                    stringResource(R.string.spotify_cookie_failed),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.error
                )
            }
            Spacer(Modifier.height(16.dp))
            Text(
                stringResource(R.string.spotify_cookie_risk),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        } else {
            Text(
                stringResource(R.string.spotify_login_desc),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Spacer(Modifier.height(6.dp))
            Text(
                stringResource(R.string.spotify_official_premium_note),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            GuideStep(
                number = 1,
                title = stringResource(R.string.spotify_guide_step1_title),
                body = stringResource(R.string.spotify_guide_step1_body)
            ) {
                OutlinedButton(onClick = onOpenDashboard, shape = RoundedCornerShape(12.dp)) {
                    Text(stringResource(R.string.spotify_guide_step1_action))
                }
            }
            GuideStep(
                number = 2,
                title = stringResource(R.string.spotify_guide_step2_title),
                body = stringResource(R.string.spotify_guide_step2_body)
            ) {
                Text(
                    stringResource(R.string.spotify_guide_redirect_label),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(Modifier.height(4.dp))
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = MaterialTheme.colorScheme.surfaceVariant,
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(
                            SpotifySource.REDIRECT_URI,
                            style = MaterialTheme.typography.bodyMedium,
                            fontFamily = FontFamily.Monospace,
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 10.dp)
                        )
                    }
                    Spacer(Modifier.width(8.dp))
                    OutlinedButton(onClick = onCopyRedirect, shape = RoundedCornerShape(12.dp)) {
                        Text(stringResource(R.string.spotify_guide_copy))
                    }
                }
            }
            GuideStep(
                number = 3,
                title = stringResource(R.string.spotify_guide_step3_title),
                body = stringResource(R.string.spotify_guide_step3_body)
            ) {
                OutlinedTextField(
                    value = clientId,
                    onValueChange = onClientId,
                    label = { Text(stringResource(R.string.spotify_client_id_label)) },
                    placeholder = { Text(stringResource(R.string.spotify_guide_client_id_placeholder)) },
                    singleLine = true,
                    isError = invalid,
                    shape = RoundedCornerShape(12.dp),
                    supportingText = {
                        Text(
                            stringResource(
                                if (invalid) R.string.spotify_guide_client_id_invalid
                                else R.string.spotify_guide_client_id_hint
                            )
                        )
                    },
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(8.dp))
                OutlinedButton(onClick = onPasteClientId, shape = RoundedCornerShape(12.dp)) {
                    Text(stringResource(R.string.spotify_guide_paste))
                }
            }
            GuideStep(
                number = 4,
                title = stringResource(R.string.spotify_guide_step4_title),
                body = stringResource(R.string.spotify_guide_step4_body)
            ) {
                Button(
                    onClick = onAuthorize,
                    enabled = !loggingIn && trimmed.isNotEmpty(),
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    if (loggingIn) {
                        CircularProgressIndicator(
                            strokeWidth = 2.dp,
                            modifier = Modifier.size(18.dp),
                            color = MaterialTheme.colorScheme.onPrimary
                        )
                        Spacer(Modifier.width(8.dp))
                    }
                    Text(
                        stringResource(
                            if (loggingIn) R.string.spotify_login_waiting else R.string.spotify_login_button
                        )
                    )
                }
                if (loggingIn) {
                    Spacer(Modifier.height(8.dp))
                    Text(
                        stringResource(R.string.spotify_login_waiting_hint),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                if (error != null) {
                    Spacer(Modifier.height(10.dp))
                    Text(
                        text = when (error) {
                            LoginError.Cancelled -> stringResource(R.string.spotify_login_error_cancelled)
                            LoginError.Mismatch -> stringResource(R.string.spotify_login_error_mismatch)
                            LoginError.Exchange -> stringResource(R.string.spotify_login_error_exchange)
                            LoginError.Browser -> stringResource(R.string.spotify_login_error_browser)
                            LoginError.InvalidId -> stringResource(R.string.spotify_login_error_invalid_id)
                            LoginError.StayedInBrowser -> stringResource(R.string.spotify_login_error_stayed)
                            LoginError.CookieExchange -> stringResource(R.string.spotify_cookie_failed)
                            LoginError.Other -> stringResource(R.string.spotify_login_error_other, errorCode)
                        },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.error
                    )
                }
            }
            Spacer(Modifier.height(20.dp))
            Text(
                stringResource(R.string.spotify_guide_troubleshoot),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun GuideStep(
    number: Int,
    title: String,
    body: String,
    content: @Composable ColumnScope.() -> Unit
) {
    Column(Modifier.fillMaxWidth().padding(top = 18.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Surface(shape = CircleShape, color = MaterialTheme.colorScheme.primaryContainer) {
                Box(Modifier.size(24.dp), contentAlignment = Alignment.Center) {
                    Text(
                        number.toString(),
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onPrimaryContainer
                    )
                }
            }
            Spacer(Modifier.width(8.dp))
            Text(title, style = MaterialTheme.typography.titleSmall)
        }
        Spacer(Modifier.height(6.dp))
        Text(
            body,
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(Modifier.height(8.dp))
        content()
    }
}

@Composable
private fun ShowRow(show: SpotifySource.SpotifyShow, onClick: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 10.dp)
    ) {
        Text(
            show.name,
            style = MaterialTheme.typography.bodyMedium,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis
        )
        if (show.publisher.isNotBlank()) {
            Text(
                show.publisher,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

@Composable
private fun EpisodeRow(ep: SpotifySource.SpotifyEpisode, onClick: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 10.dp)
    ) {
        Text(
            ep.title,
            style = MaterialTheme.typography.bodyMedium,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis
        )
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (ep.showName.isNotBlank()) {
                Text(
                    ep.showName,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (ep.releaseDate.isNotBlank()) {
                Spacer(Modifier.width(8.dp))
                Text(
                    ep.releaseDate,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

@Composable
private fun SectionLabel(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.labelMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(top = 12.dp, bottom = 2.dp)
    )
}

@Composable
private fun SpotifyLoadMoreFooter(
    hasMore: Boolean,
    loading: Boolean,
    failed: Boolean,
    onLoadMore: () -> Unit,
    onRetry: () -> Unit
) {
    if (loading) {
        Box(Modifier.fillMaxWidth().padding(vertical = 14.dp), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(20.dp))
        }
    } else if (failed) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            TextButton(onClick = onRetry) { Text(stringResource(R.string.action_retry)) }
        }
    } else if (hasMore) {
        LaunchedEffect(Unit) { onLoadMore() }
        Box(Modifier.fillMaxWidth().padding(vertical = 14.dp), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(20.dp))
        }
    }
}

@Composable
private fun RetryBox(onRetry: () -> Unit) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        TextButton(onClick = onRetry) { Text(stringResource(R.string.action_retry)) }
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
