package com.yuyin.reverb.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.remote.SpotifySource
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import kotlinx.coroutines.launch

/**
 * Spotify 账号关联面板(1.1.9),形态对齐 [BilibiliFollowDialog] 的内嵌形态:
 * 音阁「Spotify」段常驻内容,顶栏带返回与退出登录。
 *
 * 两条平台边界(不是没做完):
 *  1. Spotify 要求每个应用有自己的 Client ID。仓库不内置开发者的,所以未登录时面板里
 *     有一个 Client ID 输入框,填一次记在本机;构建期也可以改 `SpotifyAuthStore.DEFAULT_CLIENT_ID`。
 *  2. Spotify Web API 不提供完整单集音频流,本应用也不接它的播放 SDK。点单集/节目用
 *     系统浏览器打开 Spotify 对应页面,不在应用内播放。
 */
@Composable
fun SpotifyFollowScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val container = (context.applicationContext as ReverbApp).container
    val store = container.spotifyAuthStore
    val source = container.repository.spotify
    val authState by store.auth.collectAsStateWithLifecycle()
    val a = authState
    val callbackUrl by store.callback.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()

    var clientIdInput by remember { mutableStateOf(store.currentClientId()) }
    var loggingIn by remember { mutableStateOf(false) }
    var loginError by remember { mutableStateOf(false) }
    var loginWaiting by remember { mutableStateOf(false) }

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

    fun openExternal(url: String) {
        if (url.isBlank()) return
        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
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
    LaunchedEffect(a?.userId, feedReload) {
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
        loginError = false
        loginWaiting = false
        feedLoading = true
        feedFailed = false
        val got = runCatching { source?.fetchLatestFeed() }.getOrNull()
        if (got != null) feed = got else feedFailed = true
        feedLoading = false
    }

    // 收藏节目:登录后拉第一页;重试也走这里。动态流刷新不碰它。
    LaunchedEffect(a?.userId, savedReload) {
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
        loginError = false
        val ok = if (error.isNotBlank() || code.isBlank() || state != store.pendingState()) {
            false
        } else {
            runCatching { source?.exchangeCode(code, store.pendingVerifier()) }.getOrNull() ?: false
        }
        store.clearPending()
        loggingIn = false
        loginWaiting = false
        if (ok) {
            loginError = false
        } else {
            loginError = true
        }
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
                    onClientId = { clientIdInput = it },
                    loggingIn = loggingIn || loginWaiting,
                    error = loginError,
                    onAuthorize = {
                        store.saveClientId(clientIdInput)
                        val req = source?.beginAuth()
                        if (req == null) {
                            loginError = true
                        } else {
                            store.savePending(req.verifier, req.state)
                            loginError = false
                            loginWaiting = true
                            val opened = runCatching {
                                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(req.url)))
                            }.isSuccess
                            if (!opened) {
                                loginWaiting = false
                                loginError = true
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

@Composable
private fun LoginBody(
    clientId: String,
    onClientId: (String) -> Unit,
    loggingIn: Boolean,
    error: Boolean,
    onAuthorize: () -> Unit
) {
    Column(Modifier.fillMaxSize().padding(top = 12.dp)) {
        Text(
            stringResource(R.string.spotify_login_desc),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(Modifier.height(16.dp))
        OutlinedTextField(
            value = clientId,
            onValueChange = onClientId,
            label = { Text(stringResource(R.string.spotify_client_id_label)) },
            singleLine = true,
            shape = RoundedCornerShape(12.dp),
            modifier = Modifier.fillMaxWidth()
        )
        Spacer(Modifier.height(8.dp))
        Text(
            stringResource(R.string.spotify_redirect_hint),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(Modifier.height(16.dp))
        Button(onClick = onAuthorize, enabled = !loggingIn) {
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
        if (error) {
            Spacer(Modifier.height(10.dp))
            Text(
                stringResource(R.string.spotify_login_failed),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.error,
                textAlign = TextAlign.Start
            )
        }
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
