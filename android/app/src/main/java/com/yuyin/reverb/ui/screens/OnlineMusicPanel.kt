package com.yuyin.reverb.ui.screens

import com.yuyin.reverb.data.model.MusicArtist
import com.yuyin.reverb.data.model.Episode
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.yuyin.reverb.ui.components.LocalGlassBottomPad
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.LazyColumn
import com.yuyin.reverb.data.local.MusicShelf
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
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

private val genreColors = listOf(
    listOf(Color(0xFF983551), Color(0xFFD36951)),
    listOf(Color(0xFF125E54), Color(0xFF469267)),
    listOf(Color(0xFF314484), Color(0xFF527CB6)),
    listOf(Color(0xFF67417B), Color(0xFFB36992)),
    listOf(Color(0xFF663367), Color(0xFF9160AE)),
    listOf(Color(0xFF973927), Color(0xFFCD7130)),
    listOf(Color(0xFF235366), Color(0xFF438D99)),
    listOf(Color(0xFF98386D), Color(0xFFE0738A))
)

private fun Modifier.genreCover(index: Int) = drawBehind {
    drawRect(Brush.linearGradient(genreColors[index]))
    val center = Offset(size.width - 28.dp.toPx(), size.height / 2)
    for (radius in 20..56 step 6) {
        drawCircle(Color.White.copy(alpha = .13f), radius.dp.toPx(), center, style = Stroke(1.dp.toPx()))
    }
    drawCircle(Color.White.copy(alpha = .16f), 18.dp.toPx(), center)
}

internal class SearchPage<T> {
    var query by mutableStateOf("")
    var results by mutableStateOf(emptyList<T>())
    var message by mutableIntStateOf(0)
    var busy by mutableStateOf(false)
    var artist: MusicArtist? = null
    var job: Job? = null
    val scroll = LazyListState()

