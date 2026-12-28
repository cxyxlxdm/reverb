package com.yuyin.reverb.ui.screens

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.SystemClock
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.ReverbApp
import com.yuyin.reverb.data.local.EpisodeNote
import com.yuyin.reverb.playback.AudioCacheManager
import com.yuyin.reverb.playback.PlayerController
import com.yuyin.reverb.ui.components.formatTime
import com.yuyin.reverb.util.CellularGate
import kotlinx.coroutines.delay
import java.io.File

internal object ReplayPlan {
    fun window(ms: Long, seconds: Long): LongRange? {
        val end = if (seconds > 0) seconds.coerceAtMost(Long.MAX_VALUE / 1000) * 1000 else Long.MAX_VALUE
        if (ms !in 0..end || ms > Long.MAX_VALUE - 20000) return null
        return maxOf(0L, ms - 10000) until minOf(end, ms + 20000)
    }

    fun ordered(ids: List<String>, notes: List<EpisodeNote>): List<EpisodeNote> {
        val lookup = notes.associateBy { it.id }
        return ids.mapNotNull(lookup::get)
    }
}

// Keep the primary MediaSession loaded and paused. No playAt, enqueue, history or file writes.
private class ReplayTransport(private val app: ReverbApp) {
    private val container = app.container
    private val manager = app.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val attrs = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        .setAudioAttributes(attrs).setOnAudioFocusChangeListener { if (it < 0) pause() }.build()
    private var audio: MediaPlayer? = null
    private var ready = false
    private var resume = false
    private var original: String? = null
    var list by mutableStateOf(emptyList<EpisodeNote>())
    var index by mutableIntStateOf(0)
    val current get() = list.getOrNull(index)
    var position by mutableLongStateOf(0L)
    var whole by mutableStateOf(false)
    var paused by mutableStateOf(false)
    var failed by mutableStateOf(false)
    private var lastProgress = 0L
    private var limit = 0L

    fun source(n: EpisodeNote, local: Boolean): String? {
        val ep = n.episode
        if (ep.isLive || ep.isMusic || ReplayPlan.window(n.positionMs, ep.durationSec) == null) return null
        val uri = Uri.parse(ep.audioUrl)
        val file = listOfNotNull(container.downloadStore.get(ep.id)?.localPath,
            AudioCacheManager.localPath(ep.id), uri.path?.takeIf { uri.scheme == "file" })
            .firstOrNull { File(it).isFile && File(it).length() > 0 }
        if (file != null) return file
        if (local || uri.scheme !in listOf("https", "http") || uri.host.isNullOrEmpty() ||
            CellularGate.blocked(container.settingsStore, app)) return null
        return ep.audioUrl
    }

    fun begin(notes: List<EpisodeNote>, local: Boolean) {
        list = notes.filter { source(it, local) != null }
        if (list.isEmpty()) return
        failed = notes.size != list.size
        original = PlayerController.current.value?.id
        resume = PlayerController.isPlaying.value
        PlayerController.pauseIfPlaying()
    }

    fun load(local: Boolean) {
        release()
        val note = current ?: return
        val src = source(note, local) ?: return next(true)
        val window = ReplayPlan.window(note.positionMs, note.episode.durationSec) ?: return next(true)
        position = window.first
        limit = window.last + 1
        whole = false
        paused = false
        lastProgress = SystemClock.elapsedRealtime()
        val mp = MediaPlayer()
        audio = mp
        try {
            mp.setAudioAttributes(attrs)
            mp.setOnErrorListener { p, _, _ -> if (audio === p) next(true); true }
            mp.setOnCompletionListener { if (audio === it) next() }
            mp.setOnPreparedListener {
                if (audio === it) it.seekTo(position, MediaPlayer.SEEK_CLOSEST)
            }
            mp.setOnSeekCompleteListener {
                if (audio === it) {
                    ready = true
                    if (!paused) play()
                }
            }
            if (src.startsWith("/")) mp.setDataSource(src)
            else {
                val headers = container.feedAuthStore.headerForUrl(src)?.let { mapOf("Authorization" to it) }
                mp.setDataSource(app, Uri.parse(src), headers)
            }
            mp.prepareAsync()
        } catch (_: Exception) { next(true) }
    }

    fun tick() {
        val mp = audio ?: return
        if (paused) return
        val now = SystemClock.elapsedRealtime()
        if (now - lastProgress > 20000) return next(true)
        if (!ready) return
        val ms = mp.currentPosition.toLong()
        if (position != ms) lastProgress = now
        position = ms
        if (!whole && ms >= limit) next()
    }

    fun pause() {
        paused = true
        if (ready) audio?.pause()
    }

