package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.playback.PlayerController

@Composable
internal fun NightPlayer(remaining: Long, end: Boolean, seekable: Boolean, dismiss: () -> Unit) {
    val playing by PlayerController.isPlaying.collectAsStateWithLifecycle()
    val amber = Color(0xffedc58c)
    val colors = ButtonDefaults.textButtonColors(contentColor = amber)
    Dialog(onDismissRequest = dismiss, properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        Box(Modifier.fillMaxSize().background(Color(0xff0c0b0a)).pointerInput(Unit) {
            detectTapGestures { dismiss() }
        }.safeDrawingPadding(), contentAlignment = Alignment.Center) {
            Column(Modifier.verticalScroll(rememberScrollState()).padding(20.dp),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(24.dp)) {
                when {
                    end -> Text(stringResource(R.string.night_end), color = amber, fontSize = 24.sp)
                    remaining > 0 -> Text("%02d:%02d".format(remaining / 60000, remaining / 1000 % 60),
                        color = amber, fontSize = 62.sp, lineHeight = 72.sp)
                    else -> Text(stringResource(R.string.night_stop), color = amber, fontSize = 24.sp)
                }
                if (remaining > 0 || end) {
                    FilledTonalIconButton(onClick = PlayerController::togglePlayPause, modifier = Modifier.size(82.dp),
                        colors = IconButtonDefaults.filledTonalIconButtonColors(containerColor = amber.copy(alpha = 0.14f), contentColor = amber)) {
                        Icon(if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                            stringResource(if (playing) R.string.night_pause else R.string.night_play), Modifier.size(38.dp))
                    }
                    Row {
                        if (seekable) TextButton(onClick = { PlayerController.seekBy(-10000L) }, colors = colors) {
                            Text(stringResource(R.string.night_back))
                        }
                        if (!end) TextButton(onClick = PlayerController::extendSleep, colors = colors) {
                            Text(stringResource(R.string.night_add))
                        }
                    }
                }
                TextButton(onClick = dismiss, colors = colors) { Text(stringResource(R.string.night_exit)) }
            }
        }
    }
}
