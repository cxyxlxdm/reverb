package com.yuyin.reverb.ui.screens

import android.content.Context
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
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
import coil.imageLoader
import com.yuyin.reverb.AppContainer
import com.yuyin.reverb.R
import com.yuyin.reverb.playback.AudioCacheManager
import com.yuyin.reverb.util.Bytes

internal enum class CacheKind(val label: Int) {
    IMAGES(R.string.cache_images),
    AUDIO(R.string.cache_audio),
    FEEDS(R.string.cache_feeds),
    TRANSCRIPTS(R.string.cache_transcripts)
}

internal class CacheUsage(val bytes: Map<CacheKind, Long>) {
    val defaults = bytes.filter { it.key != CacheKind.TRANSCRIPTS && it.value > 0 }.keys
    fun estimate(selected: Set<CacheKind>) = selected.sumOf { bytes[it] ?: 0L }

    companion object {
        fun read(context: Context, container: AppContainer) = CacheUsage(mapOf(
            CacheKind.IMAGES to (context.imageLoader.diskCache?.size ?: 0L),
            CacheKind.AUDIO to AudioCacheManager.usageBytes(),
            CacheKind.FEEDS to container.popularCache.sizeBytes() + container.feedCache.sizeBytes(),
            CacheKind.TRANSCRIPTS to container.transcriptStore.usageBytes()
        ))

        suspend fun clear(context: Context, container: AppContainer, selected: Set<CacheKind>) {
            for (kind in selected) when (kind) {
                CacheKind.IMAGES -> {
                    context.imageLoader.memoryCache?.clear()
                    context.imageLoader.diskCache?.clear()
                }
                CacheKind.AUDIO -> AudioCacheManager.clearAll()
                CacheKind.FEEDS -> {
                    container.popularCache.clear()
                    container.feedCache.clear()
                }
                CacheKind.TRANSCRIPTS -> {
                    // 译文与原稿共用目录，先等两条写入路径都退出。
                    container.translationStore.stopForCleanup()
                    container.transcriptStore.clearAll()
                }
            }
        }
    }
}

@Composable
internal fun CacheCleanupDialog(
    usage: CacheUsage?,
    busy: Boolean,
    onClear: (Set<CacheKind>) -> Unit,
    dismiss: () -> Unit
) {
    var selected by remember(usage) { mutableStateOf(usage?.defaults ?: emptySet()) }
    var confirmText by remember { mutableStateOf(false) }
    val total = usage?.estimate(selected) ?: 0L

    if (confirmText && !busy) {
        AlertDialog(
            onDismissRequest = { confirmText = false },
            title = { Text(stringResource(R.string.cache_delete_transcripts)) },
            text = { Text(stringResource(R.string.confirm_clear_cache)) },
            confirmButton = {
                TextButton(onClick = { onClear(selected) }) {
                    Text(stringResource(R.string.cache_selected), color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { confirmText = false }) { Text(stringResource(R.string.action_cancel)) }
            }
        )
        return
    }
    AlertDialog(
        onDismissRequest = { if (!busy) dismiss() },
        title = { Text(stringResource(R.string.set_clear_cache)) },
        text = {
            if (usage == null || busy) CircularProgressIndicator()
            else Column(Modifier.verticalScroll(rememberScrollState())) {
                for ((kind, size) in usage.bytes) {
                    val checked = kind in selected
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = 52.dp)
                            .toggleable(checked, enabled = size > 0, role = Role.Checkbox) {
                                selected = if (it) selected + kind else selected - kind
                            },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Checkbox(checked = checked, onCheckedChange = null, enabled = size > 0)
                        Text(stringResource(kind.label), Modifier.weight(1f).padding(horizontal = 10.dp))
                        Text(Bytes.human(size), style = MaterialTheme.typography.bodySmall)
                    }
                }
                Text(stringResource(R.string.cache_estimate, Bytes.human(total)),
                    style = MaterialTheme.typography.titleSmall, modifier = Modifier.padding(top = 12.dp))
            }
        },
        confirmButton = {
            TextButton(enabled = total > 0 && !busy, onClick = {
                if (CacheKind.TRANSCRIPTS in selected) confirmText = true else onClear(selected)
            }) { Text(stringResource(R.string.cache_selected)) }
        },
        dismissButton = {
            TextButton(enabled = !busy, onClick = dismiss) { Text(stringResource(R.string.action_cancel)) }
        }
    )
}
