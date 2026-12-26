package com.yuyin.reverb.playback

import android.app.*
import android.content.Intent
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.IBinder
import com.yuyin.reverb.MainActivity
import com.yuyin.reverb.R
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow

/** Only active while the user has an outchain player open. The web page owns audio and focus. */
class WebMusicService : Service() {
    data class Snapshot(val title: String, val position: Long, val duration: Long, val playing: Boolean,
                        val previous: Boolean, val next: Boolean)
    companion object {
        val state = MutableStateFlow<Snapshot?>(null)
        var command: ((String, Long) -> Unit)? = null
        private const val CHANNEL = "web_music"
        private const val ID = 16301
    }
    private lateinit var session: MediaSession
    private val scope = CoroutineScope(Dispatchers.Main.immediate + SupervisorJob())
    private var last: Snapshot? = null

    override fun onBind(intent: Intent?): IBinder? = null
    override fun onCreate() {
        super.onCreate()
        val launch = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP), PendingIntent.FLAG_IMMUTABLE)
        session = MediaSession(this, CHANNEL).apply {
            setSessionActivity(launch)
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() { command?.invoke("play", 0) }
                override fun onPause() { command?.invoke("pause", 0) }
                override fun onStop() { command?.invoke("pause", 0) }
                override fun onSkipToNext() { command?.invoke("next", 0) }
                override fun onSkipToPrevious() { command?.invoke("prev", 0) }
                override fun onSeekTo(pos: Long) { command?.invoke("seek", pos.coerceAtLeast(0)) }
            })
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.online_music_net), NotificationManager.IMPORTANCE_LOW))
        scope.launch {
            state.collect { snapshot ->
                if (snapshot != null) update(snapshot)
            }
        }
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (state.value == null) stopSelf(startId)
        else intent?.action?.let { command?.invoke(it, 0) }
        return START_NOT_STICKY
    }
    private fun update(s: Snapshot) {
        val changed = last?.let { it.copy(position = s.position) != s } ?: true
        last = s
        var actions = PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE
        if (s.duration > 0) actions = actions or PlaybackState.ACTION_SEEK_TO
        if (s.previous) actions = actions or PlaybackState.ACTION_SKIP_TO_PREVIOUS
        if (s.next) actions = actions or PlaybackState.ACTION_SKIP_TO_NEXT
        if (changed) {
            session.setMetadata(MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, s.title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, getString(R.string.online_music_net))
                .putLong(MediaMetadata.METADATA_KEY_DURATION, s.duration).build())
        }
        session.setPlaybackState(PlaybackState.Builder().setActions(actions)
            .setState(if (s.playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                s.position, if (s.playing) 1f else 0f).build())
        if (!changed) return
        session.isActive = true
        val notice = Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_reverb).setContentTitle(s.title)
            .setContentText(getString(R.string.online_music_net)).setContentIntent(session.controller.sessionActivity)
            .setVisibility(Notification.VISIBILITY_PUBLIC).setOnlyAlertOnce(true).setOngoing(s.playing)
        var count = 0
        fun add(action: String, icon: Int, label: Int) {
            val intent = Intent(this, WebMusicService::class.java).setAction(action)
            notice.addAction(Notification.Action.Builder(android.graphics.drawable.Icon.createWithResource(this, icon),
                getString(label), PendingIntent.getService(this, ++count, intent, PendingIntent.FLAG_IMMUTABLE)).build())
        }
        if (s.previous) add("prev", R.drawable.widget_ic_prev, R.string.a11y_prev)
        if (s.playing) add("pause", R.drawable.widget_ic_pause, R.string.a11y_pause)
        else add("play", R.drawable.widget_ic_play, R.string.a11y_play)
        if (s.next) add("next", R.drawable.widget_ic_next, R.string.a11y_next)
        notice.setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken)
            .setShowActionsInCompactView(*IntArray(count) { it }))
        startForeground(ID, notice.build())
    }
    override fun onDestroy() {
        scope.cancel()
        session.release()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
