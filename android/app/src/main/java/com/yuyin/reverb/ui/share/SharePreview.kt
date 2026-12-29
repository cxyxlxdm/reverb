package com.yuyin.reverb.ui.share

import android.content.Intent
import android.graphics.Bitmap
import android.widget.Toast
import androidx.compose.foundation.Image
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import com.yuyin.reverb.R
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** 每次打开默认带码。保存和分享都取当前预览的位图，切换后立即失效旧图。 */
@Composable
internal fun SharePreview(
    title: String,
    name: String,
    caption: String,
    onDismiss: () -> Unit,
    onSave: ((Bitmap, String) -> Unit)? = null,
    editing: Boolean = false,
    editor: @Composable () -> Unit = {},
    render: suspend (Boolean) -> Bitmap
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val save = onSave ?: rememberImageSaver()
    var branded by remember { mutableStateOf(true) }
    var sharing by remember { mutableStateOf(false) }
    var image by remember(caption, editing, branded) { mutableStateOf<Bitmap?>(null) }
    fun error() = Toast.makeText(context, R.string.share_failed, Toast.LENGTH_SHORT).show()

    LaunchedEffect(caption, editing, branded) {
        if (editing) return@LaunchedEffect
        val credit = branded
        try {
            image = withContext(Dispatchers.Default) { render(credit) }
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            error()
            onDismiss()
        }
    }
    Dialog(onDismissRequest = onDismiss) {
        Surface(shape = RoundedCornerShape(24.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(title, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                    TextButton(onClick = onDismiss) { Text(stringResource(R.string.action_cancel)) }
                }
                Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()),
                    horizontalAlignment = Alignment.CenterHorizontally) {
                    editor()
                    if (!editing) {
                        val bitmap = image
                        if (bitmap == null) CircularProgressIndicator(Modifier.padding(32.dp))
                        else Image(bitmap.asImageBitmap(), caption, Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)))
                    }
                }
                if (!editing) {
                    Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).toggleable(value = branded, enabled = !sharing, role = Role.Switch,
                        onValueChange = { branded = it }), verticalAlignment = Alignment.CenterVertically) {
                        Text(stringResource(R.string.share_credit), Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
                        Switch(checked = branded, enabled = !sharing, onCheckedChange = null)
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        TextButton(enabled = image != null && !sharing, modifier = Modifier.weight(1f),
                            contentPadding = PaddingValues(2.dp), onClick = {
                                image?.let { save(it, name) }
                            }) { Text(stringResource(R.string.moment_save_image)) }
                        if (caption.isNotBlank()) TextButton(enabled = !sharing, modifier = Modifier.weight(1f),
                            contentPadding = PaddingValues(2.dp), onClick = {
                                val text = ShareCards.shareText(caption, context.getString(R.string.share_from), branded)
                                val send = Intent(Intent.ACTION_SEND).apply {
                                    type = "text/plain"
                                    putExtra(Intent.EXTRA_TEXT, text)
                                }
                                try { context.startActivity(Intent.createChooser(send, title)) }
                                catch (_: Exception) { error() }
                            }) { Text(stringResource(R.string.share_caption)) }
                        Button(enabled = image != null && !sharing, modifier = Modifier.weight(1f),
                            contentPadding = PaddingValues(2.dp), onClick = {
                                val bitmap = image ?: return@Button
                                sharing = true
                                scope.launch {
                                    try { ShareCards.share(context, bitmap, name, title) }
                                    catch (e: CancellationException) { throw e }
                                    catch (_: Exception) { error() }
                                    finally { sharing = false }
                                }
                            }) { Text(stringResource(R.string.moment_share_image)) }
                    }
                }
            }
        }
    }
}