    fun edit(text: String) {
        job?.cancel()
        artist = null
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
    var netEase by mutableStateOf(true)

    fun reset() {
        audius.edit("")
        cloud.edit("")
        netEase = true
    }
}

@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
internal fun MusicHeader(model: MusicBrowseModel, onBack: () -> Unit, tabs: List<Int>,
                         pager: androidx.compose.foundation.pager.PagerState, select: (Int) -> Unit,
                         signIn: () -> Unit, localAction: @Composable () -> Unit) {
    val selected = pager.currentPage
    val online = tabs.getOrNull(selected) == R.string.music_tab_online
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val auth by container.neteaseAuthStore.auth.collectAsState()
    val focus = LocalFocusManager.current
    var netEase by model::netEase
    var accountMenu by remember { mutableStateOf(false) }
    var sourceMenu by remember { mutableStateOf(false) }
    val controls: @Composable () -> Unit = {
        if (tabs.getOrNull(selected) == R.string.music_tab_local) localAction()
        if (online && netEase) {
            val account = auth
            if (account == null) {
                TextButton({ focus.clearFocus(); signIn() }) {
                    Icon(Icons.Rounded.AccountCircle, null, Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(stringResource(R.string.mod_login))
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
    val title = stringResource(R.string.lib_music)
    if (LocalNavSettings.current) ScreenHeader(title, action = controls, titleSizeSp = 26f)
    else TopBar(title, onBack, controls)
    val cloudName = stringResource(R.string.online_music_net)
    MusicTabs(tabs, selected, { pager.currentPage + pager.currentPageOffsetFraction }, select) {
        if (online) Box {
            TextButton({ sourceMenu = true }) {
                Text(if (netEase) cloudName else "Audius")
                Icon(Icons.Rounded.KeyboardArrowDown, stringResource(R.string.music_source))
            }
            DropdownMenu(sourceMenu, { sourceMenu = false }) {
                Text(stringResource(R.string.music_source), Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                    style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                for (source in listOf(true, false)) {
                    DropdownMenuItem(text = { Text(if (source) cloudName else "Audius") },
                        trailingIcon = { if (netEase == source) Icon(Icons.Rounded.Check, null) },
                        onClick = { sourceMenu = false; focus.clearFocus(); netEase = source })
                }
            }
        }
    }
}

@Composable
internal fun OnlineMusicPanel(model: MusicBrowseModel, visible: Boolean) {
    val container = (LocalContext.current.applicationContext as ReverbApp).container
    val netease = container.neteaseSource
    val auth by container.neteaseAuthStore.auth.collectAsState()
    val audius = model.audius
    val cloud = model.cloud
    var netEase by model::netEase
    val scope = model.viewModelScope
    val focus = LocalFocusManager.current
    val page = if (netEase) cloud else audius
    val library by MusicShelf.get(LocalContext.current).items.collectAsState()
    val signedIn = netEase && auth != null
    var preview by remember(auth?.savedAt) { mutableStateOf<List<Episode>?>(null) }
    var previewFailed by remember(auth?.savedAt) { mutableStateOf(false) }
    val home = !page.busy && page.results.isEmpty() && page.message == 0
    LaunchedEffect(signedIn, visible, home, auth?.savedAt) {
        if (!signedIn || !visible || !home || preview != null) return@LaunchedEffect
        try {
            preview = withContext(Dispatchers.IO) {
                val liked = netease.collections(preview = true).firstOrNull { it.liked }
                ensureActive()
                if (liked == null) emptyList() else netease.playlist(liked.id, 6).map(netease::episode)
            }
        } catch (cancel: CancellationException) { throw cancel }
        catch (_: Exception) { previewFailed = true }
    }
    fun submit(input: String, artist: MusicArtist? = null) {
        val term = input.trim()
        if (term.isEmpty()) return
        focus.clearFocus()
        val link = artist == null && term.contains("://")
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
            cloud.artist = artist
            cloud.search(scope) {
                if (!link) netease.search(term).filter { song -> artist == null || song.artists.any { it.id == artist.id } }
                else links.flatMap {
                    if (it.song) listOfNotNull(netease.song(it.id)) else netease.playlist(it.id)
                }.distinctBy { it.id }
            }
        } else {
            audius.artist = artist
            audius.search(scope) { OnlineMusic.search(term).filter { artist == null || "audius:" + it.userId == artist.id } }
        }
    }

    Column(Modifier.padding(horizontal = 20.dp).imePadding()) {
        MusicSearchField(page.query, { page.edit(it) },
            if (netEase) R.string.music_paste else R.string.lib_music_find) { submit(page.query) }
        val genres = listOf("华语", "国风", "Jazz", "Indie", "R&B", "Rock", "Piano", "Pop")
        fun explore(term: String) { page.edit(term); submit(term) }
        key(netEase) {
            if (home) {
                val colors = MaterialTheme.colorScheme
                val symbols = listOf(Icons.Rounded.Mic, Icons.Rounded.Spa, Icons.Rounded.GraphicEq,
                    Icons.Rounded.Headphones, Icons.Rounded.Equalizer, Icons.Rounded.Bolt,
                    Icons.Rounded.Piano, Icons.Rounded.MusicNote)
                Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom = LocalGlassBottomPad.current + 16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    val recent = library.recent.mapNotNull(library.online::get)
                        .filter { it.isNeteaseMusic == netEase }.take(3)
                    val likes = (library.favorites.mapNotNull(library.online::get) +
                        if (signedIn) preview.orEmpty() else emptyList()).distinctBy { it.id }
                        .filter { it.isNeteaseMusic == netEase && recent.none { row -> row.id == it.id } }.take(4)
                    for ((title, rows) in listOf(R.string.mod_recentmusic to recent, R.string.mod_muchlikes to likes)) {
                        if (rows.isNotEmpty()) key(title) {
                            Text(stringResource(title), style = MaterialTheme.typography.titleMedium,
                                modifier = Modifier.padding(top = 10.dp))
                            MusicRows(rows, scroll = null)
                        }
                    }
                    FollowedArtists(netEase) { artist ->
                        page.edit(artist.name)
                        submit(artist.name, artist)
                    }
                    val personal = recent.isNotEmpty() || likes.isNotEmpty() || library.artists.any {
                        it.id.startsWith(if (netEase) "netease:" else "audius:")
                    }
                    var expanded by remember(auth?.savedAt) { mutableStateOf<Boolean?>(null) }
                    val waiting = signedIn && preview == null && !previewFailed && !personal
                    val show = expanded ?: (!personal && !waiting)
                    if (waiting && !show) LinearProgressIndicator(Modifier.fillMaxWidth())
                    Surface(onClick = { expanded = !show }, color = Color.Transparent) {
                        Row(Modifier.fillMaxWidth().heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.music_genres), Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                            Icon(if (show) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown, null)
                        }
                    }
                    if (show) for (pair in genres.indices.chunked(2)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            for (i in pair) Surface(onClick = { explore(genres[i]) }, modifier = Modifier.weight(1f),
                                color = Color.Transparent, contentColor = Color.White, shape = RoundedCornerShape(16.dp)) {
                                Row(Modifier.genreCover(i).padding(start = 16.dp, end = 17.dp).heightIn(min = 70.dp),
                                    verticalAlignment = Alignment.CenterVertically) {
                                    Text(genres[i], Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                                    Icon(symbols[i], null, Modifier.size(22.dp), tint = Color.White)
                                }
                            }
                        }
                    }
                    if (netEase && !signedIn) Text(stringResource(R.string.mod_auth_usage), style = MaterialTheme.typography.bodySmall,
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
                TextButton({ submit(page.query, page.artist) }) { Text(stringResource(R.string.action_retry)) }
            }
        }
        val songs = remember(netEase, page.results) {
            if (netEase) cloud.results.map(netease::episode) else audius.results.map(OnlineMusic::episode)
        }
        MusicRows(songs, page.scroll)
    }
}

@Composable
internal fun NeteaseLogin(netease: NeteaseSource, close: () -> Unit) {
    var web by remember { mutableStateOf(true) }
    TopBar(stringResource(R.string.mod_signin), close)
    Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        for (mode in listOf(true, false)) FilterChip(selected = web == mode, onClick = { web = mode },
            label = { Text(stringResource(if (mode) R.string.mod_web else R.string.music_login)) })
    }
    if (web) NeteaseWebLogin(netease, close) else QrLogin(netease, close)
}

@Composable
private fun QrLogin(netease: NeteaseSource, close: () -> Unit) {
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
            else -> R.string.mod_auth_usage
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

@Composable
internal fun CloudLibrary(source: NeteaseSource, visible: Boolean, close: () -> Unit) {
    var lists by remember { mutableStateOf<List<NeteaseSource.Collection>?>(null) }
    var selection by remember { mutableStateOf<NeteaseSource.Collection?>(null) }
    var retry by remember { mutableIntStateOf(0) }
    val selected = selection
    val title = when {
        selected == null -> stringResource(R.string.mod_cloud)
        selected.liked -> stringResource(R.string.mod_likes)
        else -> selected.name
    }
    val position = rememberLazyListState()
    BackHandler(enabled = visible) { if (selected != null) selection = null else close() }
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (selected != null) IconButton({ selection = null }) {
                Icon(Icons.Rounded.ChevronLeft, stringResource(R.string.a11y_back))
            }
            Text(title, Modifier.weight(1f), style = MaterialTheme.typography.titleLarge,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            IconButton(close) { Icon(Icons.Rounded.Close, stringResource(R.string.mod_cancel)) }
        }
        key(selected?.id, retry) {
            var songs by remember { mutableStateOf<List<Episode>?>(null) }
            var failed by remember { mutableStateOf(false) }
            LaunchedEffect(Unit) {
                try {
                    if (selected == null) {
                        if (lists == null) lists = withContext(Dispatchers.IO) { source.collections() }
                    } else {
                        songs = withContext(Dispatchers.IO) { source.playlist(selected.id).map(source::episode) }
                    }
                } catch (e: CancellationException) { throw e }
                catch (_: Exception) { failed = true }
            }
            when {
                failed -> {
                    Text(stringResource(R.string.mod_cloud_error))
                    TextButton({ retry++ }) { Text(stringResource(R.string.action_retry)) }
                }
                lists == null || selected != null && songs == null -> LinearProgressIndicator(Modifier.fillMaxWidth())
                selected != null -> {
                    val rows = songs.orEmpty()
                    if (rows.isEmpty()) Text(stringResource(R.string.lib_music_empty))
                    if (rows.size == 500) Text(stringResource(R.string.mod_cloud_cap))
                    MusicRows(rows, rememberLazyListState())
                }
                lists.isNullOrEmpty() -> Text(stringResource(R.string.mod_cloud_empty))
                else -> LazyColumn(state = position, contentPadding = PaddingValues(bottom = LocalGlassBottomPad.current + 16.dp)) {
                    items(lists.orEmpty(), key = { it.id }) { item ->
                        Surface(onClick = { selection = item }, color = Color.Transparent) {
                            Row(Modifier.fillMaxWidth().heightIn(min = 64.dp), verticalAlignment = Alignment.CenterVertically) {
                                Icon(if (item.liked) Icons.Rounded.Favorite else Icons.Rounded.LibraryMusic,
                                    null, tint = MaterialTheme.colorScheme.primary)
                                Column(Modifier.weight(1f).padding(horizontal = 14.dp)) {
                                    Text(if (item.liked) stringResource(R.string.mod_likes) else item.name,
                                        maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    Text(stringResource(if (item.subscribed) R.string.mod_saved else R.string.mod_created),
                                        style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Icon(Icons.Rounded.ChevronRight, null)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FollowedArtists(netEase: Boolean, select: (MusicArtist) -> Unit) {
    val shelf = MusicShelf.get(LocalContext.current)
    val data by shelf.items.collectAsState()
    val artists = data.artists.filter { it.id.startsWith(if (netEase) "netease:" else "audius:") }
    if (artists.isEmpty()) return
    Text(stringResource(R.string.mod_artists), style = MaterialTheme.typography.titleMedium)
    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        items(artists, key = { it.id }) { artist ->
            var options by remember { mutableStateOf(false) }
            Surface(shape = RoundedCornerShape(24.dp), color = MaterialTheme.colorScheme.primary.copy(alpha = .10f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    TextButton({ select(artist) }) { Text(artist.name, maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.widthIn(max = 160.dp)) }
                    Box {
                        IconButton({ options = true }) {
                            Icon(Icons.Rounded.MoreVert, stringResource(R.string.mod_unfollow_artist))
                        }
                        DropdownMenu(options, { options = false }) {
                            DropdownMenuItem({ Text(stringResource(R.string.mod_unfollow_artist)) },
                                { options = false; shelf.follow(artist) })
                        }
                    }
                }
            }
        }
    }
}
