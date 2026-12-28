package com.yuyin.reverb.ui.screens

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.yuyin.reverb.R
import com.yuyin.reverb.data.local.HistoryStore
import com.yuyin.reverb.data.local.hasResumePoint
import com.yuyin.reverb.playback.PlayerController

@Composable
internal fun ManageHistoryDialog(store: HistoryStore, dismiss: () -> Unit) {
    val rows by store.history.collectAsStateWithLifecycle()
    val points by store.points.collectAsStateWithLifecycle()
    var onlyPlayed by remember { mutableStateOf(false) }
    var keep by remember { mutableStateOf(true) }
    val unfinished = rows.count { it.hasResumePoint } + points.size
    val count = if (onlyPlayed) rows.count { it.played } else rows.size
    val removesPositions = !onlyPlayed && !keep && unfinished > 0

    AlertDialog(
        onDismissRequest = dismiss,
        title = { Text(stringResource(R.string.set_clear_history)) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Text(stringResource(R.string.history_scope), style = MaterialTheme.typography.labelLarge)
                for (played in listOf(true, false)) {
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = 48.dp)
                            .selectable(onlyPlayed == played, role = Role.RadioButton) { onlyPlayed = played },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        RadioButton(selected = onlyPlayed == played, onClick = null)
                        Text(stringResource(if (played) R.string.history_only_played else R.string.history_all),
                            modifier = Modifier.padding(start = 12.dp))
                    }
                }
                Text(stringResource(R.string.history_count, count))
                if (!onlyPlayed && unfinished > 0) {
                    Row(
                        Modifier.fillMaxWidth().padding(top = 12.dp)
                            .toggleable(keep, role = Role.Switch) { keep = it },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(stringResource(R.string.history_keep), Modifier.weight(1f).padding(end = 8.dp))
                        Switch(checked = keep, onCheckedChange = null)
                    }
                    Text(
                        stringResource(if (keep) R.string.history_kept else R.string.history_lost, unfinished),
                        color = if (keep) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.error,
                        style = MaterialTheme.typography.bodySmall
                    )
                }
            }
        },
        confirmButton = {
            TextButton(enabled = count > 0 || removesPositions, onClick = {
                PlayerController.saveProgress()
                store.clear(onlyPlayed, keep)
                dismiss()
            }) { Text(stringResource(R.string.history_confirm)) }
        },
        dismissButton = { TextButton(onClick = dismiss) { Text(stringResource(R.string.action_cancel)) } }
    )
}