    fun play() {
        lastProgress = SystemClock.elapsedRealtime()
        paused = false
        if (!ready) return
        if (manager.requestAudioFocus(focus) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) audio?.start()
        else paused = true
    }

    fun next(error: Boolean = false) {
        if (current == null || audio == null && !error) return
        if (error) failed = true
        release()
        index++
    }

    private fun release() {
        ready = false
        val old = audio
        audio = null
        old?.release()
        manager.abandonAudioFocusRequest(focus)
    }

    fun stop(restore: Boolean = false) {
        release()
        if (restore && resume && original == PlayerController.current.value?.id && !PlayerController.isPlaying.value)
            PlayerController.togglePlayPause()
        resume = false
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun NoteReplayEntry(notes: List<EpisodeNote>) {
    var open by remember { mutableStateOf(false) }
    TextButton(onClick = { open = true }) { Text(stringResource(R.string.replay_notes)) }
    if (!open) return
    val app = LocalContext.current.applicationContext as ReverbApp
    val transport = remember { ReplayTransport(app) }
    val ids = remember { mutableStateListOf<String>() }
    var local by remember { mutableStateOf(true) }
    val playing by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val buffering by PlayerController.buffering.collectAsStateWithLifecycle()
    val main by PlayerController.current.collectAsStateWithLifecycle()
    val active = transport.list.isNotEmpty()
    val primaryId = remember { main?.id }
    DisposableEffect(transport) { onDispose { transport.stop() } }
    LifecycleEventEffect(Lifecycle.Event.ON_STOP) { transport.pause() }
    LaunchedEffect(playing, main?.id) {
        if (active && (playing || main?.id != primaryId)) open = false
    }
    LaunchedEffect(active, transport.index) {
        if (active && transport.current != null) {
            transport.load(local)
            while (transport.current != null) { delay(60); transport.tick() }
        }
    }
    ModalBottomSheet(onDismissRequest = { open = false }, sheetState = rememberModalBottomSheetState(true)) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(stringResource(R.string.replay_notes), style = MaterialTheme.typography.titleLarge)
            if (!active) {
                Text(stringResource(R.string.replay_hint), style = MaterialTheme.typography.bodyMedium)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.replay_local), Modifier.weight(1f))
                    Switch(checked = local, onCheckedChange = { local = it })
                }
                LazyColumn(Modifier.weight(1f, fill = false)) {
                    items(notes, key = { it.id }) { n ->
                        val order = ids.indexOf(n.id)
                        Row(Modifier.fillMaxWidth().clickable {
                            if (order >= 0) ids.remove(n.id) else ids.add(n.id)
                        }.padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(if (order < 0) "○" else (order + 1).toString(), Modifier.width(36.dp),
                                color = MaterialTheme.colorScheme.primary)
                            Column {
                                Text(n.text, maxLines = 2)
                                Text(formatTime(n.positionMs) + " · " + n.episode.title, maxLines = 1,
                                    style = MaterialTheme.typography.bodySmall)
                                val source = transport.source(n, local)
                                if (source == null || !source.startsWith("/")) {
                                    Text(stringResource(if (source == null) R.string.replay_skip else R.string.replay_net),
                                        style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                        }
                    }
                }
                val selected = ReplayPlan.ordered(ids, notes)
                Button(onClick = { transport.begin(selected, local) }, modifier = Modifier.fillMaxWidth(),
                    enabled = !buffering && selected.any { transport.source(it, local) != null }) {
                    Text(stringResource(R.string.replay_start))
                }
            } else {
                val note = transport.current
                if (note == null) Text(stringResource(R.string.replay_done))
                else {
                    Text("${transport.index + 1} / ${transport.list.size} · ${formatTime(transport.position)}")
                    Text(note.episode.title, maxLines = 1, style = MaterialTheme.typography.titleMedium)
                    Text(note.text, maxLines = 3)
                    Row {
                        TextButton(onClick = { if (transport.paused) transport.play() else transport.pause() }) {
                            Text(stringResource(if (transport.paused) R.string.replay_play else R.string.replay_pause))
                        }
                        TextButton(onClick = { transport.next() }) { Text(stringResource(R.string.replay_next)) }
                    }
                    if (!transport.whole) OutlinedButton(onClick = { transport.whole = true }) {
                        Text(stringResource(R.string.replay_whole))
                    }
                }
                if (transport.failed) Text(stringResource(R.string.replay_failed))
                Text(stringResource(R.string.replay_saved), style = MaterialTheme.typography.bodySmall)
                Button(onClick = { transport.stop(true); open = false }, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(if (main != null) R.string.replay_return else R.string.replay_end))
                }
            }
        }
    }
}
